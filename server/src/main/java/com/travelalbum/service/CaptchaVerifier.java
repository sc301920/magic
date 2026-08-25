package com.travelalbum.service;

import com.aliyun.captcha20230305.Client;
import com.aliyun.captcha20230305.models.VerifyIntelligentCaptchaRequest;
import com.aliyun.captcha20230305.models.VerifyIntelligentCaptchaResponse;
import com.aliyun.captcha20230305.models.VerifyIntelligentCaptchaResponseBody;
import com.aliyun.teaopenapi.models.Config;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.config.AppProperties;
import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

@Component
public class CaptchaVerifier {

    private static final Logger log = LoggerFactory.getLogger(CaptchaVerifier.class);

    private final AppProperties props;
    private Client aliyunClient;

    public CaptchaVerifier(AppProperties props) {
        this.props = props;
    }

    @PostConstruct
    void init() {
        AppProperties.Captcha captcha = props.captcha();
        if (captcha == null || !captcha.aliyunEnabled()) {
            log.info("Captcha verifier: demo/bypass mode (aliyun disabled)");
            return;
        }
        try {
            Config config = new Config()
                    .setAccessKeyId(captcha.resolvedAccessKeyId())
                    .setAccessKeySecret(captcha.resolvedAccessKeySecret());
            config.endpoint = captcha.resolvedEndpoint();
            aliyunClient = new Client(config);
            log.info("Captcha verifier: Aliyun ready sceneId={} endpoint={}",
                    captcha.sceneId(), captcha.resolvedEndpoint());
        } catch (Exception e) {
            throw new IllegalStateException("初始化阿里云验证码客户端失败", e);
        }
    }

    public void verify(String captchaToken) {
        if (captchaToken == null || captchaToken.isBlank()) {
            throw new ApiException("captcha_required", "请先完成安全验证", HttpStatus.FORBIDDEN);
        }

        AppProperties.Captcha captcha = props.captcha();
        String prefix = captcha != null ? captcha.devBypassPrefix() : null;
        if (prefix != null && !prefix.isBlank() && captchaToken.startsWith(prefix)) {
            return;
        }

        if (aliyunClient == null || captcha == null || !captcha.aliyunEnabled()) {
            throw new ApiException(
                    "captcha_invalid",
                    "人机验证未通过（本地开发请传 captchaToken: \"dev-captcha-ok\"）",
                    HttpStatus.FORBIDDEN);
        }

        try {
            VerifyIntelligentCaptchaRequest request = new VerifyIntelligentCaptchaRequest()
                    .setCaptchaVerifyParam(captchaToken)
                    .setSceneId(captcha.sceneId());
            VerifyIntelligentCaptchaResponse response = aliyunClient.verifyIntelligentCaptcha(request);
            VerifyIntelligentCaptchaResponseBody body = response.getBody();
            Boolean ok = body != null && body.getResult() != null
                    ? body.getResult().getVerifyResult()
                    : null;
            String verifyCode = body != null && body.getResult() != null
                    ? body.getResult().getVerifyCode()
                    : null;
            if (!Boolean.TRUE.equals(ok)) {
                log.warn("Aliyun captcha rejected verifyCode={} requestId={}",
                        verifyCode, body != null ? body.getRequestId() : null);
                throw new ApiException("captcha_invalid", "人机验证未通过，请重试", HttpStatus.FORBIDDEN);
            }
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.error("Aliyun captcha verify error", e);
            throw new ApiException("captcha_invalid", "人机验证服务异常，请稍后重试", HttpStatus.BAD_GATEWAY);
        }
    }

    /** 供客户端初始化阿里云验证码组件（不含密钥）。 */
    public CaptchaClientConfig clientConfig() {
        AppProperties.Captcha captcha = props.captcha();
        if (captcha != null && captcha.aliyunEnabled()
                && captcha.prefix() != null && !captcha.prefix().isBlank()) {
            String region = captcha.region() == null || captcha.region().isBlank()
                    ? "cn"
                    : captcha.region();
            return new CaptchaClientConfig("aliyun", captcha.prefix(), captcha.sceneId(), region);
        }
        return new CaptchaClientConfig("demo", null, null, null);
    }

    public record CaptchaClientConfig(String provider, String prefix, String sceneId, String region) {}
}
