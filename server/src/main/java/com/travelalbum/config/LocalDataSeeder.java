package com.travelalbum.config;

import com.travelalbum.achievement.AchievementCatalog;
import com.travelalbum.domain.entity.AchievementDefinition;
import com.travelalbum.domain.entity.AdminRoleEntity;
import com.travelalbum.domain.entity.ClientVersion;
import com.travelalbum.domain.entity.HelpArticle;
import com.travelalbum.domain.entity.Profile;
import com.travelalbum.domain.entity.SubscriptionPlanEntity;
import com.travelalbum.domain.entity.UserFeedback;
import com.travelalbum.domain.repository.AchievementDefinitionRepository;
import com.travelalbum.domain.repository.AdminRoleRepository;
import com.travelalbum.domain.repository.ClientVersionRepository;
import com.travelalbum.domain.repository.HelpArticleRepository;
import com.travelalbum.domain.repository.ProfileRepository;
import com.travelalbum.domain.repository.SubscriptionPlanRepository;
import com.travelalbum.domain.repository.UserFeedbackRepository;
import com.travelalbum.service.AchievementService;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.Order;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.time.Instant;

/**
 * 本地套餐 / 管理员 / FAQ 种子数据。
 */
@Configuration
@org.springframework.context.annotation.Profile("local")
public class LocalDataSeeder {

