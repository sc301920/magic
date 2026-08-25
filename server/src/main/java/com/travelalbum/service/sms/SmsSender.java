package com.travelalbum.service.sms;

/**
 * 短信验证码通道。
 * <ul>
 *   <li>{@link Mode#LOCAL_CODE}：业务侧生成码并自行校验（noop / 传统短信）</li>
 *   <li>{@link Mode#REMOTE_VERIFY}：号码认证「短信认证」由阿里云生成并 {@code CheckSmsVerifyCode}</li>
 * </ul>
 */
public interface SmsSender {

    enum Mode {
        LOCAL_CODE,
        REMOTE_VERIFY
    }

    Mode mode();

    /**
     * @param phoneCn     国内 11 位
     * @param purpose     login / reset_password 等
     * @param localCode   LOCAL_CODE 模式必传；REMOTE_VERIFY 传 null
     * @param validSeconds 有效期秒
     * @return 网关消息 ID（可空）
     */
    String sendOtp(String phoneCn, String purpose, String localCode, int validSeconds);

    /**
     * REMOTE_VERIFY 模式下校验用户输入；LOCAL_CODE 默认返回 false（由业务侧哈希校验）。
     */
    default boolean verifyOtp(String phoneCn, String code) {
        return false;
    }
}
