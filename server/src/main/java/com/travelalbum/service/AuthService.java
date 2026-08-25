package com.travelalbum.service;

import com.travelalbum.api.dto.AuthDtos;
import com.travelalbum.api.dto.AuthDtos.*;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.config.AppProperties;
import com.travelalbum.domain.entity.PasswordResetToken;
import com.travelalbum.domain.entity.PhoneOtpRequest;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.SmsSendLog;
import com.travelalbum.domain.entity.UserSession;
import com.travelalbum.domain.repository.PasswordResetTokenRepository;
import com.travelalbum.domain.repository.PhoneOtpRequestRepository;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.SmsSendLogRepository;
import com.travelalbum.domain.repository.UserSessionRepository;
import com.travelalbum.security.JwtService;
import com.travelalbum.service.sms.SmsSender;
import com.travelalbum.util.HashUtils;
import com.travelalbum.util.PhoneUtils;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.env.Environment;
import org.springframework.core.env.Profiles;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.security.SecureRandom;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.temporal.ChronoUnit;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Pattern;

@Service
public class AuthService {

    private static final Logger log = LoggerFactory.getLogger(AuthService.class);
    private static final Pattern PASSWORD_RULE =
            Pattern.compile("^(?=.*[A-Za-z])(?=.*\\d).{8,}$");
    private static final ZoneId SHANGHAI = ZoneId.of("Asia/Shanghai");

    private final ProfileRepository profileRepository;
    private final PhoneOtpRequestRepository otpRepository;
    private final UserSessionRepository sessionRepository;
    private final PasswordResetTokenRepository resetTokenRepository;
    private final SmsSendLogRepository smsLogRepository;
    private final CaptchaVerifier captchaVerifier;
    private final SmsSender smsSender;
    private final SessionService sessionService;
    private final ProfileMapper profileMapper;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AppProperties props;
    private final AccountDeletionService accountDeletionService;
    private final Environment environment;
    private final AvatarStorageService avatarStorageService;
    private final SecureRandom random = new SecureRandom();

    public AuthService(
            ProfileRepository profileRepository,
            PhoneOtpRequestRepository otpRepository,
            UserSessionRepository sessionRepository,
            PasswordResetTokenRepository resetTokenRepository,
            SmsSendLogRepository smsLogRepository,
            CaptchaVerifier captchaVerifier,
            SmsSender smsSender,
            SessionService sessionService,
            ProfileMapper profileMapper,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            AppProperties props,
            AccountDeletionService accountDeletionService,
            Environment environment,
            AvatarStorageService avatarStorageService) {
        this.profileRepository = profileRepository;
        this.otpRepository = otpRepository;
        this.sessionRepository = sessionRepository;
        this.resetTokenRepository = resetTokenRepository;
        this.smsLogRepository = smsLogRepository;
        this.captchaVerifier = captchaVerifier;
        this.smsSender = smsSender;
        this.sessionService = sessionService;
        this.profileMapper = profileMapper;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.props = props;
        this.accountDeletionService = accountDeletionService;
        this.environment = environment;
        this.avatarStorageService = avatarStorageService;
    }

