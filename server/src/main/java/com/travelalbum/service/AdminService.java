package com.travelalbum.service;

import com.travelalbum.achievement.AchievementCatalog;
import com.travelalbum.admin.AdminRoutePermissions;
import com.travelalbum.api.dto.AdminDtos.*;
import com.travelalbum.api.dto.HelpDtos.HelpFaqItem;
import com.travelalbum.api.dto.HelpDtos.HelpFaqResponse;
import com.travelalbum.api.dto.HelpDtos.HelpFaqSection;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.api.dto.PosterDtos.PosterQuotaResponse;
import com.travelalbum.domain.entity.AchievementDefinition;
import com.travelalbum.domain.entity.AdminRoleEntity;
import com.travelalbum.domain.entity.ClientVersion;
import com.travelalbum.domain.entity.ApiRequestLog;
import com.travelalbum.domain.entity.HelpArticle;
import com.travelalbum.domain.entity.Location;
import com.travelalbum.domain.entity.LocationPhoto;
import com.travelalbum.domain.entity.PhoneOtpRequest;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.SmsSendLog;
import com.travelalbum.domain.entity.SubscriptionPayment;
import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.entity.UserFeedback;
import com.travelalbum.domain.entity.UserSubscriptionEntity;
import com.travelalbum.domain.repository.AdminRoleRepository;
import com.travelalbum.domain.repository.AchievementDefinitionRepository;
import com.travelalbum.domain.repository.ClientVersionRepository;
import com.travelalbum.domain.repository.ApiRequestLogRepository;
import com.travelalbum.domain.repository.HelpArticleRepository;
import com.travelalbum.domain.repository.LocationPhotoRepository;
import com.travelalbum.domain.repository.LocationRepository;
import com.travelalbum.domain.repository.PhoneOtpRequestRepository;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.SmsSendLogRepository;
import com.travelalbum.domain.repository.SubscriptionPaymentRepository;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import com.travelalbum.domain.repository.UserFeedbackRepository;
import com.travelalbum.domain.repository.UserSubscriptionRepository;
import com.travelalbum.service.poster.PosterQuotaService;
import com.travelalbum.security.JwtService;
import com.travelalbum.util.PhoneUtils;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.file.Path;
import java.time.YearMonth;
import java.time.ZoneId;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.regex.Pattern;
import java.util.stream.Collectors;

@Service
public class AdminService {

    private static final Pattern PASSWORD_RULE =
            Pattern.compile("^(?=.*[A-Za-z])(?=.*\\d).{8,}$");

    private final ProfileRepository profileRepository;
    private final SubscriptionPaymentRepository paymentRepository;
    private final HelpArticleRepository helpArticleRepository;
    private final UserFeedbackRepository feedbackRepository;
    private final SubscriptionPlanRepository planRepository;
    private final LocationPhotoRepository photoRepository;
    private final LocationRepository locationRepository;
    private final UserSubscriptionRepository subscriptionRepository;
    private final ApiRequestLogRepository requestLogRepository;
    private final AdminRoleRepository adminRoleRepository;
    private final ClientVersionRepository clientVersionRepository;
    private final AchievementDefinitionRepository achievementRepository;
    private final PhoneOtpRequestRepository otpRequestRepository;
    private final SmsSendLogRepository smsSendLogRepository;
    private final AchievementService achievementService;
    private final PosterQuotaService posterQuotaService;
    private final AvatarStorageService avatarStorageService;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final FeedbackService feedbackService;

    public AdminService(
            ProfileRepository profileRepository,
            SubscriptionPaymentRepository paymentRepository,
            HelpArticleRepository helpArticleRepository,
            UserFeedbackRepository feedbackRepository,
            SubscriptionPlanRepository planRepository,
            LocationPhotoRepository photoRepository,
            LocationRepository locationRepository,
            UserSubscriptionRepository subscriptionRepository,
            ApiRequestLogRepository requestLogRepository,
            AdminRoleRepository adminRoleRepository,
            ClientVersionRepository clientVersionRepository,
            AchievementDefinitionRepository achievementRepository,
            PhoneOtpRequestRepository otpRequestRepository,
            SmsSendLogRepository smsSendLogRepository,
            AchievementService achievementService,
            PosterQuotaService posterQuotaService,
            AvatarStorageService avatarStorageService,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            FeedbackService feedbackService) {
        this.profileRepository = profileRepository;
        this.paymentRepository = paymentRepository;
        this.helpArticleRepository = helpArticleRepository;
        this.feedbackRepository = feedbackRepository;
        this.planRepository = planRepository;
        this.photoRepository = photoRepository;
        this.locationRepository = locationRepository;
        this.subscriptionRepository = subscriptionRepository;
        this.requestLogRepository = requestLogRepository;
        this.adminRoleRepository = adminRoleRepository;
        this.clientVersionRepository = clientVersionRepository;
        this.achievementRepository = achievementRepository;
        this.otpRequestRepository = otpRequestRepository;
        this.smsSendLogRepository = smsSendLogRepository;
        this.achievementService = achievementService;
        this.posterQuotaService = posterQuotaService;
        this.avatarStorageService = avatarStorageService;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.feedbackService = feedbackService;
    }

