package com.travelalbum.service;

import com.travelalbum.api.dto.AuthDtos.AuthTokenResponse;
import com.travelalbum.config.AppProperties;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.UserSession;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.UserSessionRepository;
import com.travelalbum.security.JwtService;
import com.travelalbum.util.ClientPlatform;
import com.travelalbum.util.HashUtils;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.UUID;

@Service
public class SessionService {

    private final JwtService jwtService;
    private final UserSessionRepository sessionRepository;
    private final ProfileRepository profileRepository;
    private final ProfileMapper profileMapper;
    private final int refreshTtlDays;

    public SessionService(
            JwtService jwtService,
            UserSessionRepository sessionRepository,
            ProfileRepository profileRepository,
            ProfileMapper profileMapper,
            AppProperties props) {
        this.jwtService = jwtService;
        this.sessionRepository = sessionRepository;
        this.profileRepository = profileRepository;
        this.profileMapper = profileMapper;
        this.refreshTtlDays = props.jwt().refreshTtlDays();
    }

    @Transactional
    public AuthTokenResponse issueTokens(
            Profile user, boolean isNewUser, String deviceId, String platform) {
        return issueTokens(user, isNewUser, deviceId, platform, false);
    }

    @Transactional
    public AuthTokenResponse issueTokens(
            Profile user,
            boolean isNewUser,
            String deviceId,
            String platform,
            boolean accountDeletionCancelled) {
        String refreshPlain = HashUtils.randomToken();
        String refreshHash = HashUtils.sha256Hex(refreshPlain);

        UserSession session = new UserSession();
        session.setUser(user);
        session.setRefreshTokenHash(refreshHash);
        session.setDeviceId(deviceId);
        session.setPlatform(platform);
        session.setExpiresAt(Instant.now().plus(refreshTtlDays, ChronoUnit.DAYS));
        sessionRepository.save(session);

        user.setClientPlatform(ClientPlatform.normalize(platform));
        profileRepository.save(user);

        String access = jwtService.createAccessToken(user.getId(), user.getRole());
        return new AuthTokenResponse(
                access,
                refreshPlain,
                jwtService.accessTtlSeconds(),
                isNewUser,
                accountDeletionCancelled,
                profileMapper.toResponse(user)
        );
    }

    @Transactional
    public AuthTokenResponse rotateRefresh(UserSession session) {
        session.setLastUsedAt(Instant.now());
        session.setRevokedAt(Instant.now());

        Profile user = session.getUser();
        return issueTokens(user, false, session.getDeviceId(), session.getPlatform(), false);
    }

    @Transactional
    public void revokeAllSessions(UUID userId) {
        sessionRepository.revokeAllForUser(userId, Instant.now());
    }
}
