package com.travelalbum.service;

/**
 * @deprecated 使用 {@link AchievementService}，定义见 {@link com.travelalbum.achievement.AchievementCatalog}
 */
public final class CityAchievementLevels {

    private CityAchievementLevels() {}

    private static final int[] MIN_CITIES = {0, 1, 3, 5, 10, 20, 30, 50, 75, 100, 200};
    private static final String[] TITLES = {
            "准备出发",
            "旅途初见",
            "城市漫步者",
            "街巷拾光者",
            "足迹收藏家",
            "路线探索者",
            "山海行者",
            "经纬旅人",
            "远方追光者",
            "百城旅行家",
            "星球旅人"
    };

    public static int levelOf(int cityCount) {
        int safe = Math.max(0, cityCount);
        int level = 0;
        for (int i = 0; i < MIN_CITIES.length; i++) {
            if (safe >= MIN_CITIES[i]) {
                level = i;
            }
        }
        return level;
    }

    public static String titleOf(int cityCount) {
        return TITLES[levelOf(cityCount)];
    }
}
