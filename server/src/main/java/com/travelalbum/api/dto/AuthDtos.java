package com.travelalbum.api.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

import java.time.Instant;

public final class AuthDtos {

    private AuthDtos() {}

    public record SendSmsOtpRequest(
            @NotBlank String phone,
            String countryCode,
            String purpose,
            @NotBlank String captchaToken,
            String deviceId
    ) {}

    public record SendSmsOtpResponse(
            int expiresIn,
            int retryAfter,
            int dailyRemaining
    ) {}

    /** 客户端初始化阿里云验证码用（无密钥）。provider=demo|aliyun */
    public record CaptchaClientConfigResponse(
            String provider,
            String prefix,
            String sceneId,
            String region
    ) {}

    public record VerifySmsOtpRequest(
            @NotBlank String phone,
            String countryCode,
            @NotBlank @Pattern(regexp = "^\\d{6}$") String code,
            String deviceId,
            String platform
    ) {}

    public record PasswordLoginRequest(
            @NotBlank String phone,
            String countryCode,
            @NotBlank String password,
            String deviceId,
            String platform
    ) {}

    public record CompleteRegistrationRequest(
            @NotBlank @Size(max = 100) String displayName,
            String password
    ) {}

    public record ConfirmPasswordResetRequest(
            @NotBlank String resetToken,
            @NotBlank String newPassword,
            String deviceId,
            Boolean keepCurrentSession
    ) {}

    public record ChangePasswordRequest(
            @NotBlank String oldPassword,
            @NotBlank String newPassword,
            String refreshToken,
            String deviceId,
            String platform
    ) {}

    public record SetPasswordRequest(
            @NotBlank String newPassword
    ) {}

    public record GoogleLoginRequest(
            @NotBlank String idToken,
            String deviceId,
            String platform
    ) {}

    public record RefreshTokenRequest(@NotBlank String refreshToken) {}

    public record LogoutRequest(String refreshToken) {}

    public record AuthTokenResponse(
            String accessToken,
            String refreshToken,
            int expiresIn,
            boolean isNewUser,
            boolean accountDeletionCancelled,
            UserProfileResponse user
    ) {}

    public record PasswordResetTokenResponse(String resetToken, int expiresIn) {}

    public record UserProfileResponse(
            String id,
            String phone,
            String displayName,
            String avatarUrl,
            boolean phoneVerified,
            boolean hasPassword,
            boolean registrationCompleted,
            Instant createdAt
    ) {}

    public record UpdateProfileRequest(
            @Size(max = 100) String displayName
    ) {}
}
