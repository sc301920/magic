package com.travelalbum.service.moderation;

/**
 * 内容审核结果。
 *
 * @param status       PASS / PENDING / BLOCK
 * @param reason       可读说明
 * @param riskLevel    图片审核风险：none / low / medium / high；文本可为空
 * @param filteredText 文本过滤后的结果（敏感词替换）；图片审核为 null
 */
public record ModerationResult(
        ModerationStatus status,
        String reason,
        String riskLevel,
        String filteredText
) {

    public static ModerationResult pass() {
        return new ModerationResult(ModerationStatus.PASS, null, "none", null);
    }

    public static ModerationResult pass(String riskLevel) {
        return new ModerationResult(ModerationStatus.PASS, null, riskLevel, null);
    }

    public static ModerationResult passFiltered(String filteredText, String reason) {
        return new ModerationResult(ModerationStatus.PASS, reason, null, filteredText);
    }

    public static ModerationResult pending(String reason) {
        return new ModerationResult(ModerationStatus.PENDING, reason, null, null);
    }

    public static ModerationResult pending(String reason, String riskLevel) {
        return new ModerationResult(ModerationStatus.PENDING, reason, riskLevel, null);
    }

    public static ModerationResult block(String reason) {
        return new ModerationResult(ModerationStatus.BLOCK, reason, "high", null);
    }

    public static ModerationResult block(String reason, String riskLevel) {
        return new ModerationResult(ModerationStatus.BLOCK, reason, riskLevel, null);
    }

    /** 按阿里云图片审核增强版 riskLevel 映射业务状态。 */
    public static ModerationResult fromImageRiskLevel(String riskLevel, String detail) {
        String level = riskLevel == null ? "" : riskLevel.trim().toLowerCase();
        String reason = detail == null || detail.isBlank() ? null : detail.trim();
        return switch (level) {
            case "none", "low" -> pass(level);
            case "medium" -> pending(
                    reason != null ? reason : "图片需人工审核",
                    "medium");
            case "high" -> block(
                    reason != null ? reason : "图片未通过安全审核",
                    "high");
            default -> pending(
                    reason != null ? reason : "审核结果异常，保持审核中",
                    level.isEmpty() ? null : level);
        };
    }
}
