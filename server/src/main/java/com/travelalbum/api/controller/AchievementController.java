package com.travelalbum.api.controller;

import com.travelalbum.api.dto.AchievementDtos.PublicAchievementItem;
import com.travelalbum.api.dto.AchievementDtos.PublicAchievementsResponse;
import com.travelalbum.domain.entity.AchievementDefinition;
import com.travelalbum.service.AchievementService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/v1/achievements")
public class AchievementController {

    private final AchievementService achievementService;

    public AchievementController(AchievementService achievementService) {
        this.achievementService = achievementService;
    }

    @GetMapping
    public PublicAchievementsResponse list() {
        List<PublicAchievementItem> items = achievementService.listAll().stream()
                .map(this::toPublicItem)
                .toList();
        return new PublicAchievementsResponse(items);
    }

    private PublicAchievementItem toPublicItem(AchievementDefinition def) {
        return new PublicAchievementItem(
                def.getLevel(),
                def.getMinCities(),
                def.getTitle(),
                def.getDescription() == null ? "" : def.getDescription(),
                def.getIconKey() == null ? "luggage" : def.getIconKey(),
                def.isMilestone());
    }
}
