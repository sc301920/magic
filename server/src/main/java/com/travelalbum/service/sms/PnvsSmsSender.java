package com.travelalbum.service.sms;

import com.aliyun.dypnsapi20170525.Client;
import com.aliyun.dypnsapi20170525.models.CheckSmsVerifyCodeRequest;
import com.aliyun.dypnsapi20170525.models.CheckSmsVerifyCodeResponse;
import com.aliyun.dypnsapi20170525.models.SendSmsVerifyCodeRequest;
import com.aliyun.dypnsapi20170525.models.SendSmsVerifyCodeResponse;
import com.aliyun.teaopenapi.models.Config;
import com.travelalbum.api.exception.ApiException;
import com.travelalbum.config.AppProperties;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * 号码认证「短信认证」：个人开发者可用系统赠送签名/模板，免企业资质。
 * 必须用 {@code ##code##} 让阿里云生成码，才能用 CheckSmsVerifyCode 校验。
 */
@Component
@ConditionalOnProperty(name = "app.sms.provider", havingValue = "pnvs")
public class PnvsSmsSender implements SmsSender {

    private static final Logger log = LoggerFactory.getLogger(PnvsSmsSender.class);

    private final AppProperties.Sms sms;
    private final Client client;

    public PnvsSmsSender(AppProperties props) throws Exception {
        this.sms = props.sms();
        if (!sms.pnvsEnabled()) {
            throw new IllegalStateException(
                    "app.sms.provider=pnvs 但缺少 signName/templateCode/AccessKey，请检查配置");
        }
        Config config = new Config()
                .setAccessKeyId(sms.resolvedAccessKeyId())
                .setAccessKeySecret(sms.resolvedAccessKeySecret());
        String endpoint = sms.endpoint();
        config.endpoint = (endpoint == null || endpoint.isBlank())
                ? "dypnsapi.aliyuncs.com"
                : endpoint;
        this.client = new Client(config);
        log.info("PNVS SMS auth ready, sign={}, loginTemplate={}, scheme={}",
                sms.signName(), sms.resolvedTemplateCode("login"), sms.schemeName());
    }

    @Override
    public Mode mode() {
        return Mode.REMOTE_VERIFY;
    }

    @Override
    public String sendOtp(String phoneCn, String purpose, String localCode, int validSeconds) {
        int minutes = Math.max(1, (int) Math.ceil(validSeconds / 60.0));
        String templateCode = sms.resolvedTemplateCode(purpose);
        try {
            SendSmsVerifyCodeRequest request = new SendSmsVerifyCodeRequest()
                    .setPhoneNumber(phoneCn)
                    .setSignName(sms.signName())
                    .setTemplateCode(templateCode)
                    .setTemplateParam("{\"code\":\"##code##\",\"min\":\"" + minutes + "\"}")
                    .setCountryCode("86")
                    .setValidTime((long) validSeconds)
                    .setInterval((long) Math.max(1, sms.cooldownSeconds()))
                    .setCodeLength(6L)
                    .setCodeType(1L)
                    .setReturnVerifyCode(sms.devLogPlaintext());
            if (sms.schemeName() != null && !sms.schemeName().isBlank()) {
                request.setSchemeName(sms.schemeName());
            }
            SendSmsVerifyCodeResponse response = client.sendSmsVerifyCode(request);
            String code = response.getBody() != null ? response.getBody().getCode() : null;
            if (!"OK".equalsIgnoreCase(code)) {
                String msg = response.getBody() != null ? response.getBody().getMessage() : "unknown";
                log.warn("PNVS SendSmsVerifyCode failed phone={} template={} code={} message={}",
                        phoneCn, templateCode, code, msg);
                throw new ApiException("sms_send_failed", "短信发送失败，请稍后重试", HttpStatus.BAD_GATEWAY);
            }
            if (sms.devLogPlaintext()
                    && response.getBody() != null
                    && response.getBody().getModel() != null) {
                log.info("[DEV PNVS] phone={} verifyCode={}", phoneCn, response.getBody().getModel().getVerifyCode());
            }
            Object outId = response.getBody().getModel() != null
                    ? response.getBody().getModel().getOutId()
                    : null;
            return outId != null ? String.valueOf(outId) : "pnvs-ok";
        } catch (ApiException e) {
            throw e;
        } catch (Exception e) {
            log.error("PNVS SendSmsVerifyCode error phone={}", phoneCn, e);
            throw new ApiException("sms_send_failed", "短信发送失败，请稍后重试", HttpStatus.BAD_GATEWAY);
        }
    }

    @Override
    public boolean verifyOtp(String phoneCn, String code) {
        try {
            CheckSmsVerifyCodeRequest request = new CheckSmsVerifyCodeRequest()
                    .setPhoneNumber(phoneCn)
                    .setVerifyCode(code)
                    .setCountryCode("86");
            if (sms.schemeName() != null && !sms.schemeName().isBlank()) {
                request.setSchemeName(sms.schemeName());
            }
            CheckSmsVerifyCodeResponse response = client.checkSmsVerifyCode(request);
            if (response.getBody() == null || !Boolean.TRUE.equals(response.getBody().getSuccess())) {
                String msg = response.getBody() != null ? response.getBody().getMessage() : "unknown";
                log.warn("PNVS CheckSmsVerifyCode call failed phone={} message={}", phoneCn, msg);
                return false;
            }
            String result = response.getBody().getModel() != null
                    ? response.getBody().getModel().getVerifyResult()
                    : null;
            return "PASS".equalsIgnoreCase(result);
        } catch (Exception e) {
            log.error("PNVS CheckSmsVerifyCode error phone={}", phoneCn, e);
            throw new ApiException("otp_invalid", "验证码校验服务异常，请稍后重试", HttpStatus.BAD_GATEWAY);
        }
    }
}
