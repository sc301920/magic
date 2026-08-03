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
    public record Sms(int otpTtlSeconds, int cooldownSeconds, int dailyLimit, boolean devLogPlaintext) {}
    public record Captcha(String devBypassPrefix) {}
    public record Google(String clientId) {}
}
