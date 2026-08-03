package com.travelalbum.service.moderation;

public record ModerationResult(ModerationStatus status, String reason) {

    public static ModerationResult pass() {
        return new ModerationResult(ModerationStatus.PASS, null);
    }

    public static ModerationResult pending(String reason) {
        return new ModerationResult(ModerationStatus.PENDING, reason);
    }

    public static ModerationResult block(String reason) {
        return new ModerationResult(ModerationStatus.BLOCK, reason);
    }
}
