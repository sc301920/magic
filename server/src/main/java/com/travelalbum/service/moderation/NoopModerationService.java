package com.travelalbum.service.moderation;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

@Service
@ConditionalOnProperty(name = "app.moderation.provider", havingValue = "noop", matchIfMissing = true)
public class NoopModerationService implements ContentModerationService {

    private final SensitiveWordFilter sensitiveWordFilter;

    public NoopModerationService(SensitiveWordFilter sensitiveWordFilter) {
        this.sensitiveWordFilter = sensitiveWordFilter;
    }

    @Override
    public ModerationResult moderateImage(byte[] bytes) {
        // 本地/未接阿里云时默认通过，便于开发联调
        return ModerationResult.pass("none");
    }

    @Override
    public ModerationResult moderateImageOss(String bucket, String objectKey, String regionId) {
        return ModerationResult.pass("none");
    }

    @Override
    public ModerationResult moderateText(String text) {
        if (text == null || text.isBlank()) {
            return ModerationResult.pass();
        }
        SensitiveWordFilter.FilterOutcome outcome = sensitiveWordFilter.filter(text);
        if (outcome.changed()) {
            return ModerationResult.passFiltered(
                    outcome.text(),
                    "已过滤敏感词：" + String.join("、", outcome.hits()));
        }
        return ModerationResult.pass();
    }
}
