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
            String subscriptionTier,
            String clientPlatform,
            boolean hasPassword,
            Instant passwordSetAt
    ) {}

    public record UpdateUserRequest(
            String displayName,
            String role,
            Boolean disabled
    ) {}

    public record ResetUserPasswordRequest(
            @NotBlank @Size(min = 8, max = 72) String newPassword
    ) {}

    public record AdminSmsOtpItem(
            String id,
            String phone,
            String purpose,
            String status,
            String code,
            int attempts,
            int maxAttempts,
            Instant expiresAt,
            Instant consumedAt,
            Instant createdAt,
            String deviceId
    ) {}

    public record AdminSmsSendLogItem(
            String id,
            String phone,
            String purpose,
            boolean success,
            String failureReason,
            boolean captchaPassed,
            String otpRequestId,
            String deviceId,
            Instant createdAt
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
            Instant createdAt,
            Instant subscriptionPeriodStart,
            Instant subscriptionPeriodEnd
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

    public record AdminFeedbackMessage(
            String id,
            String sender,
            String content,
            Instant createdAt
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
            Instant createdAt,
            List<AdminFeedbackMessage> messages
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

    public record AdminWishlistItem(
            String id,
            String userId,
            String userName,
            String userPhone,
            String name,
            String thought,
            String notes,
            Instant createdAt
    ) {}

    public record AdminRequestLogItem(
            String id,
            String method,
            String path,
            String queryString,
            int statusCode,
            long durationMs,
            String userId,
            String clientIp,
            String userAgent,
            Instant createdAt
    ) {}

    public record RoutePermissionItem(
            String key,
            String label
    ) {}

    public record AdminRoleItem(
            String id,
            String code,
            String name,
            String description,
            List<String> permissions,
            boolean systemRole,
            Instant createdAt,
            Instant updatedAt
    ) {}

    public record UpsertAdminRoleRequest(
            @NotBlank @Size(max = 40) String code,
            @NotBlank @Size(max = 80) String name,
            @Size(max = 255) String description,
            List<String> permissions
    ) {}

    public record RefundOrderRequest(
            String reason
    ) {}

    public record ExtendSubscriptionRequest(
            int days
    ) {}

    public record ExtendSubscriptionResponse(
            String userId,
            String tier,
            Instant currentPeriodStart,
            Instant previousPeriodEnd,
            Instant currentPeriodEnd
    ) {}

    public record ClientVersionItem(
            String id,
            String platform,
            String versionName,
            int versionCode,
            Integer minSupportedCode,
            boolean forceUpdate,
            String releaseNotes,
            String downloadUrl,
            Instant publishedAt,
            boolean active,
            Instant createdAt,
            Instant updatedAt
    ) {}

    public record UpsertClientVersionRequest(
            @NotBlank String platform,
            @NotBlank String versionName,
            int versionCode,
            Integer minSupportedCode,
            Boolean forceUpdate,
            String releaseNotes,
            String downloadUrl,
            Instant publishedAt,
            Boolean active
    ) {}

    public record AchievementItem(
            int level,
            int minCities,
            String title,
            String description,
            String iconKey,
            boolean milestone,
            Instant updatedAt
    ) {}

    public record UpsertAchievementRequest(
            int level,
            int minCities,
            @NotBlank @Size(max = 50) String title,
            String description,
            @Size(max = 40) String iconKey,
            Boolean milestone
    ) {}

    public record AdminPostcardQuotaItem(
            String userId,
            String userName,
            String userPhone,
            String tier,
            String periodKey,
            int limit,
            int used,
            int remaining,
            int creditBalance,
            int totalRemaining
    ) {}

    public record UpdatePostcardQuotaRequest(
            int usedCount
    ) {}

    public record RevenuePeriodItem(
            String period,
            long revenueCents,
            int orderCount,
            int refundCount,
            long refundCents
    ) {}

    public record RevenueCompareItem(
            String period,
            long revenueCents,
            int orderCount,
            Double momPct,
            Double yoyPct
    ) {}

    public record UserCompareItem(
            String period,
            int newUserCount,
            Double momPct,
            Double yoyPct
    ) {}

    public record UserPeriodItem(
            String period,
            int newUserCount,
            int appCount,
            int miniprogramCount,
            int webCount,
            int unknownCount
    ) {}

    public record PlatformCountItem(
            String platform,
            String label,
            int count
    ) {}

    public record AdminBadgesResponse(
            long feedbacksOpen,
            long photosPending
    ) {}

    public record RevenueStatsResponse(
            RevenueCompareItem revenueSummary,
            UserCompareItem userSummary,
            List<RevenueCompareItem> revenuePeriods,
            List<RevenuePeriodItem> revenueDetails,
            List<UserCompareItem> userPeriods,
            List<UserPeriodItem> userDetails,
            List<PlatformCountItem> platformBreakdown
    ) {}
}
