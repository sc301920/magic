package com.travelalbum.service;

import com.travelalbum.api.exception.ApiException;
import com.travelalbum.config.AppProperties;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

@Component
public class CaptchaVerifier {

    private final AppProperties props;

    public CaptchaVerifier(AppProperties props) {
        this.props = props;
    }

    public void verify(String captchaToken) {
        if (captchaToken == null || captchaToken.isBlank()) {
            throw new ApiException("captcha_required", "请先完成安全验证", HttpStatus.FORBIDDEN);
        }
        String prefix = props.captcha().devBypassPrefix();
        if (prefix != null && !prefix.isBlank() && captchaToken.startsWith(prefix)) {
            return;
        }
        // 生产环境：对接阿里云验证码 2.0 服务端验票；本地请用 dev-captcha- 前缀
        throw new ApiException(
                "captcha_invalid",
                "人机验证未通过（本地开发请传 captchaToken: \"dev-captcha-ok\"）",
                HttpStatus.FORBIDDEN);
    }
}
