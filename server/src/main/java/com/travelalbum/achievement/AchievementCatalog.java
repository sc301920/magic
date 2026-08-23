package com.travelalbum.achievement;

import java.util.List;

/**
 * 与 App {@code lib/models/city_achievement.dart} 中 kCityAchievements 保持一致。
 */
public final class AchievementCatalog {

    private AchievementCatalog() {}

    public record Entry(
            int level,
            int minCities,
            String title,
            String description,
            String iconKey,
            boolean milestone
    ) {}

    public static final List<Entry> APP = List.of(
            new Entry(0, 0, "还在家里", "沙发才是终点站", "luggage", false),
            new Entry(1, 1, "成功出门", "跨出家门，算正式启程", "flag", true),
            new Entry(2, 3, "开始乱逛", "路线不重要，逛到哪算哪", "footprint", false),
            new Entry(3, 5, "地图有点脏了", "点亮的城市，开始连成片", "camera", false),
            new Entry(4, 10, "相册塞不下了", "十座城市，照片先爆仓", "collection", true),
            new Entry(5, 20, "导航不太可信", "跟着感觉走，偶尔也会对", "route", false),
            new Entry(6, 30, "山海都是邻居", "远一点的风景，也像隔壁", "mountain", true),
            new Entry(7, 50, "地图开始认识你", "打开地图，先看到自己的足迹", "globe", true),
            new Entry(8, 75, "远方已读不回", "远方见过你，却不一定记得回", "star", false),
            new Entry(9, 100, "地球熟客", "一百座城，算半个老熟人", "city_map", true),
            new Entry(10, 200, "建议办张星球年卡", "走得够远，该办个长期通行证了", "planet", true)
    );

    /** 旧版后台种子称号，用于一次性迁移到 App 成就体系 */
    public static final String LEGACY_LEVEL0_TITLE = "准备出发";
}