    @Transactional
    public SendSmsOtpResponse sendOtp(SendSmsOtpRequest req) {
        if (!PhoneUtils.isValidCnMobile(req.phone())) {
            throw new ApiException("validation_error", "请输入正确的手机号", HttpStatus.BAD_REQUEST);
        }
        captchaVerifier.verify(req.captchaToken());

        String purpose = req.purpose() != null ? req.purpose() : "login";
        String phoneE164 = PhoneUtils.toE164(req.phone(), req.countryCode());
        String phoneCn = PhoneUtils.toCnMobileDigits(req.phone());

        checkRateLimit(phoneE164);

        boolean remote = smsSender.mode() == SmsSender.Mode.REMOTE_VERIFY;
        String code = null;
        String codeHash;
        if (remote) {
            codeHash = "pnvs:" + purpose;
        } else {
            code = String.format("%06d", random.nextInt(1_000_000));
            String salt = HashUtils.randomToken();
            codeHash = HashUtils.otpHash(phoneE164, code, salt) + ":" + salt;
        }

        PhoneOtpRequest otp = new PhoneOtpRequest();
        otp.setPhoneE164(phoneE164);
        otp.setCodeHash(codeHash);
        otp.setPurpose(purpose);
        otp.setExpiresAt(Instant.now().plus(props.sms().otpTtlSeconds(), ChronoUnit.SECONDS));
        otp.setDeviceId(req.deviceId());
        otp.setCaptchaPassed(true);
        if (!remote && props.sms().devLogPlaintext()) {
            otp.setDevCode(code);
        }
        otpRepository.save(otp);

        try {
            smsSender.sendOtp(phoneCn, purpose, code, props.sms().otpTtlSeconds());
            logSms(phoneE164, purpose, true, null, req.deviceId(), true, otp.getId());
        } catch (ApiException e) {
            otp.setConsumedAt(Instant.now());
            otpRepository.save(otp);
            logSms(phoneE164, purpose, false, e.getCode(), req.deviceId(), true, otp.getId());
            throw e;
        }

        if (!remote && props.sms().devLogPlaintext()) {
            log.info("[DEV SMS] {} purpose={} code={}", phoneE164, purpose, code);
        }

        int sentToday = (int) otpRepository.countSentSince(phoneE164, startOfTodayShanghai());
        int dailyRemaining = Math.max(0, props.sms().dailyLimit() - sentToday);

        return new SendSmsOtpResponse(
                props.sms().otpTtlSeconds(),
                props.sms().cooldownSeconds(),
                dailyRemaining
        );
    }

    public CaptchaVerifier.CaptchaClientConfig captchaClientConfig() {
        return captchaVerifier.clientConfig();
    }

    @Transactional
    public AuthTokenResponse verifyOtp(VerifySmsOtpRequest req) {
        String phoneE164 = PhoneUtils.toE164(req.phone(), req.countryCode());
        PhoneOtpRequest otp = consumeOtp(phoneE164, "login", req.code());

        Optional<Profile> existing = profileRepository.findByPhoneE164(phoneE164);
        boolean isNew = existing.isEmpty();
        Profile profile = existing.orElseGet(() -> createPhoneProfile(phoneE164));

        if (!isNew) {
            profile.setPhoneVerifiedAt(Instant.now());
            profileRepository.save(profile);
        }

        return issueTokensAfterLogin(profile, isNew, req.deviceId(), req.platform());
    }

    @Transactional
    public AuthTokenResponse loginWithPassword(PasswordLoginRequest req) {
        String phoneE164 = PhoneUtils.toE164(req.phone(), req.countryCode());
        Profile profile = profileRepository.findByPhoneE164(phoneE164)
                .orElseThrow(() -> new ApiException("otp_invalid", "账号不存在", HttpStatus.UNAUTHORIZED));

        if (!profile.hasPassword()) {
            throw new ApiException("no_password", "该账号未设置密码，请切换验证码登录", HttpStatus.UNAUTHORIZED);
        }
        if (!passwordEncoder.matches(req.password(), profile.getPasswordHash())) {
            throw new ApiException("otp_invalid", "密码错误", HttpStatus.UNAUTHORIZED);
        }

        return issueTokensAfterLogin(profile, false, req.deviceId(), req.platform());
    }

