-- =============================================================================
-- 补齐 JPA 实体已有、但旧 schema/ 脚本缺失的表与列（Flyway 生产可 validate）
-- =============================================================================

ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS admin_role_code VARCHAR(40);

ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS client_platform VARCHAR(20);

ALTER TABLE phone_otp_requests
  ADD COLUMN IF NOT EXISTS dev_code VARCHAR(10);

ALTER TABLE user_feedbacks
  ADD COLUMN IF NOT EXISTS user_read_at TIMESTAMPTZ;

CREATE TABLE IF NOT EXISTS admin_roles (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code         VARCHAR(40) NOT NULL UNIQUE,
  name         VARCHAR(80) NOT NULL,
  description  VARCHAR(255),
  permissions  TEXT NOT NULL DEFAULT '*',
  system_role  BOOLEAN NOT NULL DEFAULT FALSE,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS api_request_logs (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  method        VARCHAR(10) NOT NULL,
  path          VARCHAR(512) NOT NULL,
  query_string  VARCHAR(1024),
  status_code   INT NOT NULL,
  duration_ms   BIGINT NOT NULL,
  user_id       UUID,
  client_ip     VARCHAR(64),
  user_agent    VARCHAR(512),
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_api_request_logs_created
  ON api_request_logs (created_at DESC);

CREATE TABLE IF NOT EXISTS client_versions (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  platform            VARCHAR(20) NOT NULL,
  version_name        VARCHAR(20) NOT NULL,
  version_code        INT NOT NULL,
  min_supported_code  INT,
  force_update        BOOLEAN NOT NULL DEFAULT FALSE,
  release_notes       TEXT,
  download_url        VARCHAR(512),
  published_at        TIMESTAMPTZ,
  is_active           BOOLEAN NOT NULL DEFAULT TRUE,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_client_versions_platform_active
  ON client_versions (platform, is_active, version_code DESC);

CREATE TABLE IF NOT EXISTS achievement_definitions (
  level        INT PRIMARY KEY,
  min_cities   INT NOT NULL,
  title        VARCHAR(50) NOT NULL,
  description  TEXT,
  icon_key     VARCHAR(40),
  milestone    BOOLEAN NOT NULL DEFAULT FALSE,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
