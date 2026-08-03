package com.travelalbum.service.moderation;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

/**
 * 生产环境内容安全接入位（阿里云 Green / 腾讯云天御）。
 * 配置 {@code app.moderation.provider=aliyun} 并设置环境变量后启用。
 */
@Service
@ConditionalOnProperty(name = "app.moderation.provider", havingValue = "aliyun")
public class AliyunGreenModerationService implements ContentModerationService {

    private static final Logger log = LoggerFactory.getLogger(AliyunGreenModerationService.class);

    private final String accessKeyId;
    private final String accessKeySecret;
    private final String region;

    public AliyunGreenModerationService(
            @Value("${app.moderation.aliyun.access-key-id:}") String accessKeyId,
            @Value("${app.moderation.aliyun.access-key-secret:}") String accessKeySecret,
            @Value("${app.moderation.aliyun.region:cn-shanghai}") String region) {
        this.accessKeyId = accessKeyId;
        this.accessKeySecret = accessKeySecret;
        this.region = region;
    }

    @Override
    public ModerationResult moderateImage(byte[] bytes) {
        if (!isConfigured()) {
            log.warn("Aliyun moderation not configured, image marked PENDING");
            return ModerationResult.pending("审核服务未配置");
        }
        // TODO: 调用阿里云 ImageModeration API
        return ModerationResult.pass();
    }

    @Override
    public ModerationResult moderateText(String text) {
        if (text == null || text.isBlank()) {
            return ModerationResult.pass();
        }
        if (!isConfigured()) {
            log.warn("Aliyun moderation not configured, text marked PENDING");
            return ModerationResult.pending("审核服务未配置");
        }
        // TODO: 调用阿里云 TextModeration API
        return ModerationResult.pass();
    }

    private boolean isConfigured() {
        return accessKeyId != null && !accessKeyId.isBlank()
                && accessKeySecret != null && !accessKeySecret.isBlank();
    }
}
