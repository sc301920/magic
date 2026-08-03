package com.travelalbum.service.moderation;

public interface ContentModerationService {

    ModerationResult moderateImage(byte[] bytes);

    ModerationResult moderateText(String text);
}
