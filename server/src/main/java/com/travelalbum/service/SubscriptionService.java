package com.travelalbum.service;

import com.travelalbum.api.dto.SubscriptionDtos;
import com.travelalbum.api.dto.SubscriptionDtos.*;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.SubscriptionPayment;
import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.entity.UserSubscriptionEntity;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.SubscriptionPaymentRepository;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import com.travelalbum.domain.repository.UserSubscriptionRepository;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

@Service
public class SubscriptionService {

    private final SubscriptionPlanRepository planRepository;
    private final UserSubscriptionRepository userSubscriptionRepository;
    private final ProfileRepository profileRepository;
    private final SubscriptionPaymentRepository paymentRepository;

    public SubscriptionService(
            SubscriptionPlanRepository planRepository,
            UserSubscriptionRepository userSubscriptionRepository,
            ProfileRepository profileRepository,
            SubscriptionPaymentRepository paymentRepository) {
        this.planRepository = planRepository;
        this.userSubscriptionRepository = userSubscriptionRepository;
        this.profileRepository = profileRepository;
        this.paymentRepository = paymentRepository;
    }

    @Transactional(readOnly = true)
    public List<SubscriptionPlanResponse> listPlans() {
        return planRepository.findByIsActiveTrueOrderByYearlyPriceCentsAsc().stream()
                .map(this::toPlanResponse)
                .toList();
    }

    @Transactional(readOnly = true)
    public UserSubscriptionResponse getMySubscription(UUID userId) {
        UserSubscriptionEntity sub = userSubscriptionRepository.findByUser_Id(userId)
                .orElse(null);
        String tier = sub != null ? sub.getTier() : "free";
        SubscriptionPlanEntity plan = planRepository.findById(tier)
                .orElseThrow(() -> new ApiException("not_found", "套餐不存在", HttpStatus.NOT_FOUND));

        if (sub == null) {
            return new UserSubscriptionResponse(
                    "free",
                    "yearly",
                    false,
                    null,
                    null,
                    toEntitlements(plan)
            );
        }

        return new UserSubscriptionResponse(
                sub.getTier(),
                sub.getBillingCycle() != null ? sub.getBillingCycle() : "yearly",
                sub.isTrialing(),
                sub.getTrialEndsAt(),
                sub.getCurrentPeriodEnd(),
                toEntitlements(plan)
        );
    }

