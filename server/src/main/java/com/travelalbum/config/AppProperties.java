package com.travelalbum.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "app")
public record AppProperties(
        Jwt jwt,
        Sms sms,
        Captcha captcha,
        Google google
) {
    public record Jwt(String secret, int accessTtlSeconds, int refreshTtlDays) {}

    public record Sms(
            int otpTtlSeconds,
            int cooldownSeconds,
            int dailyLimit,
            boolean devLogPlaintext,
            /** noop = 本地生成码；pnvs = 号码认证「短信认证」（个人可用） */
            String provider,
            String signName,
            /** 默认模板（登录/注册）；赠送一般为 100001 */
            String templateCode,
            String templateCodeReset,
            String templateCodeBind,
            /** 号码认证方案名，可空（默认方案） */
            String schemeName,
            String accessKeyId,
            String accessKeySecret,
            String endpoint
    ) {
        public boolean pnvsEnabled() {
            return "pnvs".equalsIgnoreCase(provider)
                    && notBlank(signName)
                    && notBlank(resolvedTemplateCode("login"))
                    && notBlank(resolvedAccessKeyId())
                    && notBlank(resolvedAccessKeySecret());
        }

        public String resolvedTemplateCode(String purpose) {
            String p = purpose == null ? "login" : purpose.trim().toLowerCase();
            return switch (p) {
                case "reset_password", "reset" -> firstNonBlank(templateCodeReset, "100003");
                case "bind" -> firstNonBlank(templateCodeBind, "100004");
                default -> firstNonBlank(templateCode, "100001");
            };
        }

        public String resolvedAccessKeyId() {
            return firstNonBlank(accessKeyId, System.getenv("ALIYUN_ACCESS_KEY_ID"));
        }

        public String resolvedAccessKeySecret() {
            return firstNonBlank(accessKeySecret, System.getenv("ALIYUN_ACCESS_KEY_SECRET"));
        }
    }

    public record Captcha(
            /** demo = 仅开发旁路；aliyun = 阿里云验证码 2.0 */
            String provider,
            String devBypassPrefix,
            /** 控制台「身份标」prefix */
            String prefix,
            String sceneId,
            /** 客户端 region：cn / sgp */
            String region,
            String endpoint,
            String accessKeyId,
            String accessKeySecret
    ) {
        public boolean aliyunEnabled() {
            return "aliyun".equalsIgnoreCase(provider)
                    && notBlank(sceneId)
                    && notBlank(resolvedAccessKeyId())
                    && notBlank(resolvedAccessKeySecret());
        }

        public String resolvedAccessKeyId() {
            return firstNonBlank(accessKeyId, System.getenv("ALIYUN_ACCESS_KEY_ID"));
        }

        public String resolvedAccessKeySecret() {
            return firstNonBlank(accessKeySecret, System.getenv("ALIYUN_ACCESS_KEY_SECRET"));
        }

        public String resolvedEndpoint() {
            if (notBlank(endpoint)) {
                return endpoint;
            }
            return "sgp".equalsIgnoreCase(region)
                    ? "captcha.ap-southeast-1.aliyuncs.com"
                    : "captcha.cn-shanghai.aliyuncs.com";
        }
    }

    public record Google(String clientId) {}

    private static boolean notBlank(String s) {
        return s != null && !s.isBlank();
    }

    private static String firstNonBlank(String a, String b) {
        if (notBlank(a)) {
            return a;
        }
        return notBlank(b) ? b : "";
    }
}