    @Bean
    @Order(2)
    CommandLineRunner seedPlans(SubscriptionPlanRepository plans) {
        return args -> {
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

    @Bean
    @Order(3)
    CommandLineRunner seedAdminRoles(AdminRoleRepository adminRoles) {
        return args -> {
            upsertRole(adminRoles, "SUPER_ADMIN", "超级管理员", "拥有全部后台权限", "*", true);
            upsertRole(adminRoles, "OPERATOR", "运营人员", "日常运营权限", "users,orders,wishlist,help,feedbacks,photos,travels", true);
        };
    }

    @Bean
    @Order(4)
    CommandLineRunner seedAdmin(ProfileRepository profiles, PasswordEncoder passwordEncoder) {
        return args -> {
            String phone = "+8610000000000";
            Profile admin = profiles.findByPhoneE164(phone).orElseGet(Profile::new);
            admin.setPhoneE164(phone);
            admin.setPhoneCountryCode("CN");
            admin.setPhoneVerifiedAt(Instant.now());
            admin.setDisplayName("系统管理员");
            admin.setRole("ADMIN");
            admin.setAdminRoleCode("SUPER_ADMIN");
            admin.setDisabled(false);
            admin.setGuest(false);
            admin.setRegistrationCompleted(true);
            admin.setPasswordHash(passwordEncoder.encode("Admin@123456"));
            admin.setPasswordSetAt(Instant.now());
            profiles.save(admin);
        };
    }

    @Bean
    @Order(5)
    CommandLineRunner seedHelp(HelpArticleRepository helpArticles) {
        return args -> {
            if (helpArticles.count() > 0) {
                return;
            }
            saveFaq(helpArticles, "常见问题", "如何点亮城市？",
                    "在首页地图点击城市区域，或使用搜索/语音添加。确认城市与出行信息后即可点亮，点亮后会在地图上显示足迹。", 10);
            saveFaq(helpArticles, "常见问题", "照片上传失败怎么办？",
                    "请检查网络连接，并确认照片格式为 JPEG/PNG/WebP。若仍失败，可稍后重试；会员套餐对照片数量有上限，达上限需升级或删除部分照片。", 20);
            saveFaq(helpArticles, "常见问题", "如何编辑已发布的游记？",
                    "在地图上点击已点亮城市进入详情页，可直接修改旅行随感、日期、同行人与精彩瞬间照片，修改后会自动保存。", 30);
            saveFaq(helpArticles, "足迹与点亮", "定位不准确如何修正？",
                    "点亮时请选择正确的城市名称。若城市选错，可在详情中核对后重新添加正确城市；地图缩放后点击更精确的行政区更不易误选。", 40);
            saveFaq(helpArticles, "足迹与点亮", "如何导入历史轨迹？",
                    "目前支持通过「AI 语音 / 文字整理」批量描述行程，或手动逐个点亮城市。完整轨迹文件导入功能后续版本会开放。", 50);
            saveFaq(helpArticles, "账号与数据", "如何导出我的旅行数据？",
                    "数据导出功能即将上线。当前可在各城市详情页查看与备份你的文字与照片；云端同步需登录账号。", 60);
            saveFaq(helpArticles, "账号与数据", "账号注销流程说明",
                    "进入「我的 → 注销账号」，提交后进入冷静期，期间可撤销。冷静期结束后账号与关联数据将按规则清除，请谨慎操作。", 70);
            saveFaq(helpArticles, "会员特权", "会员有哪些专属权益？",
                    "Pro / Max 可提升每城照片上限、解锁更多海报模板与协作能力等。具体权益请在「开通会员」页查看对比。", 80);
            saveFaq(helpArticles, "会员特权", "如何管理自动续费？",
                    "iOS 请在系统「设置 → Apple ID → 订阅」中管理；Android 请在对应应用商店订阅页取消或更换方案。试用期内取消不会扣费。", 90);
        };
    }

    @Bean
    @Order(6)
    CommandLineRunner seedAchievements(
            AchievementDefinitionRepository achievements,
            AchievementService achievementService) {
        return args -> {
            boolean empty = achievements.count() == 0;
            boolean legacy = achievements.findById(0)
                    .map(d -> AchievementCatalog.LEGACY_LEVEL0_TITLE.equals(d.getTitle()))
                    .orElse(false);
            if (empty || legacy) {
                achievementService.syncAppCatalog();
            } else {
                achievementService.refreshCache();
            }
        };
    }

    @Bean
    @Order(7)
    CommandLineRunner seedClientVersions(ClientVersionRepository versions) {
        return args -> {
            if (versions.count() > 0) {
                return;
            }
            ClientVersion app = new ClientVersion();
            app.setPlatform("APP");
            app.setVersionName("1.0.0");
            app.setVersionCode(100);
            app.setMinSupportedCode(100);
            app.setForceUpdate(false);
            app.setReleaseNotes("首个正式版本");
            app.setPublishedAt(Instant.now());
            app.setActive(true);
            versions.save(app);

            ClientVersion mp = new ClientVersion();
            mp.setPlatform("MINIPROGRAM");
            mp.setVersionName("1.0.0");
            mp.setVersionCode(100);
            mp.setMinSupportedCode(100);
            mp.setForceUpdate(false);
            mp.setReleaseNotes("小程序首个版本");
            mp.setPublishedAt(Instant.now());
            mp.setActive(true);
            versions.save(mp);
        };
    }

    /** 本地自动确认曾误标为 REPLIED，启动时恢复为 OPEN 以便管理端待办可见。 */
    @Bean
    @Order(8)
    CommandLineRunner reopenAutoAckedFeedbacks(
            UserFeedbackRepository feedbacks,
            @Value("${app.feedback.auto-reply-enabled:false}") boolean autoReplyEnabled,
            @Value("${app.feedback.auto-reply-text:}") String autoReplyText) {
        return args -> {
            if (!autoReplyEnabled || autoReplyText == null || autoReplyText.isBlank()) {
                return;
            }
            String ack = autoReplyText.trim();
            java.util.List<UserFeedback> mistagged =
                    feedbacks.findByStatusIgnoreCaseAndReply("REPLIED", ack);
            if (mistagged.isEmpty()) {
                return;
            }
            for (UserFeedback f : mistagged) {
                f.setStatus("OPEN");
            }
            feedbacks.saveAll(mistagged);
        };
    }

    private static void saveFaq(
            HelpArticleRepository repo,
            String section,
            String question,
            String answer,
            int sortOrder) {
        HelpArticle article = new HelpArticle();
        article.setSection(section);
        article.setQuestion(question);
        article.setAnswer(answer);
        article.setSortOrder(sortOrder);
        article.setPublished(true);
        repo.save(article);
    }

    private static void upsertRole(
            AdminRoleRepository repo,
            String code,
            String name,
            String description,
            String permissions,
            boolean systemRole) {
        AdminRoleEntity role = repo.findByCode(code).orElseGet(AdminRoleEntity::new);
        role.setCode(code);
        role.setName(name);
        role.setDescription(description);
        role.setPermissions(permissions);
        role.setSystemRole(systemRole);
        repo.save(role);
    }
}