    @Transactional(readOnly = true)
    public AdminLoginResponse login(AdminLoginRequest req) {
        String phoneE164 = PhoneUtils.toE164(req.phone(), req.countryCode() == null ? "CN" : req.countryCode());
        Profile profile = profileRepository.findByPhoneE164(phoneE164)
                .orElseThrow(() -> new ApiException("otp_invalid", "账号不存在", HttpStatus.UNAUTHORIZED));
        if (!profile.isAdmin()) {
            throw new ApiException("forbidden", "非管理员账号", HttpStatus.FORBIDDEN);
        }
        if (profile.isDisabled()) {
            throw new ApiException("account_disabled", "账号已被禁用", HttpStatus.FORBIDDEN);
        }
        if (!profile.hasPassword() || !passwordEncoder.matches(req.password(), profile.getPasswordHash())) {
            throw new ApiException("otp_invalid", "密码错误", HttpStatus.UNAUTHORIZED);
        }
        String token = jwtService.createAccessToken(profile.getId(), profile.getRole());
        return new AdminLoginResponse(
                token,
                jwtService.accessTtlSeconds(),
                new AdminUserBrief(
                        profile.getId().toString(),
                        profile.getPhoneE164(),
                        profile.getDisplayName(),
                        profile.getRole()));
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminUserItem> listUsers(
            String keyword, String role, boolean appOnly, String platform, int page, int size) {
        Page<Profile> result = profileRepository.search(
                blankToNull(keyword),
                blankToNull(role),
                appOnly,
                blankToNull(platform),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        List<Profile> profiles = result.getContent();
        List<UUID> ids = profiles.stream().map(Profile::getId).toList();

        Map<UUID, Integer> cityCounts = new HashMap<>();
        Map<UUID, String> tiers = new HashMap<>();
        if (!ids.isEmpty()) {
            for (Object[] row : locationRepository.countVisitedGroupedByUserIds(ids)) {
                cityCounts.put((UUID) row[0], ((Number) row[1]).intValue());
            }
            for (UserSubscriptionEntity sub : subscriptionRepository.findByUser_IdIn(ids)) {
                tiers.put(sub.getUser().getId(), sub.getTier());
            }
        }

        List<AdminUserItem> items = profiles.stream()
                .map(p -> toUserItem(
                        p,
                        cityCounts.getOrDefault(p.getId(), 0),
                        tiers.getOrDefault(p.getId(), "free")))
                .toList();
        return new PageResponse<>(
                items,
                result.getNumber(),
                result.getSize(),
                result.getTotalElements(),
                result.getTotalPages());
    }

    @Transactional(readOnly = true)
    public AdminUserItem getUser(UUID id) {
        Profile profile = profileRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        int cityCount = (int) locationRepository.countByUser_IdAndDeletedAtIsNullAndStatus(id, "visited");
        String tier = subscriptionRepository.findByUser_Id(id)
                .map(UserSubscriptionEntity::getTier)
                .orElse("free");
        return toUserItem(profile, cityCount, tier);
    }

    @Transactional
    public AdminUserItem updateUser(UUID id, UpdateUserRequest req) {
        Profile profile = profileRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (req.displayName() != null && !req.displayName().isBlank()) {
            profile.setDisplayName(req.displayName().trim());
        }
        if (req.role() != null && !req.role().isBlank()) {
            String nextRole = req.role().trim().toUpperCase();
            if (!"USER".equals(nextRole) && !"ADMIN".equals(nextRole)) {
                throw new ApiException("validation_error", "角色仅支持 USER/ADMIN", HttpStatus.BAD_REQUEST);
            }
            profile.setRole(nextRole);
        }
        if (req.disabled() != null) {
            profile.setDisabled(req.disabled());
        }
        int cityCount = (int) locationRepository.countByUser_IdAndDeletedAtIsNullAndStatus(id, "visited");
        String tier = subscriptionRepository.findByUser_Id(id)
                .map(UserSubscriptionEntity::getTier)
                .orElse("free");
        return toUserItem(profile, cityCount, tier);
    }

    @Transactional
    public AdminUserItem resetUserPassword(UUID id, ResetUserPasswordRequest req) {
        Profile profile = profileRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        String password = req.newPassword() == null ? "" : req.newPassword().trim();
        if (!PASSWORD_RULE.matcher(password).matches()) {
            throw new ApiException("validation_error", "密码至少 8 位，且包含字母和数字", HttpStatus.BAD_REQUEST);
        }
        profile.setPasswordHash(passwordEncoder.encode(password));
        profile.setPasswordSetAt(Instant.now());
        int cityCount = (int) locationRepository.countByUser_IdAndDeletedAtIsNullAndStatus(id, "visited");
        String tier = subscriptionRepository.findByUser_Id(id)
                .map(UserSubscriptionEntity::getTier)
                .orElse("free");
        return toUserItem(profile, cityCount, tier);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminSmsOtpItem> listSmsOtps(String phone, String purpose, int page, int size) {
        Page<PhoneOtpRequest> result = otpRequestRepository.search(
                blankToNull(phone),
                blankToNull(purpose),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toSmsOtpItem);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminSmsSendLogItem> listSmsSendLogs(
            String phone, String purpose, Boolean success, int page, int size) {
        Page<SmsSendLog> result = smsSendLogRepository.search(
                blankToNull(phone),
                blankToNull(purpose),
                success,
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toSmsSendLogItem);
    }

    @Transactional(readOnly = true)
    public AvatarStorageService.AvatarContent openUserAvatar(UUID userId) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (profile.getAvatarUrl() == null || profile.getAvatarUrl().isBlank()) {
            throw new ApiException("not_found", "头像不存在", HttpStatus.NOT_FOUND);
        }
        return avatarStorageService.openUserAvatar(userId);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminOrderItem> listOrders(UUID userId, String status, String keyword, int page, int size) {
        Page<SubscriptionPayment> result = paymentRepository.search(
                userId,
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toOrderItem);
    }

    @Transactional(readOnly = true)
    public List<HelpArticleItem> listHelpArticles(boolean publishedOnly) {
        List<HelpArticle> list = publishedOnly
                ? helpArticleRepository.findAllPublishedOrdered()
                : helpArticleRepository.findAllByOrderBySortOrderAscCreatedAtAsc();
        return list.stream().map(this::toHelpItem).toList();
    }

    @Transactional(readOnly = true)
    public HelpFaqResponse publicFaqs() {
        List<HelpArticle> articles = helpArticleRepository.findAllPublishedOrdered();
        Map<String, List<HelpFaqItem>> grouped = new LinkedHashMap<>();
        Instant latest = null;
        for (HelpArticle a : articles) {
            grouped.computeIfAbsent(a.getSection(), k -> new ArrayList<>())
                    .add(new HelpFaqItem(
                            a.getId().toString(),
                            a.getSection(),
                            a.getQuestion(),
                            a.getAnswer(),
                            a.getSortOrder()));
            if (latest == null || (a.getUpdatedAt() != null && a.getUpdatedAt().isAfter(latest))) {
                latest = a.getUpdatedAt();
            }
        }
        List<HelpFaqSection> sections = grouped.entrySet().stream()
                .map(e -> new HelpFaqSection(e.getKey(), e.getValue()))
                .toList();
        return new HelpFaqResponse(sections, latest);
    }

    @Transactional
    public HelpArticleItem createHelp(UpsertHelpArticleRequest req) {
        HelpArticle article = new HelpArticle();
        applyHelp(article, req);
        helpArticleRepository.save(article);
        return toHelpItem(article);
    }

    @Transactional
    public HelpArticleItem updateHelp(UUID id, UpsertHelpArticleRequest req) {
        HelpArticle article = helpArticleRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "帮助条目不存在", HttpStatus.NOT_FOUND));
        applyHelp(article, req);
        return toHelpItem(article);
    }

    @Transactional
    public void deleteHelp(UUID id) {
        if (!helpArticleRepository.existsById(id)) {
            throw new ApiException("not_found", "帮助条目不存在", HttpStatus.NOT_FOUND);
        }
        helpArticleRepository.deleteById(id);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminFeedbackItem> listFeedbacks(String status, String keyword, int page, int size) {
        Page<UserFeedback> result = feedbackRepository.search(
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toFeedbackItem);
    }

    @Transactional(readOnly = true)
    public AdminBadgesResponse badges() {
        return new AdminBadgesResponse(
                feedbackRepository.countByStatusIgnoreCase("OPEN"),
                photoRepository.countByDeletedAtIsNullAndModerationStatus("PENDING"));
    }

    @Transactional
    public AdminFeedbackItem replyFeedback(UUID id, ReplyFeedbackRequest req) {
        feedbackService.replyAsStaff(
                id,
                new com.travelalbum.api.dto.FeedbackDtos.ReplyFeedbackRequest(req.reply()));
        UserFeedback feedback = feedbackRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "反馈不存在", HttpStatus.NOT_FOUND));
        return toFeedbackItem(feedback);
    }

    @Transactional(readOnly = true)
    public List<AdminPlanItem> listPlans() {
        return planRepository.findAll().stream().map(this::toPlanItem).toList();
    }

    @Transactional
    public AdminPlanItem updatePlan(String tier, UpsertPlanRequest req) {
        SubscriptionPlanEntity plan = planRepository.findById(tier)
                .orElseThrow(() -> new ApiException("not_found", "套餐不存在", HttpStatus.NOT_FOUND));
        if (req.name() != null && !req.name().isBlank()) {
            plan.setName(req.name().trim());
        }
        if (req.tagline() != null) {
            plan.setTagline(req.tagline());
        }
        if (req.yearlyPriceCents() != null) {
            plan.setYearlyPriceCents(req.yearlyPriceCents());
        }
        if (req.monthlyPriceCents() != null) {
            plan.setMonthlyPriceCents(req.monthlyPriceCents());
        }
        if (req.originalYearlyPriceCents() != null) {
            plan.setOriginalYearlyPriceCents(req.originalYearlyPriceCents());
        }
        if (req.maxAlbums() != null) {
            plan.setMaxAlbums(req.maxAlbums() < 0 ? null : req.maxAlbums());
        }
        if (req.maxPhotosPerLocation() != null) {
            plan.setMaxPhotosPerLocation(req.maxPhotosPerLocation() < 0 ? null : req.maxPhotosPerLocation());
        }
        if (req.cloudBackup() != null) {
            plan.setCloudBackup(req.cloudBackup());
        }
        if (req.posterTemplates() != null) {
            plan.setPosterTemplates(req.posterTemplates());
        }
        if (req.aiTravelSummary() != null) {
            plan.setAiTravelSummary(req.aiTravelSummary());
        }
        if (req.collaborationMapMembers() != null) {
            plan.setCollaborationMapMembers(req.collaborationMapMembers() < 0 ? null : req.collaborationMapMembers());
        }
        if (req.supportsTrial() != null) {
            plan.setSupportsTrial(req.supportsTrial());
        }
        if (req.trialDays() != null) {
            plan.setTrialDays(req.trialDays());
        }
        if (req.active() != null) {
            plan.setActive(req.active());
        }
        return toPlanItem(plan);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminPhotoItem> listPhotos(UUID userId, String status, String keyword, int page, int size) {
        Page<LocationPhoto> result = photoRepository.searchForModeration(
                userId,
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toPhotoItem);
    }

    @Transactional
    public AdminPhotoItem moderatePhoto(UUID id, ModeratePhotoRequest req) {
        LocationPhoto photo = photoRepository.findById(id)
                .filter(p -> p.getDeletedAt() == null)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));
        String status = req.status().trim().toUpperCase();
        if (!List.of("PASS", "PENDING", "BLOCK").contains(status)) {
            throw new ApiException("validation_error", "状态仅支持 PASS/PENDING/BLOCK", HttpStatus.BAD_REQUEST);
        }
        photo.setModerationStatus(status);
        photo.setModerationReason(req.reason() == null || req.reason().isBlank()
                ? ("人工审核：" + status)
                : req.reason().trim());
        return toPhotoItem(photo);
    }

