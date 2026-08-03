-- =============================================================================
-- Feature Flags（架构 ADR-004；Supabase 配置表方案）
-- =============================================================================

CREATE TABLE IF NOT EXISTS feature_flags (
  key           TEXT PRIMARY KEY,
  enabled       BOOLEAN NOT NULL DEFAULT FALSE,
  rollout       INT NOT NULL DEFAULT 100
    CHECK (rollout BETWEEN 0 AND 100),
  description   TEXT,
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE feature_flags IS '功能开关；rollout 为灰度百分比 0-100';

-- 可选：按用户覆盖（PostHog 升级前的高级灰度预留）
CREATE TABLE IF NOT EXISTS feature_flag_overrides (
  user_id       UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  flag_key      TEXT NOT NULL REFERENCES feature_flags(key) ON DELETE CASCADE,
  enabled       BOOLEAN NOT NULL,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, flag_key)
);
