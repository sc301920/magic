package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

public final class AdminDtos {

    private AdminDtos() {}

    public record AdminLoginRequest(
            @NotBlank String phone,
            String countryCode,
            @NotBlank String password
    ) {}

    public record AdminLoginResponse(
            String accessToken,
            int expiresIn,
            AdminUserBrief admin
    ) {}

    public record AdminUserBrief(
            String id,
            String phone,
            String displayName,
            String role
    ) {}

    public record PageResponse<T>(
            List<T> items,
            int page,
            int size,
            long total,
            int totalPages
    ) {}

    public record AdminUserItem(
            String id,
            String phone,
            String displayName,
            String avatarUrl,
            String email,
            String role,
            boolean disabled,
            boolean registrationCompleted,
            boolean guest,
            Instant createdAt,
            Instant pendingDeletionAt,
            int cityCount,
            int level,
            String levelTitle,
            String subscriptionTier
    ) {}

    public record UpdateUserRequest(
            String displayName,
            String role,
            Boolean disabled
    ) {}

    public record AdminOrderItem(
            String id,
            String userId,
            String userName,
            String userPhone,
            String tier,
            String billingCycle,
            int amountCents,
            String currency,
            String paymentChannel,
            String status,
            Instant paidAt,
            Instant createdAt
    ) {}

    public record HelpArticleItem(
            String id,
            String section,
            String question,
            String answer,
            int sortOrder,
            boolean published,
            Instant createdAt,
            Instant updatedAt
    ) {}

    public record UpsertHelpArticleRequest(
            @NotBlank @Size(max = 80) String section,
            @NotBlank @Size(max = 200) String question,
            @NotBlank String answer,
            Integer sortOrder,
            Boolean published
    ) {}

    public record AdminFeedbackItem(
            String id,
            String userId,
            String userName,
            String userPhone,
            String content,
            String status,
            String reply,
            Instant repliedAt,
            Instant createdAt
    ) {}

    public record ReplyFeedbackRequest(
            @NotBlank @Size(max = 2000) String reply
    ) {}

    public record UpsertPlanRequest(
            @NotBlank String name,
            String tagline,
            Integer yearlyPriceCents,
            Integer monthlyPriceCents,
            Integer originalYearlyPriceCents,
            Integer maxAlbums,
            Integer maxPhotosPerLocation,
            Boolean cloudBackup,
            Integer posterTemplates,
            Boolean aiTravelSummary,
            Integer collaborationMapMembers,
            Boolean supportsTrial,
            Integer trialDays,
            Boolean active
    ) {}

    public record AdminPlanItem(
            String tier,
            String name,
            String tagline,
            int yearlyPriceCents,
            int monthlyPriceCents,
            Integer originalYearlyPriceCents,
            Integer maxAlbums,
            Integer maxPhotosPerLocation,
            boolean cloudBackup,
            int posterTemplates,
            boolean aiTravelSummary,
            Integer collaborationMapMembers,
            boolean supportsTrial,
            int trialDays,
            boolean active
    ) {}

    public record AdminPhotoItem(
            String id,
            String userId,
            String userName,
            String locationId,
            String locationName,
            String moderationStatus,
            String moderationReason,
            String moderationRiskLevel,
            String mimeType,
            Integer width,
            Integer height,
            String previewUrl,
            Instant createdAt
    ) {}

    public record ModeratePhotoRequest(
            @NotBlank String status,
            String reason
    ) {}

    public record AdminTravelItem(
            String id,
            String userId,
            String userName,
            String userPhone,
            String name,
            String status,
            LocalDate visitStartDate,
            LocalDate visitEndDate,
            String thought,
            String moderationStatus,
            Instant createdAt
    ) {}
}
