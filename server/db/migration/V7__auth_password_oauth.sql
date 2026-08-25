-- =============================================================================
-- 密码登录（可选）+ OAuth + 找回密码
-- 设计稿：验证码/密码双 Tab；注册后可设密码；改密后其他设备下线
-- =============================================================================

ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS password_hash VARCHAR(255),
  ADD COLUMN IF NOT EXISTS password_set_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS registration_completed BOOLEAN NOT NULL DEFAULT FALSE;

COMMENT ON COLUMN profiles.password_hash IS 'bcrypt/argon2；为空则仅支持验证码登录';
COMMENT ON COLUMN profiles.registration_completed IS '是否完成注册引导（昵称/可选密码）';

-- 扩展 OTP 用途：找回/重置密码
ALTER TABLE phone_otp_requests DROP CONSTRAINT IF EXISTS phone_otp_requests_purpose_check;
ALTER TABLE phone_otp_requests ADD CONSTRAINT phone_otp_requests_purpose_check
  CHECK (purpose IN ('login', 'bind', 'verify', 'reset_password'));

-- 密码重置临时凭证（第一步验码通过后签发，第二步提交新密码时校验）
CREATE TABLE IF NOT EXISTS password_reset_tokens (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  phone_e164      VARCHAR(20) NOT NULL,
  token_hash      VARCHAR(255) NOT NULL,
  otp_request_id  UUID REFERENCES phone_otp_requests(id) ON DELETE SET NULL,
  expires_at      TIMESTAMPTZ NOT NULL,
  consumed_at     TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_password_reset_tokens_user
  ON password_reset_tokens(user_id, created_at DESC);

-- 第三方登录绑定（Google 等）
CREATE TABLE IF NOT EXISTS oauth_identities (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id           UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  provider          VARCHAR(30) NOT NULL CHECK (provider IN ('google', 'apple', 'wechat')),
  provider_user_id  VARCHAR(255) NOT NULL,
  email             CITEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_user_id),
  UNIQUE (user_id, provider)
);

COMMENT ON TABLE oauth_identities IS 'OAuth 账号绑定；手机号仍为可选补充绑定';

-- user_sessions 增加「改密后保留当前设备」标记
ALTER TABLE user_sessions
  ADD COLUMN IF NOT EXISTS keep_on_password_change BOOLEAN NOT NULL DEFAULT FALSE;

COMMENT ON COLUMN user_sessions.keep_on_password_change IS
  '改密时若为当前会话则设为 true，其余会话 revoked_at 写入';
