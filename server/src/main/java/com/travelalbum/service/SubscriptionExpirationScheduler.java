package com.travelalbum.service;

import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.entity.UserSubscriptionEntity;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import com.travelalbum.domain.repository.UserSubscriptionRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;

@Service
public class SubscriptionExpirationScheduler {

    private static final Logger log = LoggerFactory.getLogger(SubscriptionExpirationScheduler.class);

    private final UserSubscriptionRepository userSubscriptionRepository;
    private final SubscriptionPlanRepository planRepository;

    public SubscriptionExpirationScheduler(
            UserSubscriptionRepository userSubscriptionRepository,
            SubscriptionPlanRepository planRepository) {
        this.userSubscriptionRepository = userSubscriptionRepository;
        this.planRepository = planRepository;
    }

    @Scheduled(cron = "0 30 2 * * *")
    @Transactional
    public void downgradeExpiredSubscriptions() {
        Instant now = Instant.now();
        List<UserSubscriptionEntity> expired = userSubscriptionRepository
                .findByStatusInAndCurrentPeriodEndBefore(
                        List.of("active", "trialing", "cancelled"), now);
        SubscriptionPlanEntity freePlan = planRepository.findById("free").orElse(null);
        if (freePlan == null) {
            return;
        }
        for (UserSubscriptionEntity sub : expired) {
            if ("free".equals(sub.getTier())) {
                continue;
            }
            sub.setTier("free");
            sub.setStatus("expired");
            sub.setTrialing(false);
            sub.setTrialEndsAt(null);
            sub.setCurrentPeriodEnd(null);
            userSubscriptionRepository.save(sub);
            log.info("Downgraded expired subscription for user {}", sub.getUser().getId());
        }
    }
}
