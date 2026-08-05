package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotNull;

import java.util.List;

public final class AiRecommendDtos {

    private AiRecommendDtos() {}

    public record CityRecommendRequest(
            @NotNull List<String> visited,
            @NotNull List<String> wishlist,
            @NotNull List<String> candidateNames,
            List<String> excludeNames,
            Integer month,
            String slot
    ) {}

    public record CityRecommendItemResponse(
            String slot,
            String cityName,
            int matchPercent,
            String subtitle,
            String bottomTag,
            String reason,
            List<String> matchedThemes
    ) {}

    public record CityRecommendResponse(
            String model,
            boolean fromAi,
            List<CityRecommendItemResponse> items
    ) {}
}
