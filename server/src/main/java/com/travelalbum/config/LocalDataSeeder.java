package com.travelalbum.config;

import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;

/**
 * 本地套餐种子数据（对齐《自游记 VIP 套餐与会员权益方案》v1.0）。
 * 库内第三档主键仍为 {@code explorer}（兼容旧 CHECK），展示名为 Max。
 */
@Configuration
@Profile("local")
public class LocalDataSeeder {

    @Bean
    CommandLineRunner seedPlans(SubscriptionPlanRepository plans) {
        return args -> {
            // 每次启动覆盖写入，保证本地权益与方案文档一致
            plans.save(SubscriptionPlanEntity.create(
                    "free", "免费版", "免费记录你的每一次出发",
                    0, 0, null,
                    null, 3, true, 1, false, false, 0, null));
            plans.save(SubscriptionPlanEntity.create(
                    "pro", "Pro", "完整记录旅程，让 AI 为你的城市回忆配上声音",
                    16800, 1800, 21600,
                    null, 50, true, 6, true, false, 0, null));
            plans.save(SubscriptionPlanEntity.create(
                    "explorer", "Max", "把旅程变成值得长期收藏和分享的作品",
                    36800, 3800, 45600,
                    null, 100, true, -1, true, false, 0, null));
        };
    }
}
