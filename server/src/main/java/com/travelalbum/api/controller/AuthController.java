package com.travelalbum.api.controller;

import com.travelalbum.api.dto.AuthDtos;
import com.travelalbum.api.dto.AuthDtos.*;
import com.travelalbum.security.CurrentUser;
import com.travelalbum.service.AuthService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/v1/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/sms/send")
    public SendSmsOtpResponse sendSms(@Valid @RequestBody SendSmsOtpRequest body) {
        return authService.sendOtp(body);
    }

    @GetMapping("/captcha/config")
    public CaptchaClientConfigResponse captchaConfig() {
        var cfg = authService.captchaClientConfig();
        return new CaptchaClientConfigResponse(
                cfg.provider(), cfg.prefix(), cfg.sceneId(), cfg.region());
    }

    @PostMapping("/sms/verify")
    public AuthTokenResponse verifySms(@Valid @RequestBody VerifySmsOtpRequest body) {
        return authService.verifyOtp(body);
    }

    @PostMapping("/password/login")
    public AuthTokenResponse passwordLogin(@Valid @RequestBody PasswordLoginRequest body) {
        return authService.loginWithPassword(body);
    }

    @PostMapping("/register/complete")
    public UserProfileResponse completeRegistration(@Valid @RequestBody CompleteRegistrationRequest body) {
        return authService.completeRegistration(CurrentUser.requireUserId(), body);
    }

    @PostMapping("/password/reset/verify")
    public PasswordResetTokenResponse resetVerify(@Valid @RequestBody VerifySmsOtpRequest body) {
        return authService.verifyPasswordResetOtp(body);
    }

    @PostMapping("/password/reset/confirm")
    public AuthTokenResponse resetConfirm(@Valid @RequestBody ConfirmPasswordResetRequest body) {
        return authService.confirmPasswordReset(body);
    }

    @PostMapping("/password/change")
    public AuthTokenResponse changePassword(@Valid @RequestBody ChangePasswordRequest body) {
        return authService.changePassword(CurrentUser.requireUserId(), body);
    }

    @PostMapping("/password/set")
    public UserProfileResponse setPassword(@Valid @RequestBody SetPasswordRequest body) {
        return authService.setPassword(CurrentUser.requireUserId(), body);
    }

    @PostMapping("/oauth/google")
    public AuthTokenResponse googleLogin(@Valid @RequestBody GoogleLoginRequest body) {
        return authService.loginWithGoogle(body);
    }

    @PostMapping("/token/refresh")
    public AuthTokenResponse refresh(@Valid @RequestBody RefreshTokenRequest body) {
        return authService.refreshToken(body);
    }

    @PostMapping("/logout")
    public ResponseEntity<Void> logout(@RequestBody(required = false) LogoutRequest body) {
        authService.logout(
                CurrentUser.requireUserId(),
                body != null ? body : new LogoutRequest(null));
        return ResponseEntity.noContent().build();
    }
}