    @Transactional
    public UserProfileResponse completeRegistration(UUID userId, CompleteRegistrationRequest req) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));

        if (req.displayName().isBlank()) {
            throw new ApiException("validation_error", "请输入昵称", HttpStatus.BAD_REQUEST);
        }
        if (req.password() != null && !req.password().isBlank()) {
            validatePassword(req.password());
            profile.setPasswordHash(passwordEncoder.encode(req.password()));
            profile.setPasswordSetAt(Instant.now());
        }

        profile.setDisplayName(req.displayName().trim());
        // 无自定义头像时保持 null，客户端展示默认插画
        if (profile.getAvatarUrl() != null && profile.getAvatarUrl().startsWith("preset:")) {
            profile.setAvatarUrl(null);
        }
        profile.setRegistrationCompleted(true);
        profile.setPhoneVerifiedAt(profile.getPhoneVerifiedAt() != null
                ? profile.getPhoneVerifiedAt() : Instant.now());
        profileRepository.save(profile);
        return profileMapper.toResponse(profile);
    }

    @Transactional
    public PasswordResetTokenResponse verifyPasswordResetOtp(VerifySmsOtpRequest req) {
        String phoneE164 = PhoneUtils.toE164(req.phone(), req.countryCode());
        PhoneOtpRequest otp = consumeOtp(phoneE164, "reset_password", req.code());

        Profile profile = profileRepository.findByPhoneE164(phoneE164)
                .orElseThrow(() -> new ApiException("not_found", "账号不存在", HttpStatus.NOT_FOUND));

        String plain = HashUtils.randomToken();
        PasswordResetToken token = new PasswordResetToken();
        token.setUser(profile);
        token.setPhoneE164(phoneE164);
        token.setTokenHash(HashUtils.sha256Hex(plain));
        token.setOtpRequest(otp);
        token.setExpiresAt(Instant.now().plus(15, ChronoUnit.MINUTES));
        resetTokenRepository.save(token);

        return new PasswordResetTokenResponse(plain, 900);
    }

    @Transactional
    public AuthTokenResponse confirmPasswordReset(ConfirmPasswordResetRequest req) {
        validatePassword(req.newPassword());
        String hash = HashUtils.sha256Hex(req.resetToken());
        PasswordResetToken token = resetTokenRepository
                .findByTokenHashAndConsumedAtIsNullAndExpiresAtAfter(hash, Instant.now())
                .orElseThrow(() -> new ApiException("otp_invalid", "重置凭证无效或已过期", HttpStatus.UNAUTHORIZED));

        token.setConsumedAt(Instant.now());
        Profile profile = token.getUser();
        profile.setPasswordHash(passwordEncoder.encode(req.newPassword()));
        profile.setPasswordSetAt(Instant.now());
        profileRepository.save(profile);

        boolean keepCurrent = req.keepCurrentSession() == null || req.keepCurrentSession();
        sessionRepository.revokeAllExcept(profile.getId(), null, Instant.now());

        return sessionService.issueTokens(profile, false, req.deviceId(), null);
    }

    @Transactional
    public AuthTokenResponse changePassword(UUID userId, ChangePasswordRequest req) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (!profile.hasPassword()) {
            throw new ApiException("no_password", "该账号尚未设置密码", HttpStatus.BAD_REQUEST);
        }
        if (!passwordEncoder.matches(req.oldPassword(), profile.getPasswordHash())) {
            throw new ApiException("password_mismatch", "当前密码不正确", HttpStatus.BAD_REQUEST);
        }
        if (req.oldPassword().equals(req.newPassword())) {
            throw new ApiException("validation_error", "新密码不能与当前密码相同", HttpStatus.BAD_REQUEST);
        }
        validatePassword(req.newPassword());
        profile.setPasswordHash(passwordEncoder.encode(req.newPassword()));
        profile.setPasswordSetAt(Instant.now());
        profileRepository.save(profile);

        UserSession current = null;
        if (req.refreshToken() != null && !req.refreshToken().isBlank()) {
            current = sessionRepository
                    .findByRefreshTokenHashAndRevokedAtIsNull(HashUtils.sha256Hex(req.refreshToken()))
                    .filter(s -> s.getUser().getId().equals(userId))
                    .orElse(null);
        }
        sessionRepository.revokeAllExcept(
                profile.getId(),
                current != null ? current.getId() : null,
                Instant.now());

        if (current != null) {
            return sessionService.rotateRefresh(current);
        }
        return sessionService.issueTokens(profile, false, req.deviceId(), req.platform());
    }

    @Transactional
    public UserProfileResponse setPassword(UUID userId, SetPasswordRequest req) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (profile.hasPassword()) {
            throw new ApiException("validation_error", "已设置过密码，请使用修改密码", HttpStatus.BAD_REQUEST);
        }
        validatePassword(req.newPassword());
        profile.setPasswordHash(passwordEncoder.encode(req.newPassword()));
        profile.setPasswordSetAt(Instant.now());
        profileRepository.save(profile);
        return profileMapper.toResponse(profile);
    }

    @Transactional
    public AuthTokenResponse refreshToken(RefreshTokenRequest req) {
        String hash = HashUtils.sha256Hex(req.refreshToken());
        UserSession session = sessionRepository.findByRefreshTokenHashAndRevokedAtIsNull(hash)
                .orElseThrow(() -> new ApiException("otp_invalid", "会话已失效，请重新登录", HttpStatus.UNAUTHORIZED));

        if (session.getExpiresAt().isBefore(Instant.now())) {
            session.setRevokedAt(Instant.now());
            throw new ApiException("otp_invalid", "会话已过期，请重新登录", HttpStatus.UNAUTHORIZED);
        }

        return sessionService.rotateRefresh(session);
    }

    @Transactional
    public void logout(UUID userId, LogoutRequest req) {
        if (req.refreshToken() != null && !req.refreshToken().isBlank()) {
            String hash = HashUtils.sha256Hex(req.refreshToken());
            sessionRepository.findByRefreshTokenHashAndRevokedAtIsNull(hash)
                    .filter(s -> s.getUser().getId().equals(userId))
                    .ifPresent(s -> s.setRevokedAt(Instant.now()));
            return;
        }
        sessionRepository.findByUser_IdAndRevokedAtIsNull(userId)
                .forEach(s -> s.setRevokedAt(Instant.now()));
    }

    @Transactional(readOnly = true)
    public UserProfileResponse getCurrentUser(UUID userId) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        return profileMapper.toResponse(profile);
    }

    @Transactional
    public UserProfileResponse updateDisplayName(UUID userId, UpdateProfileRequest req) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (req.displayName() == null || req.displayName().isBlank()) {
            throw new ApiException("validation_error", "请输入昵称", HttpStatus.BAD_REQUEST);
        }
        String name = req.displayName().trim();
        if (name.length() > 100) {
            throw new ApiException("validation_error", "昵称过长", HttpStatus.BAD_REQUEST);
        }
        profile.setDisplayName(name);
        profileRepository.save(profile);
        return profileMapper.toResponse(profile);
    }

    @Transactional
    public UserProfileResponse uploadAvatar(UUID userId, org.springframework.web.multipart.MultipartFile file) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        AvatarStorageService.StoredFile stored = avatarStorageService.store(userId, file);
        profile.setAvatarUrl("/v1/files/avatars/me?v=" + Instant.now().toEpochMilli());
        profileRepository.save(profile);
        return profileMapper.toResponse(profile);
    }

    public AvatarStorageService.AvatarContent openAvatar(UUID userId) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        String url = profile.getAvatarUrl();
        if (url == null || url.isBlank() || url.startsWith("preset:")) {
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
        return avatarStorageService.openUserAvatar(userId);
    }

    /** @deprecated 使用 {@link #openAvatar} */
    public java.nio.file.Path resolveAvatarFile(UUID userId) {
        return avatarStorageService.resolveUserAvatar(userId);
    }

    @Transactional
    public AuthTokenResponse loginWithGoogle(GoogleLoginRequest req) {
        String clientId = props.google().clientId();
        if (clientId == null || clientId.isBlank()) {
            boolean allowDevToken = environment.acceptsProfiles(Profiles.of("local", "dev"))
                    && "dev-google-token".equals(req.idToken());
            if (allowDevToken) {
                Profile profile = profileRepository.findByPhoneE164("+8613800138000")
                        .orElseGet(() -> {
                            Profile p = createPhoneProfile("+8613800138000");
                            p.setDisplayName("Google 演示用户");
                            p.setRegistrationCompleted(true);
                            profileRepository.save(p);
                            return p;
                        });
                return issueTokensAfterLogin(profile, false, req.deviceId(), req.platform());
            }
            throw new ApiException("not_configured", "Google 登录未配置", HttpStatus.NOT_IMPLEMENTED);
        }
        throw new ApiException("not_implemented", "请接入 Google ID Token 校验", HttpStatus.NOT_IMPLEMENTED);
    }

    private AuthTokenResponse issueTokensAfterLogin(
            Profile profile, boolean isNewUser, String deviceId, String platform) {
        if (profile.isDisabled()) {
            throw new ApiException("account_disabled", "账号已被禁用，请联系客服", HttpStatus.FORBIDDEN);
        }
        boolean deletionCancelled = accountDeletionService.cancelPendingDeletionIfAny(profile);
        if (!isNewUser) {
            profile.setPhoneVerifiedAt(Instant.now());
            profileRepository.save(profile);
        }
        return sessionService.issueTokens(
                profile, isNewUser, deviceId, platform, deletionCancelled);
    }

    private Profile createPhoneProfile(String phoneE164) {
        Profile profile = new Profile();
        profile.setPhoneE164(phoneE164);
        profile.setPhoneCountryCode("CN");
        profile.setPhoneVerifiedAt(Instant.now());
        profile.setDisplayName("旅行者" + phoneE164.substring(phoneE164.length() - 4));
        profile.setGuest(false);
        profile.setRegistrationCompleted(false);
        return profileRepository.save(profile);
    }

    private PhoneOtpRequest consumeOtp(String phoneE164, String purpose, String code) {
        PhoneOtpRequest otp = otpRepository
                .findFirstByPhoneE164AndPurposeAndConsumedAtIsNullAndExpiresAtAfterOrderByCreatedAtDesc(
                        phoneE164, purpose, Instant.now())
                .orElseThrow(() -> new ApiException("otp_expired", "验证码已过期，请重新获取", HttpStatus.UNAUTHORIZED));

        if (otp.getAttempts() >= otp.getMaxAttempts()) {
            throw new ApiException("otp_invalid", "验证码错误次数过多", HttpStatus.UNAUTHORIZED);
        }

        boolean ok;
        if (otp.getCodeHash() != null && otp.getCodeHash().startsWith("pnvs:")) {
            String phoneCn = PhoneUtils.toCnMobileDigits(phoneE164);
            ok = smsSender.verifyOtp(phoneCn, code);
        } else {
            ok = verifyOtpCode(otp.getCodeHash(), phoneE164, code);
        }
        if (!ok) {
            otp.incrementAttempts();
            otpRepository.save(otp);
            throw new ApiException("otp_invalid", "验证码错误", HttpStatus.UNAUTHORIZED);
        }

        otp.setConsumedAt(Instant.now());
        otpRepository.save(otp);
        return otp;
    }

    private boolean verifyOtpCode(String stored, String phoneE164, String code) {
        int sep = stored.lastIndexOf(':');
        if (sep < 0) {
            return false;
        }
        String hashPart = stored.substring(0, sep);
        String salt = stored.substring(sep + 1);
        return hashPart.equals(HashUtils.otpHash(phoneE164, code, salt));
    }

    private void checkRateLimit(String phoneE164) {
        Instant now = Instant.now();
        int dailyLimit = props.sms().dailyLimit();
        long sentToday = otpRepository.countSentSince(phoneE164, startOfTodayShanghai());
        if (sentToday >= dailyLimit) {
            logSms(phoneE164, "login", false, "daily_limit_exceeded", null, true, null);
            throw new ApiException("daily_limit_exceeded",
                    "今日验证码发送次数已达上限（" + dailyLimit + " 次）",
                    HttpStatus.TOO_MANY_REQUESTS);
        }

        Optional<Instant> lastSent = otpRepository.findLastSentAt(phoneE164);
        if (lastSent.isPresent()) {
            int elapsed = (int) ChronoUnit.SECONDS.between(lastSent.get(), now);
            int cooldown = props.sms().cooldownSeconds();
            if (elapsed < cooldown) {
                logSms(phoneE164, "login", false, "cooldown_active", null, true, null);
                throw new ApiException("cooldown_active",
                        "发送太频繁，请 " + (cooldown - elapsed) + " 秒后再试",
                        HttpStatus.TOO_MANY_REQUESTS,
                        cooldown - elapsed);
            }
        }
    }

    private Instant startOfTodayShanghai() {
        return ZonedDateTime.now(SHANGHAI).toLocalDate().atStartOfDay(SHANGHAI).toInstant();
    }

    private void logSms(
            String phoneE164,
            String purpose,
            boolean success,
            String failureReason,
            String deviceId,
            boolean captchaPassed,
            UUID otpRequestId) {
        SmsSendLog logEntry = new SmsSendLog();
        logEntry.setPhoneE164(phoneE164);
        logEntry.setPurpose(purpose);
        logEntry.setSuccess(success);
        logEntry.setFailureReason(failureReason);
        logEntry.setDeviceId(deviceId);
        logEntry.setCaptchaPassed(captchaPassed);
        logEntry.setOtpRequestId(otpRequestId);
        smsLogRepository.save(logEntry);
    }

    private static void validatePassword(String password) {
        if (!PASSWORD_RULE.matcher(password).matches()) {
            throw new ApiException("validation_error", "密码至少 8 位，且包含字母和数字", HttpStatus.BAD_REQUEST);
        }
    }
}
