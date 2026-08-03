package com.travelalbum.service;

import com.travelalbum.domain.entity.Location;
import com.travelalbum.domain.entity.LocationPhoto;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.repository.LocationPhotoRepository;
import com.travelalbum.domain.repository.LocationRepository;
import com.travelalbum.domain.repository.PhoneOtpRequestRepository;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.UserSubscriptionRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

@Service
public class AccountDeletionService {

    private static final Logger log = LoggerFactory.getLogger(AccountDeletionService.class);
    private static final int CALM_PERIOD_DAYS = 15;

    private final ProfileRepository profileRepository;
    private final LocationRepository locationRepository;
    private final LocationPhotoRepository photoRepository;
    private final UserSubscriptionRepository subscriptionRepository;
    private final PhoneOtpRequestRepository otpRepository;
    private final SessionService sessionService;

    public AccountDeletionService(
            ProfileRepository profileRepository,
            LocationRepository locationRepository,
            LocationPhotoRepository photoRepository,
            UserSubscriptionRepository subscriptionRepository,
            PhoneOtpRequestRepository otpRepository,
            SessionService sessionService) {
        this.profileRepository = profileRepository;
        this.locationRepository = locationRepository;
        this.photoRepository = photoRepository;
        this.subscriptionRepository = subscriptionRepository;
        this.otpRepository = otpRepository;
        this.sessionService = sessionService;
    }

    @Transactional
    public void requestDeletion(UUID userId) {
        Profile profile = profileRepository.findById(userId)
                .orElseThrow(() -> new com.travelalbum.api.exception.ApiException(
                        "not_found", "用户不存在", org.springframework.http.HttpStatus.NOT_FOUND));
        profile.setPendingDeletionAt(Instant.now().plus(CALM_PERIOD_DAYS, ChronoUnit.DAYS));
        profileRepository.save(profile);
        sessionService.revokeAllSessions(userId);
    }

    @Transactional
    public boolean cancelPendingDeletionIfAny(Profile profile) {
        if (profile.getPendingDeletionAt() == null) {
            return false;
        }
        profile.setPendingDeletionAt(null);
        profileRepository.save(profile);
        return true;
    }

    @Scheduled(cron = "0 0 3 * * *")
    @Transactional
    public void purgeExpiredAccounts() {
        List<Profile> ready = profileRepository.findByPendingDeletionAtBefore(Instant.now());
        for (Profile profile : ready) {
            try {
                purgeUserData(profile.getId());
                profileRepository.delete(profile);
                log.info("Purged account pending deletion: {}", profile.getId());
            } catch (Exception e) {
                log.error("Failed to purge account {}", profile.getId(), e);
            }
        }
    }

    private void purgeUserData(UUID userId) {
        Instant now = Instant.now();
        List<Location> locations = locationRepository.findByUserAndStatus(userId, null);
        for (Location location : locations) {
            location.setDeletedAt(now);
            photoRepository.findActiveByLocationId(location.getId())
                    .forEach(p -> p.setDeletedAt(now));
        }
        subscriptionRepository.findByUser_Id(userId).ifPresent(subscriptionRepository::delete);
        sessionService.revokeAllSessions(userId);
        Profile profile = profileRepository.findById(userId).orElse(null);
        if (profile != null && profile.getPhoneE164() != null) {
            otpRepository.deleteByPhoneE164(profile.getPhoneE164());
        }
    }
}
