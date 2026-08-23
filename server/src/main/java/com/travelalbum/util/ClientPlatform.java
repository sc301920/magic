package com.travelalbum.util;

public final class ClientPlatform {

    private ClientPlatform() {}

    /** 管理后台展示用：APP | MINIPROGRAM | WEB | UNKNOWN */
    public static String normalize(String raw) {
        if (raw == null || raw.isBlank()) {
            return "UNKNOWN";
        }
        String p = raw.trim().toLowerCase();
        if (p.contains("mini") || p.contains("wechat") || p.contains("wx")) {
            return "MINIPROGRAM";
        }
        if ("web".equals(p)) {
            return "WEB";
        }
        return "APP";
    }

    public static String label(String platform) {
        if (platform == null) {
            return "未知";
        }
        return switch (platform.toUpperCase()) {
            case "APP" -> "App";
            case "MINIPROGRAM" -> "小程序";
            case "WEB" -> "Web";
            default -> "未知";
        };
    }
}