    @Transactional(readOnly = true)
    public LocationPhoto requirePhoto(UUID id) {
        return photoRepository.findById(id)
                .filter(p -> p.getDeletedAt() == null)
                .orElseThrow(() -> new ApiException("not_found", "照片不存在", HttpStatus.NOT_FOUND));
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminTravelItem> listTravels(UUID userId, String status, String keyword, int page, int size) {
        Page<Location> result = locationRepository.searchAdmin(
                userId,
                blankToNull(status),
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toTravelItem);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminWishlistItem> listWishlist(UUID userId, String keyword, int page, int size) {
        Page<Location> result = locationRepository.searchAdmin(
                userId,
                "wishlist",
                blankToNull(keyword),
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toWishlistItem);
    }

    @Transactional
    public void deleteWishlist(UUID id) {
        Location location = locationRepository.findById(id)
                .filter(l -> l.getDeletedAt() == null && "wishlist".equals(l.getStatus()))
                .orElseThrow(() -> new ApiException("not_found", "心愿不存在", HttpStatus.NOT_FOUND));
        location.setDeletedAt(Instant.now());
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminRequestLogItem> listRequestLogs(
            String method, String path, Integer statusCode, int page, int size) {
        Page<ApiRequestLog> result = requestLogRepository.search(
                blankToNull(method),
                blankToNull(path),
                statusCode,
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        return pageOf(result, this::toRequestLogItem);
    }

    @Transactional(readOnly = true)
    public List<RoutePermissionItem> listRoutePermissions() {
        return AdminRoutePermissions.ALL.stream()
                .map(p -> new RoutePermissionItem(p.key(), p.label()))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<AdminRoleItem> listRoles() {
        return adminRoleRepository.findAll(Sort.by(Sort.Direction.ASC, "code")).stream()
                .map(this::toRoleItem)
                .toList();
    }

    @Transactional
    public AdminRoleItem createRole(UpsertAdminRoleRequest req) {
        String code = req.code().trim().toUpperCase();
        if (adminRoleRepository.existsByCode(code)) {
            throw new ApiException("validation_error", "角色编码已存在", HttpStatus.BAD_REQUEST);
        }
        AdminRoleEntity role = new AdminRoleEntity();
        role.setCode(code);
        applyRole(role, req);
        role.setSystemRole(false);
        adminRoleRepository.save(role);
        return toRoleItem(role);
    }

    @Transactional
    public AdminRoleItem updateRole(UUID id, UpsertAdminRoleRequest req) {
        AdminRoleEntity role = adminRoleRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "角色不存在", HttpStatus.NOT_FOUND));
        String code = req.code().trim().toUpperCase();
        if (adminRoleRepository.existsByCodeAndIdNot(code, id)) {
            throw new ApiException("validation_error", "角色编码已存在", HttpStatus.BAD_REQUEST);
        }
        role.setCode(code);
        applyRole(role, req);
        return toRoleItem(role);
    }

    @Transactional
    public void deleteRole(UUID id) {
        AdminRoleEntity role = adminRoleRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "角色不存在", HttpStatus.NOT_FOUND));
        if (role.isSystemRole()) {
            throw new ApiException("validation_error", "系统内置角色不可删除", HttpStatus.BAD_REQUEST);
        }
        adminRoleRepository.delete(role);
    }

    @Transactional
    public AdminOrderItem refundOrder(UUID orderId, RefundOrderRequest req) {
        SubscriptionPayment payment = paymentRepository.findById(orderId)
                .orElseThrow(() -> new ApiException("not_found", "订单不存在", HttpStatus.NOT_FOUND));
        if (!"succeeded".equals(payment.getStatus())) {
            throw new ApiException("validation_error", "仅成功支付的订单可退款", HttpStatus.BAD_REQUEST);
        }
        payment.setStatus("refunded");
        paymentRepository.save(payment);

        Profile user = payment.getUser();
        UserSubscriptionEntity sub = subscriptionRepository.findByUser_Id(user.getId())
                .orElse(null);
        if (sub != null && payment.getTier().equals(sub.getTier())) {
            sub.setTier("free");
            sub.setStatus("active");
            sub.setTrialing(false);
            sub.setTrialEndsAt(null);
            sub.setCurrentPeriodEnd(null);
            subscriptionRepository.save(sub);
        }
        return toOrderItem(payment);
    }

    @Transactional
    public ExtendSubscriptionResponse extendSubscription(UUID userId, ExtendSubscriptionRequest req) {
        if (req.days() <= 0 || req.days() > 3650) {
            throw new ApiException("validation_error", "补时长天数需在 1~3650 之间", HttpStatus.BAD_REQUEST);
        }
        Profile user = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        if (user.isGuest() || user.isAdmin()) {
            throw new ApiException("validation_error", "仅 App 用户可补时长", HttpStatus.BAD_REQUEST);
        }

        UserSubscriptionEntity sub = subscriptionRepository.findByUser_Id(userId)
                .orElseGet(() -> {
                    UserSubscriptionEntity created = new UserSubscriptionEntity();
                    created.setUser(user);
                    created.setTier("pro");
                    created.setBillingCycle("yearly");
                    created.setStatus("active");
                    return created;
                });

        if ("free".equals(sub.getTier())) {
            sub.setTier("pro");
        }
        sub.setStatus("active");
        sub.setTrialing(false);
        sub.setTrialEndsAt(null);

        Instant base = sub.getCurrentPeriodEnd();
        Instant now = Instant.now();
        if (base == null || base.isBefore(now)) {
            base = now;
            sub.setCurrentPeriodStart(now);
        }
        sub.setCurrentPeriodEnd(base.plus(req.days(), ChronoUnit.DAYS));
        subscriptionRepository.save(sub);

        return new ExtendSubscriptionResponse(
                userId.toString(),
                sub.getTier(),
                sub.getCurrentPeriodStart(),
                base,
                sub.getCurrentPeriodEnd());
    }

    @Transactional(readOnly = true)
    public List<ClientVersionItem> listVersions(String platform) {
        List<ClientVersion> list = blankToNull(platform) == null
                ? clientVersionRepository.findAllByOrderByPlatformAscVersionCodeDesc()
                : clientVersionRepository.findByPlatformOrderByVersionCodeDesc(platform.trim().toUpperCase());
        return list.stream().map(this::toVersionItem).toList();
    }

    @Transactional
    public ClientVersionItem createVersion(UpsertClientVersionRequest req) {
        ClientVersion version = new ClientVersion();
        applyVersion(version, req);
        clientVersionRepository.save(version);
        return toVersionItem(version);
    }

    @Transactional
    public ClientVersionItem updateVersion(UUID id, UpsertClientVersionRequest req) {
        ClientVersion version = clientVersionRepository.findById(id)
                .orElseThrow(() -> new ApiException("not_found", "版本不存在", HttpStatus.NOT_FOUND));
        applyVersion(version, req);
        return toVersionItem(version);
    }

    @Transactional
    public void deleteVersion(UUID id) {
        if (!clientVersionRepository.existsById(id)) {
            throw new ApiException("not_found", "版本不存在", HttpStatus.NOT_FOUND);
        }
        clientVersionRepository.deleteById(id);
    }

    @Transactional(readOnly = true)
    public List<AchievementItem> listAchievements() {
        return achievementService.listAll().stream().map(this::toAchievementItem).toList();
    }

    @Transactional
    public AchievementItem upsertAchievement(UpsertAchievementRequest req) {
        AchievementDefinition def = achievementRepository.findById(req.level())
                .orElseGet(AchievementDefinition::new);
        def.setLevel(req.level());
        def.setMinCities(req.minCities());
        def.setTitle(req.title().trim());
        def.setDescription(req.description() == null ? null : req.description().trim());
        def.setIconKey(req.iconKey() == null ? null : req.iconKey().trim());
        def.setMilestone(req.milestone() != null && req.milestone());
        AchievementDefinition saved = achievementService.upsert(def);
        return toAchievementItem(saved);
    }

    @Transactional
    public List<AchievementItem> resetAppAchievements() {
        achievementService.syncAppCatalog();
        return listAchievements();
    }

    @Transactional
    public void deleteAchievement(int level) {
        if (AchievementCatalog.APP.stream().anyMatch(e -> e.level() == level)) {
            throw new ApiException("validation_error", "App 内置等级不可删除", HttpStatus.BAD_REQUEST);
        }
        if (!achievementRepository.existsById(level)) {
            throw new ApiException("not_found", "成就不存在", HttpStatus.NOT_FOUND);
        }
        achievementService.delete(level);
    }

    @Transactional(readOnly = true)
    public PageResponse<AdminPostcardQuotaItem> listPostcardQuota(UUID userId, String keyword, int page, int size) {
        if (userId != null) {
            profileRepository.findById(userId)
                    .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
            List<AdminPostcardQuotaItem> items = List.of(toPostcardQuotaItem(userId));
            return new PageResponse<>(items, 0, 1, 1, 1);
        }
        Page<Profile> result = profileRepository.search(
                blankToNull(keyword),
                null,
                true,
                null,
                PageRequest.of(Math.max(page, 0), clampSize(size), Sort.by(Sort.Direction.DESC, "createdAt")));
        List<AdminPostcardQuotaItem> items = result.getContent().stream()
                .map(p -> toPostcardQuotaItem(p.getId()))
                .toList();
        return new PageResponse<>(
                items,
                result.getNumber(),
                result.getSize(),
                result.getTotalElements(),
                result.getTotalPages());
    }

    @Transactional
    public AdminPostcardQuotaItem updatePostcardQuota(UUID userId, UpdatePostcardQuotaRequest req) {
        profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));
        posterQuotaService.adminSetUsedCount(userId, req.usedCount());
        return toPostcardQuotaItem(userId);
    }

    @Transactional(readOnly = true)
    public RevenueStatsResponse revenueStats(int months, String platform) {
        int count = Math.min(Math.max(months, 1), 24);
        ZoneId zone = PosterQuotaService.ZONE;
        YearMonth current = YearMonth.now(zone);
        YearMonth startMonth = current.minusMonths(count - 1L);
        String platformFilter = blankToNull(platform);

        Instant rangeStart = startMonth.atDay(1).atStartOfDay(zone).toInstant();
        Instant rangeEnd = current.plusMonths(1).atDay(1).atStartOfDay(zone).toInstant();

        List<SubscriptionPayment> payments = paymentRepository
                .findByStatusAndPaidAtIsNotNullAndPaidAtBetween("succeeded", rangeStart, rangeEnd);
        List<SubscriptionPayment> refunds = paymentRepository
                .findByStatusAndPaidAtIsNotNullAndPaidAtBetween("refunded", rangeStart, rangeEnd);

        Map<String, RevenuePeriodItem> revenueMap = new LinkedHashMap<>();
        Map<String, UserPeriodItem> userMap = new LinkedHashMap<>();
        for (int i = 0; i < count; i++) {
            String key = startMonth.plusMonths(i).toString();
            revenueMap.put(key, new RevenuePeriodItem(key, 0, 0, 0, 0));
            userMap.put(key, new UserPeriodItem(key, 0, 0, 0, 0, 0));
        }

        for (SubscriptionPayment p : payments) {
            String key = YearMonth.from(p.getPaidAt().atZone(zone)).toString();
            RevenuePeriodItem item = revenueMap.get(key);
            if (item != null) {
                revenueMap.put(key, new RevenuePeriodItem(
                        key,
                        item.revenueCents() + p.getAmountCents(),
                        item.orderCount() + 1,
                        item.refundCount(),
                        item.refundCents()));
            }
        }
        for (SubscriptionPayment p : refunds) {
            String key = YearMonth.from(p.getPaidAt().atZone(zone)).toString();
            RevenuePeriodItem item = revenueMap.get(key);
            if (item != null) {
                revenueMap.put(key, new RevenuePeriodItem(
                        key,
                        item.revenueCents(),
                        item.orderCount(),
                        item.refundCount() + 1,
                        item.refundCents() + p.getAmountCents()));
            }
        }

        for (int i = 0; i < count; i++) {
            YearMonth ym = startMonth.plusMonths(i);
            Instant monthStart = ym.atDay(1).atStartOfDay(zone).toInstant();
            Instant monthEnd = ym.plusMonths(1).atDay(1).atStartOfDay(zone).toInstant();
            List<Profile> newUsers = profileRepository.findRegisteredUsersCreatedBetween(
                    monthStart, monthEnd, platformFilter);
            int app = 0;
            int mini = 0;
            int web = 0;
            int unknown = 0;
            for (Profile u : newUsers) {
                String cp = u.getClientPlatform() == null ? "UNKNOWN" : u.getClientPlatform().toUpperCase();
                switch (cp) {
                    case "APP" -> app++;
                    case "MINIPROGRAM" -> mini++;
                    case "WEB" -> web++;
                    default -> unknown++;
                }
            }
            userMap.put(ym.toString(), new UserPeriodItem(
                    ym.toString(), newUsers.size(), app, mini, web, unknown));
        }

        List<RevenuePeriodItem> revenueDetails = new ArrayList<>(revenueMap.values());
        List<UserPeriodItem> userDetails = new ArrayList<>(userMap.values());

        String currentKey = current.toString();
        RevenuePeriodItem curRev = revenueMap.get(currentKey);
        UserPeriodItem curUser = userMap.get(currentKey);
        long curRevenue = curRev != null ? curRev.revenueCents() : 0;
        int curOrders = curRev != null ? curRev.orderCount() : 0;
        int curNewUsers = curUser != null ? curUser.newUserCount() : 0;

        YearMonth prevMonth = current.minusMonths(1);
        YearMonth prevYear = current.minusYears(1);
        long prevMonthRevenue = revenueMap.containsKey(prevMonth.toString())
                ? revenueMap.get(prevMonth.toString()).revenueCents() : 0;
        long prevYearRevenue = revenueMap.containsKey(prevYear.toString())
                ? revenueMap.get(prevYear.toString()).revenueCents() : 0;
        int prevMonthUsers = userMap.containsKey(prevMonth.toString())
                ? userMap.get(prevMonth.toString()).newUserCount() : 0;
        int prevYearUsers = userMap.containsKey(prevYear.toString())
                ? userMap.get(prevYear.toString()).newUserCount() : 0;

        RevenueCompareItem revenueSummary = new RevenueCompareItem(
                currentKey,
                curRevenue,
                curOrders,
                pctChange(curRevenue, prevMonthRevenue),
                pctChange(curRevenue, prevYearRevenue));

        UserCompareItem userSummary = new UserCompareItem(
                currentKey,
                curNewUsers,
                pctChange(curNewUsers, prevMonthUsers),
                pctChange(curNewUsers, prevYearUsers));

        List<RevenueCompareItem> revenuePeriods = revenueDetails.stream()
                .map(p -> {
                    YearMonth ym = YearMonth.parse(p.period());
                    long momBase = revenueMap.containsKey(ym.minusMonths(1).toString())
                            ? revenueMap.get(ym.minusMonths(1).toString()).revenueCents() : 0;
                    long yoyBase = revenueMap.containsKey(ym.minusYears(1).toString())
                            ? revenueMap.get(ym.minusYears(1).toString()).revenueCents() : 0;
                    return new RevenueCompareItem(
                            p.period(),
                            p.revenueCents(),
                            p.orderCount(),
                            pctChange(p.revenueCents(), momBase),
                            pctChange(p.revenueCents(), yoyBase));
                })
                .toList();

        List<UserCompareItem> userPeriods = userDetails.stream()
                .map(p -> {
                    YearMonth ym = YearMonth.parse(p.period());
                    int momBase = userMap.containsKey(ym.minusMonths(1).toString())
                            ? userMap.get(ym.minusMonths(1).toString()).newUserCount() : 0;
                    int yoyBase = userMap.containsKey(ym.minusYears(1).toString())
                            ? userMap.get(ym.minusYears(1).toString()).newUserCount() : 0;
                    return new UserCompareItem(
                            p.period(),
                            p.newUserCount(),
                            pctChange(p.newUserCount(), momBase),
                            pctChange(p.newUserCount(), yoyBase));
                })
                .toList();

        List<PlatformCountItem> platformBreakdown = List.of(
                new PlatformCountItem("APP", "App", curUser != null ? curUser.appCount() : 0),
                new PlatformCountItem("MINIPROGRAM", "小程序", curUser != null ? curUser.miniprogramCount() : 0),
                new PlatformCountItem("WEB", "Web", curUser != null ? curUser.webCount() : 0),
                new PlatformCountItem("UNKNOWN", "未知", curUser != null ? curUser.unknownCount() : 0));

        return new RevenueStatsResponse(
                revenueSummary,
                userSummary,
                revenuePeriods,
                revenueDetails,
                userPeriods,
                userDetails,
                platformBreakdown);
    }

    private static Double pctChange(int current, int base) {
        return pctChange((long) current, (long) base);
    }

    private AdminPostcardQuotaItem toPostcardQuotaItem(UUID userId) {
        Profile profile = profileRepository.findById(userId).orElseThrow();
        PosterQuotaResponse quota = posterQuotaService.getQuota(userId);
        return new AdminPostcardQuotaItem(
                userId.toString(),
                profile.getDisplayName(),
                profile.getPhoneE164(),
                quota.tier(),
                quota.periodKey(),
                quota.planLimit(),
                quota.planUsed(),
                quota.planRemaining(),
                quota.creditBalance(),
                quota.totalRemaining());
    }

    private void applyVersion(ClientVersion version, UpsertClientVersionRequest req) {
        String platform = req.platform().trim().toUpperCase();
        if (!"APP".equals(platform) && !"MINIPROGRAM".equals(platform)) {
            throw new ApiException("validation_error", "平台仅支持 APP / MINIPROGRAM", HttpStatus.BAD_REQUEST);
        }
        if (req.versionCode() <= 0) {
            throw new ApiException("validation_error", "版本号必须大于 0", HttpStatus.BAD_REQUEST);
        }
        version.setPlatform(platform);
        version.setVersionName(req.versionName().trim());
        version.setVersionCode(req.versionCode());
        version.setMinSupportedCode(req.minSupportedCode());
        version.setForceUpdate(req.forceUpdate() != null && req.forceUpdate());
        version.setReleaseNotes(req.releaseNotes());
        version.setDownloadUrl(req.downloadUrl());
        version.setPublishedAt(req.publishedAt() == null ? Instant.now() : req.publishedAt());
        version.setActive(req.active() == null || req.active());
    }

    private ClientVersionItem toVersionItem(ClientVersion v) {
        return new ClientVersionItem(
                v.getId().toString(),
                v.getPlatform(),
                v.getVersionName(),
                v.getVersionCode(),
                v.getMinSupportedCode(),
                v.isForceUpdate(),
                v.getReleaseNotes(),
                v.getDownloadUrl(),
                v.getPublishedAt(),
                v.isActive(),
                v.getCreatedAt(),
                v.getUpdatedAt());
    }

    private AchievementItem toAchievementItem(AchievementDefinition d) {
        return new AchievementItem(
                d.getLevel(),
                d.getMinCities(),
                d.getTitle(),
                d.getDescription(),
                d.getIconKey(),
                d.isMilestone(),
                d.getUpdatedAt());
    }

    private static Double pctChange(long current, long base) {
        if (base == 0) {
            return current == 0 ? 0.0 : null;
        }
        return Math.round((current - base) * 10000.0 / base) / 100.0;
    }

    private void applyHelp(HelpArticle article, UpsertHelpArticleRequest req) {
        article.setSection(req.section().trim());
        article.setQuestion(req.question().trim());
        article.setAnswer(req.answer().trim());
        article.setSortOrder(req.sortOrder() == null ? 0 : req.sortOrder());
        article.setPublished(req.published() == null || req.published());
    }

    private AdminUserItem toUserItem(Profile p, int cityCount, String subscriptionTier) {
        boolean hasAvatar = p.getAvatarUrl() != null && !p.getAvatarUrl().isBlank();
        int level = achievementService.levelOf(cityCount);
        return new AdminUserItem(
                p.getId().toString(),
                p.getPhoneE164(),
                p.getDisplayName(),
                hasAvatar ? "/v1/admin/users/" + p.getId() + "/avatar" : null,
                p.getEmail(),
                p.getRole(),
                p.isDisabled(),
                p.isRegistrationCompleted(),
                p.isGuest(),
                p.getCreatedAt(),
                p.getPendingDeletionAt(),
                cityCount,
                level,
                achievementService.titleOf(cityCount),
                subscriptionTier == null || subscriptionTier.isBlank() ? "free" : subscriptionTier,
                p.getClientPlatform() == null || p.getClientPlatform().isBlank()
                        ? "UNKNOWN" : p.getClientPlatform().toUpperCase(),
                p.hasPassword(),
                p.getPasswordSetAt());
    }

    private AdminSmsOtpItem toSmsOtpItem(PhoneOtpRequest otp) {
        Instant now = Instant.now();
        String status;
        if (otp.getConsumedAt() != null) {
            status = "CONSUMED";
        } else if (otp.getExpiresAt() != null && otp.getExpiresAt().isBefore(now)) {
            status = "EXPIRED";
        } else {
            status = "VALID";
        }
        return new AdminSmsOtpItem(
                otp.getId().toString(),
                otp.getPhoneE164(),
                otp.getPurpose(),
                status,
                otp.getDevCode(),
                otp.getAttempts(),
                otp.getMaxAttempts(),
                otp.getExpiresAt(),
                otp.getConsumedAt(),
                otp.getCreatedAt(),
                otp.getDeviceId());
    }

    private AdminSmsSendLogItem toSmsSendLogItem(SmsSendLog log) {
        return new AdminSmsSendLogItem(
                log.getId().toString(),
                log.getPhoneE164(),
                log.getPurpose(),
                log.isSuccess(),
                log.getFailureReason(),
                log.isCaptchaPassed(),
                log.getOtpRequestId() != null ? log.getOtpRequestId().toString() : null,
                log.getDeviceId(),
                log.getCreatedAt());
    }

    private AdminOrderItem toOrderItem(SubscriptionPayment p) {
        Profile u = p.getUser();
        Instant periodStart = null;
        Instant periodEnd = null;
        if (p.getSubscriptionId() != null) {
            var subOpt = subscriptionRepository.findById(p.getSubscriptionId());
            if (subOpt.isPresent()) {
                periodStart = subOpt.get().getCurrentPeriodStart();
                periodEnd = subOpt.get().getCurrentPeriodEnd();
            }
        }
        if (periodEnd == null) {
            var subOpt = subscriptionRepository.findByUser_Id(u.getId());
            if (subOpt.isPresent()) {
                periodStart = subOpt.get().getCurrentPeriodStart();
                periodEnd = subOpt.get().getCurrentPeriodEnd();
            }
        }
        return new AdminOrderItem(
                p.getId().toString(),
                u.getId().toString(),
                u.getDisplayName(),
                u.getPhoneE164(),
                p.getTier(),
                p.getBillingCycle(),
                p.getAmountCents(),
                p.getCurrency(),
                p.getPaymentChannel(),
                p.getStatus(),
                p.getPaidAt(),
                p.getCreatedAt(),
                periodStart,
                periodEnd);
    }

    private HelpArticleItem toHelpItem(HelpArticle a) {
        return new HelpArticleItem(
                a.getId().toString(),
                a.getSection(),
                a.getQuestion(),
                a.getAnswer(),
                a.getSortOrder(),
                a.isPublished(),
                a.getCreatedAt(),
                a.getUpdatedAt());
    }

    private AdminFeedbackItem toFeedbackItem(UserFeedback f) {
        Profile u = f.getUser();
        List<AdminFeedbackMessage> messages = feedbackService.listMessages(f.getId()).stream()
                .map(m -> new AdminFeedbackMessage(
                        m.id(),
                        m.sender(),
                        m.content(),
                        m.createdAt()))
                .toList();
        return new AdminFeedbackItem(
                f.getId().toString(),
                u.getId().toString(),
                u.getDisplayName(),
                u.getPhoneE164(),
                f.getContent(),
                f.getStatus(),
                f.getReply(),
                f.getRepliedAt(),
                f.getCreatedAt(),
                messages);
    }

    private AdminPlanItem toPlanItem(SubscriptionPlanEntity p) {
        return new AdminPlanItem(
                p.getTier(),
                p.getName(),
                p.getTagline(),
                p.getYearlyPriceCents(),
                p.getMonthlyPriceCents(),
                p.getOriginalYearlyPriceCents(),
                p.getMaxAlbums(),
                p.getMaxPhotosPerLocation(),
                p.isCloudBackup(),
                p.getPosterTemplates(),
                p.isAiTravelSummary(),
                p.getCollaborationMapMembers(),
                p.isSupportsTrial(),
                p.getTrialDays(),
                p.isActive());
    }

    private AdminPhotoItem toPhotoItem(LocationPhoto p) {
        return new AdminPhotoItem(
                p.getId().toString(),
                p.getUser().getId().toString(),
                p.getUser().getDisplayName(),
                p.getLocation().getId().toString(),
                p.getLocation().getName(),
                p.getModerationStatus(),
                p.getModerationReason(),
                p.getModerationRiskLevel(),
                p.getMimeType(),
                p.getWidth(),
                p.getHeight(),
                "/v1/admin/photos/" + p.getId() + "/file",
                p.getCreatedAt());
    }

    private AdminTravelItem toTravelItem(Location l) {
        Profile u = l.getUser();
        return new AdminTravelItem(
                l.getId().toString(),
                u.getId().toString(),
                u.getDisplayName(),
                u.getPhoneE164(),
                l.getName(),
                l.getStatus(),
                l.getVisitStartDate(),
                l.getVisitEndDate(),
                l.getThought(),
                l.getModerationStatus(),
                l.getCreatedAt());
    }

    private AdminWishlistItem toWishlistItem(Location l) {
        Profile u = l.getUser();
        return new AdminWishlistItem(
                l.getId().toString(),
                u.getId().toString(),
                u.getDisplayName(),
                u.getPhoneE164(),
                l.getName(),
                l.getThought(),
                l.getNotes(),
                l.getCreatedAt());
    }

    private AdminRequestLogItem toRequestLogItem(ApiRequestLog log) {
        return new AdminRequestLogItem(
                log.getId().toString(),
                log.getMethod(),
                log.getPath(),
                log.getQueryString(),
                log.getStatusCode(),
                log.getDurationMs(),
                log.getUserId() != null ? log.getUserId().toString() : null,
                log.getClientIp(),
                log.getUserAgent(),
                log.getCreatedAt());
    }

    private AdminRoleItem toRoleItem(AdminRoleEntity role) {
        return new AdminRoleItem(
                role.getId().toString(),
                role.getCode(),
                role.getName(),
                role.getDescription(),
                parsePermissions(role.getPermissions()),
                role.isSystemRole(),
                role.getCreatedAt(),
                role.getUpdatedAt());
    }

    private void applyRole(AdminRoleEntity role, UpsertAdminRoleRequest req) {
        role.setName(req.name().trim());
        role.setDescription(req.description() == null ? null : req.description().trim());
        List<String> permissions = req.permissions();
        if (permissions == null || permissions.isEmpty()) {
            throw new ApiException("validation_error", "请至少选择一个路由权限", HttpStatus.BAD_REQUEST);
        }
        if (permissions.contains("*")) {
            role.setPermissions("*");
            return;
        }
        List<String> validKeys = AdminRoutePermissions.ALL.stream()
                .map(AdminRoutePermissions.RoutePermission::key)
                .toList();
        List<String> normalized = permissions.stream()
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .distinct()
                .toList();
        for (String key : normalized) {
            if (!validKeys.contains(key)) {
                throw new ApiException("validation_error", "无效的路由权限: " + key, HttpStatus.BAD_REQUEST);
            }
        }
        role.setPermissions(String.join(",", normalized));
    }

    private static List<String> parsePermissions(String raw) {
        if (raw == null || raw.isBlank()) {
            return List.of();
        }
        if ("*".equals(raw.trim())) {
            return List.of("*");
        }
        return Arrays.stream(raw.split(","))
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .collect(Collectors.toList());
    }

    private <T, R> PageResponse<R> pageOf(Page<T> page, java.util.function.Function<T, R> mapper) {
        return new PageResponse<>(
                page.getContent().stream().map(mapper).toList(),
                page.getNumber(),
                page.getSize(),
                page.getTotalElements(),
                page.getTotalPages());
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }

    private static int clampSize(int size) {
        if (size <= 0) {
            return 20;
        }
        return Math.min(size, 100);
    }
}
