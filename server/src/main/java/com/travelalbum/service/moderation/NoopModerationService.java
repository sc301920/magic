package com.travelalbum.service.moderation;

import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Service;

@Service
@ConditionalOnProperty(name = "app.moderation.provider", havingValue = "noop", matchIfMissing = true)
public class NoopModerationService implements ContentModerationService {

    @Override
    public ModerationResult moderateImage(byte[] bytes) {
        return ModerationResult.pass();
    }

    @Override
    public ModerationResult moderateText(String text) {
        if (text == null || text.isBlank()) {
            return ModerationResult.pass();
        }
        return ModerationResult.pass();
    }
}
