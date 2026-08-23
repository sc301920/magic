package com.travelalbum.api.dto;

import java.util.List;

public final class AchievementDtos {

    private AchievementDtos() {}

    public record PublicAchievementItem(
            int level,
            int minCities,
            String title,
            String description,
            String iconKey,
            boolean milestone
    ) {}

    public record PublicAchievementsResponse(
            List<PublicAchievementItem> items
    ) {}
}
