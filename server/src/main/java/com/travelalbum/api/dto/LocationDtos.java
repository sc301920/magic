package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

public final class LocationDtos {

    private LocationDtos() {}

    public record LocationSummaryResponse(
            String id,
            String name,
            double latitude,
            double longitude,
            String status,
            String adcodePrefix,
            Integer visitDays,
            int photoCount,
            int sortOrder,
            LocalDate visitStartDate,
            LocalDate visitEndDate,
            List<String> companions,
            String coverPhotoUrl
    ) {}

    public record LocationPageResponse(
            List<LocationSummaryResponse> items,
            int page,
            int size,
            long total,
            boolean hasMore
    ) {}

    public record VisitedYearBreakdown(
            int year,
            int cityCount,
            int photoCount
    ) {}

    public record VisitedOverviewResponse(
            int cityCount,
            int photoCount,
            int totalVisitDays,
            List<VisitedYearBreakdown> byYear
    ) {}

    public record LocationDetailResponse(
            String id,
            String name,
            double latitude,
            double longitude,
            String status,
            String adcodePrefix,
            String countryCode,
            LocalDate visitStartDate,
            LocalDate visitEndDate,
            String notes,
            String thought,
            Integer visitDays,
            int photoCount,
            int sortOrder,
            List<String> companions,
            List<LocationPhotoResponse> photos,
            Instant createdAt,
            Instant updatedAt
    ) {}

    public record CreateLocationRequest(
            @NotBlank @Size(max = 50) String name,
            @NotNull Double latitude,
            @NotNull Double longitude,
            @NotBlank String status,
            String adcodePrefix,
            LocalDate visitStartDate,
            LocalDate visitEndDate,
            String notes,
            String thought,
            List<String> companions,
            Integer sortOrder
    ) {}

    public record UpdateLocationRequest(
            String name,
            Double latitude,
            Double longitude,
            String status,
            String adcodePrefix,
            LocalDate visitStartDate,
            LocalDate visitEndDate,
            String notes,
            String thought,
            List<String> companions,
            Integer sortOrder
    ) {}

    public record LocationPhotoResponse(
            String id,
            String url,
            String mimeType,
            Integer fileSizeBytes,
            Integer width,
            Integer height,
            int sortOrder,
            boolean isCover,
            Instant createdAt,
            String moderationStatus,
            String moderationReason,
            String moderationRiskLevel
    ) {}

    public record TravelStatsResponse(
            int albumCount,
            int cityCount,
            int photoCount,
            int wishlistCount
    ) {}
}
