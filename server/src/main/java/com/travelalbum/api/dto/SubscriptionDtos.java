package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotBlank;

import java.time.Instant;

public final class SubscriptionDtos {

    private SubscriptionDtos() {}

    public record PlanEntitlementsResponse(
            Integer maxAlbums,
            Integer maxPhotosPerLocation,
            boolean cloudBackup,
            int posterTemplates,
            boolean aiTravelSummary,
            Integer collaborationMapMembers,
            int aiPostcardMonthlyLimit
    ) {}

    public record SubscriptionPlanResponse(
            String tier,
            String name,
            String tagline,
            int yearlyPriceYuan,
            int monthlyPriceYuan,
            Integer originalYearlyPriceYuan,
            boolean supportsTrial,
            int trialDays,
            PlanEntitlementsResponse entitlements
    ) {}

    public record SubscribeRequest(
            @NotBlank String tier,
            @NotBlank String billingCycle,
            String paymentChannel
    ) {}

    public record UserSubscriptionResponse(
            String tier,
            String billingCycle,
            boolean isTrialing,
            Instant trialEndsAt,
            Instant expiresAt,
            PlanEntitlementsResponse entitlements
    ) {}
}
