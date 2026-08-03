-- =============================================================================
-- 手机号 + 短信验证码登录
-- Spring Boot 发码/验码并签发 JWT；profiles.phone_e164 为登录主键
-- Supabase 云环境：auth.users.phone 与 profiles.phone_e164 保持一致
-- =============================================================================

-- profiles 扩展
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS phone_e164 VARCHAR(20),
  ADD COLUMN IF NOT EXISTS phone_country_code CHAR(2) NOT NULL DEFAULT 'CN',
  ADD COLUMN IF NOT EXISTS phone_verified_at TIMESTAMPTZ;

COMMENT ON COLUMN profiles.phone_e164 IS 'E.164 格式，如 +8613800138000；登录主标识';
COMMENT ON COLUMN profiles.phone_verified_at IS '手机号验证通过时间';

CREATE UNIQUE INDEX IF NOT EXISTS uq_profiles_phone_e164
  ON profiles(phone_e164)
  WHERE phone_e164 IS NOT NULL;

-- 已注册用户至少有手机号（游客 is_guest=true 除外）
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'profiles_registered_phone_chk'
  ) THEN
    ALTER TABLE profiles ADD CONSTRAINT profiles_registered_phone_chk
      CHECK (
        is_guest = TRUE
        OR phone_e164 IS NOT NULL
      );
  END IF;
EXCEPTION
  WHEN check_violation THEN
    RAISE NOTICE 'profiles_registered_phone_chk skipped: existing rows need phone backfill';
END $$;

-- 短信验证码请求（仅存 hash，明文不落库）
CREATE TABLE IF NOT EXISTS phone_otp_requests (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  phone_e164        VARCHAR(20) NOT NULL,
  code_hash         VARCHAR(255) NOT NULL,
  purpose           VARCHAR(20) NOT NULL DEFAULT 'login'
    CHECK (purpose IN ('login', 'bind', 'verify')),
  attempts          INT NOT NULL DEFAULT 0,
  max_attempts      INT NOT NULL DEFAULT 5,
  expires_at        TIMESTAMPTZ NOT NULL,
  consumed_at       TIMESTAMPTZ,
  ip_address        INET,
  device_id         VARCHAR(255),
  sms_provider      VARCHAR(30),
  provider_message_id VARCHAR(255),
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE phone_otp_requests IS '短信 OTP；Spring Boot 写入，验码成功后 consumed_at 标记';
CREATE INDEX IF NOT EXISTS idx_phone_otp_phone_created
  ON phone_otp_requests(phone_e164, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_phone_otp_active
  ON phone_otp_requests(phone_e164, expires_at)
  WHERE consumed_at IS NULL;

-- 登录会话 / Refresh Token（JWT 双 token）
CREATE TABLE IF NOT EXISTS user_sessions (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  refresh_token_hash  VARCHAR(255) NOT NULL,
  device_id           VARCHAR(255),
  platform            VARCHAR(20)
    CHECK (platform IN ('ios', 'android', 'web', 'windows', 'macos', 'linux')),
  app_version         VARCHAR(20),
  ip_address          INET,
  expires_at          TIMESTAMPTZ NOT NULL,
  revoked_at          TIMESTAMPTZ,
  last_used_at        TIMESTAMPTZ,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE user_sessions IS 'Refresh Token 会话；Access Token 仅 JWT 无状态校验';
CREATE INDEX IF NOT EXISTS idx_user_sessions_user_id ON user_sessions(user_id, created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS uq_user_sessions_refresh_hash
  ON user_sessions(refresh_token_hash)
  WHERE revoked_at IS NULL;

-- 发码频率限制辅助视图（同一号码 60s 内是否已发码）
CREATE OR REPLACE VIEW phone_otp_rate_limit AS
SELECT
  phone_e164,
  MAX(created_at) AS last_sent_at,
  COUNT(*) FILTER (WHERE created_at > now() - INTERVAL '1 hour') AS sends_last_hour
FROM phone_otp_requests
GROUP BY phone_e164;

COMMENT ON VIEW phone_otp_rate_limit IS 'API 发码前检查：last_sent_at 距现在 < 60s 则拒绝';
