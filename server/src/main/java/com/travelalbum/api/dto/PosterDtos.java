package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotBlank;

import java.time.Instant;
import java.util.UUID;

public final class PosterDtos {

    private PosterDtos() {}

    public record UploadCredentialResponse(
            String mode,
            String uploadUrl,
            String objectKey,
            String bucket,
            Instant expiresAt
    ) {}

    public record UploadSourceResponse(
            String objectKey,
            String bucket,
            String mimeType,
            int fileSizeBytes
    ) {}

    public record CreatePosterJobRequest(
            @NotBlank String sourceObjectKey,
            UUID locationId,
            UUID albumId,
            UUID sourcePhotoId,
            String cityName
    ) {}

    public record PosterJobResponse(
            UUID id,
            String status,
            int progress,
            String templateKey,
            String resultUrl,
            String titleEn,
            String subtitleEn,
            UUID sourcePhotoId,
            String errorCode,
            String errorMessage,
            Instant createdAt,
            Instant completedAt
    ) {}

    public record PosterQuotaResponse(
            String tier,
            String periodKey,
            int planLimit,
            int planUsed,
            int planRemaining,
            int creditBalance,
            int totalRemaining,
            boolean canGenerate
    ) {}

    public record PurchaseCreditsRequest(
            Integer packCount
    ) {}

    public record PurchaseCreditsResponse(
            int added,
            int balance
    ) {}

    public record WorkerClaimResponse(
            UUID id,
            UUID userId,
            String sourceObjectKey,
            String sourceBucket,
            String templateKey
    ) {}

    public record WorkerProgressRequest(
            String status,
            Integer progress,
            String titleEn,
            String subtitleEn,
            String abstractPrompt,
            String resultObjectKey,
            String resultBucket,
            String resultUrl,
            String errorCode,
            String errorMessage
    ) {}
}