    @Transactional
    public UserSubscriptionResponse subscribe(UUID userId, SubscribeRequest req) {
        if ("free".equals(req.tier())) {
            return cancelToFree(userId);
        }

        Profile user = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));

        SubscriptionPlanEntity plan = planRepository.findById(req.tier())
                .orElseThrow(() -> new ApiException("not_found", "套餐不存在", HttpStatus.NOT_FOUND));

        UserSubscriptionEntity sub = userSubscriptionRepository.findByUser_Id(userId)
                .orElseGet(() -> {
                    UserSubscriptionEntity created = new UserSubscriptionEntity();
                    created.setUser(user);
                    return created;
                });

        sub.setTier(req.tier());
        sub.setBillingCycle(req.billingCycle());
        sub.setPaymentChannel(req.paymentChannel() != null ? req.paymentChannel() : "manual");
        sub.setStatus("active");
        sub.setTrialing(false);
        sub.setTrialEndsAt(null);
        sub.setCurrentPeriodStart(Instant.now());

        int days = "yearly".equals(req.billingCycle()) ? 365 : 30;
        sub.setCurrentPeriodEnd(Instant.now().plus(days, ChronoUnit.DAYS));

        userSubscriptionRepository.save(sub);

        int amount = "yearly".equals(req.billingCycle())
                ? plan.getYearlyPriceCents()
                : plan.getMonthlyPriceCents();
        SubscriptionPayment payment = new SubscriptionPayment();
        payment.setUser(user);
        payment.setSubscriptionId(sub.getId());
        payment.setTier(req.tier());
        payment.setBillingCycle(req.billingCycle());
        payment.setAmountCents(amount);
        payment.setCurrency("CNY");
        payment.setPaymentChannel(sub.getPaymentChannel());
        payment.setStatus("succeeded");
        payment.setPaidAt(Instant.now());
        payment.setExternalTransactionId("manual-" + UUID.randomUUID());
        paymentRepository.save(payment);

        return toUserSubscription(sub, plan);
    }

    @Transactional
    public UserSubscriptionResponse startTrial(UUID userId) {
        Profile user = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));

        SubscriptionPlanEntity plan = planRepository.findById("pro")
                .orElseThrow(() -> new ApiException("not_found", "Pro 套餐不存在", HttpStatus.NOT_FOUND));

        if (!plan.isSupportsTrial()) {
            throw new ApiException("validation_error", "该套餐不支持试用", HttpStatus.BAD_REQUEST);
        }

        UserSubscriptionEntity sub = userSubscriptionRepository.findByUser_Id(userId)
                .orElseGet(() -> {
                    UserSubscriptionEntity created = new UserSubscriptionEntity();
                    created.setUser(user);
                    return created;
                });

        sub.setTier("pro");
        sub.setBillingCycle("yearly");
        sub.setStatus("trialing");
        sub.setTrialing(true);
        sub.setTrialEndsAt(Instant.now().plus(plan.getTrialDays(), ChronoUnit.DAYS));
        sub.setCurrentPeriodStart(Instant.now());
        sub.setCurrentPeriodEnd(sub.getTrialEndsAt().plus(365, ChronoUnit.DAYS));

        userSubscriptionRepository.save(sub);
        return toUserSubscription(sub, plan);
    }

    @Transactional(readOnly = true)
    public UserSubscriptionResponse restorePurchases(UUID userId) {
        return getMySubscription(userId);
    }

    private UserSubscriptionResponse cancelToFree(UUID userId) {
        Profile user = profileRepository.findById(userId)
                .orElseThrow(() -> new ApiException("not_found", "用户不存在", HttpStatus.NOT_FOUND));

        UserSubscriptionEntity sub = userSubscriptionRepository.findByUser_Id(userId)
                .orElseGet(() -> {
                    UserSubscriptionEntity created = new UserSubscriptionEntity();
                    created.setUser(user);
                    created.setTier("free");
                    created.setBillingCycle("yearly");
                    created.setStatus("active");
                    return created;
                });

        sub.setTier("free");
        sub.setStatus("active");
        sub.setTrialing(false);
        sub.setTrialEndsAt(null);
        sub.setCurrentPeriodEnd(null);
        userSubscriptionRepository.save(sub);

        SubscriptionPlanEntity plan = planRepository.findById("free").orElseThrow();
        return toUserSubscription(sub, plan);
    }

    private SubscriptionPlanResponse toPlanResponse(SubscriptionPlanEntity p) {
        return new SubscriptionPlanResponse(
                p.getTier(),
                p.getName(),
                p.getTagline(),
                p.getYearlyPriceCents() / 100,
                p.getMonthlyPriceCents() / 100,
                p.getOriginalYearlyPriceCents() != null ? p.getOriginalYearlyPriceCents() / 100 : null,
                p.isSupportsTrial(),
                p.getTrialDays(),
                toEntitlements(p)
        );
    }

    private UserSubscriptionResponse toUserSubscription(
            UserSubscriptionEntity sub,
            SubscriptionPlanEntity plan) {
        return new UserSubscriptionResponse(
                sub.getTier(),
                sub.getBillingCycle() != null ? sub.getBillingCycle() : "yearly",
                sub.isTrialing(),
                sub.getTrialEndsAt(),
                sub.getCurrentPeriodEnd(),
                toEntitlements(plan)
        );
    }

    private PlanEntitlementsResponse toEntitlements(SubscriptionPlanEntity p) {
        return new PlanEntitlementsResponse(
                p.getMaxAlbums(),
                p.getMaxPhotosPerLocation(),
                p.isCloudBackup(),
                p.getPosterTemplates(),
                p.isAiTravelSummary(),
                p.getCollaborationMapMembers(),
                p.getAiPostcardMonthlyLimit()
        );
    }
}
