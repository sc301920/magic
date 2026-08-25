-- =============================================================================
-- 短信 OTP 安全策略：频率限制、发送日志、人机验证审计
-- 策略（与 application.yml / .env 保持一致）：
--   - 同一手机号 60s 内仅可发送 1 次
--   - 同一手机号自然日（Asia/Shanghai）上限 5 次
--   - 验证码 5 分钟过期（phone_otp_requests.expires_at）
--   - 发码前必须通过人机验证（captcha_passed）
-- =============================================================================

-- 发码结果日志（成功/失败均记录，便于排查与监控）
CREATE TABLE IF NOT EXISTS sms_send_logs (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  phone_e164            VARCHAR(20) NOT NULL,
  purpose               VARCHAR(20)
    CHECK (purpose IS NULL OR purpose IN ('login', 'bind', 'verify', 'reset_password')),
  success               BOOLEAN NOT NULL,
  failure_reason        VARCHAR(100),
  ip_address            INET,
  device_id             VARCHAR(255),
  captcha_provider      VARCHAR(30) DEFAULT 'aliyun',
  captcha_passed        BOOLEAN NOT NULL DEFAULT FALSE,
  captcha_token_id      VARCHAR(255),
  sms_provider          VARCHAR(30),
  provider_message_id   VARCHAR(255),
  otp_request_id        UUID REFERENCES phone_otp_requests(id) ON DELETE SET NULL,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE sms_send_logs IS '短信发送审计日志；每次发码请求一条，含人机验证与网关结果';
CREATE INDEX IF NOT EXISTS idx_sms_send_logs_phone_created
  ON sms_send_logs(phone_e164, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_sms_send_logs_success_created
  ON sms_send_logs(success, created_at DESC);

-- phone_otp_requests 补充人机验证与网关状态（若列已存在则跳过）
ALTER TABLE phone_otp_requests
  ADD COLUMN IF NOT EXISTS captcha_passed BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS captcha_token_id VARCHAR(255),
  ADD COLUMN IF NOT EXISTS send_status VARCHAR(20) DEFAULT 'sent'
    CHECK (send_status IN ('sent', 'failed', 'blocked'));

COMMENT ON COLUMN phone_otp_requests.expires_at IS '验证码过期时间；默认创建后 5 分钟（SMS_OTP_TTL_SECONDS=300）';

-- 频率限制视图（发码前 API 查询）
-- PG 不允许 OR REPLACE 改变列名/顺序（V6 第三列为 sends_last_hour，此处插入 sends_today）
DROP VIEW IF EXISTS phone_otp_rate_limit;
CREATE VIEW phone_otp_rate_limit AS
SELECT
  r.phone_e164,
  MAX(r.created_at) AS last_sent_at,
  COUNT(*) FILTER (
    WHERE r.created_at >= (CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Shanghai')::date
      AT TIME ZONE 'Asia/Shanghai'
  ) AS sends_today,
  COUNT(*) FILTER (
    WHERE r.created_at > now() - INTERVAL '1 hour'
  ) AS sends_last_hour
FROM phone_otp_requests r
GROUP BY r.phone_e164;

COMMENT ON VIEW phone_otp_rate_limit IS
  '发码前检查：距 last_sent_at < 60s 拒绝；sends_today >= 5 拒绝（自然日按 Asia/Shanghai）';

-- 便捷函数：是否允许发码（Spring Boot 可调用或内联同等逻辑）
CREATE OR REPLACE FUNCTION can_send_sms_otp(p_phone_e164 VARCHAR(20))
RETURNS TABLE (
  allowed BOOLEAN,
  reason VARCHAR(100),
  retry_after_seconds INT
) AS $$
DECLARE
  v_last_sent TIMESTAMPTZ;
  v_sends_today INT;
  v_elapsed INT;
BEGIN
  SELECT last_sent_at, sends_today::INT
  INTO v_last_sent, v_sends_today
  FROM phone_otp_rate_limit
  WHERE phone_e164 = p_phone_e164;

  IF v_sends_today IS NOT NULL AND v_sends_today >= 5 THEN
    RETURN QUERY SELECT FALSE, 'daily_limit_exceeded'::VARCHAR(100), 0;
    RETURN;
  END IF;

  IF v_last_sent IS NOT NULL THEN
    v_elapsed := EXTRACT(EPOCH FROM (now() - v_last_sent))::INT;
    IF v_elapsed < 60 THEN
      RETURN QUERY SELECT FALSE, 'cooldown_active'::VARCHAR(100), 60 - v_elapsed;
      RETURN;
    END IF;
  END IF;

  RETURN QUERY SELECT TRUE, NULL::VARCHAR(100), 0;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION can_send_sms_otp IS '返回是否可发码；reason: cooldown_active | daily_limit_exceeded';
