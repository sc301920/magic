-- =============================================================================
-- AI 明信片海报（photo-abstract-editorial）任务与配额
-- Free: 1 张（终身） / Pro: 20 张/月 / Max(explorer): 100 张/月 / 加购包: 10 张
-- =============================================================================

ALTER TABLE subscription_plans
  ADD COLUMN IF NOT EXISTS ai_postcard_monthly_limit INT NOT NULL DEFAULT 0;

COMMENT ON COLUMN subscription_plans.ai_postcard_monthly_limit IS
  'AI 明信片月配额；Free 用 1 表示终身 1 张（应用层 period=lifetime）';

UPDATE subscription_plans SET ai_postcard_monthly_limit = 1 WHERE tier = 'free';
UPDATE subscription_plans SET ai_postcard_monthly_limit = 20 WHERE tier = 'pro';
UPDATE subscription_plans SET ai_postcard_monthly_limit = 100 WHERE tier IN ('max', 'explorer');

-- 用户加购额度（单独购买包累计余额）
CREATE TABLE IF NOT EXISTS user_ai_postcard_credits (
  user_id         UUID PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  balance         INT NOT NULL DEFAULT 0 CHECK (balance >= 0),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE user_ai_postcard_credits IS 'AI 明信片加购余额';

-- 套餐配额用量（Free: period_key=lifetime；付费: YYYY-MM）
CREATE TABLE IF NOT EXISTS ai_postcard_quota_usage (
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  period_key      VARCHAR(20) NOT NULL,
  used_count      INT NOT NULL DEFAULT 0 CHECK (used_count >= 0),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, period_key)
);

COMMENT ON TABLE ai_postcard_quota_usage IS 'AI 明信片套餐配额用量；Free 用 lifetime，会员用 YYYY-MM';

-- 加购流水（演示/手工开通；后续接支付回调）
CREATE TABLE IF NOT EXISTS ai_postcard_credit_ledger (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  delta           INT NOT NULL,
  reason          VARCHAR(40) NOT NULL,
  external_txn_id VARCHAR(255),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_ai_postcard_credit_ledger_user
  ON ai_postcard_credit_ledger(user_id, created_at DESC);

-- 生成任务
CREATE TABLE IF NOT EXISTS poster_jobs (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  location_id         UUID REFERENCES locations(id) ON DELETE SET NULL,
  album_id            UUID REFERENCES travel_albums(id) ON DELETE SET NULL,
  source_photo_id     UUID REFERENCES location_photos(id) ON DELETE SET NULL,
  template_key        VARCHAR(50) NOT NULL DEFAULT 'ai_postcard',
  status              VARCHAR(20) NOT NULL DEFAULT 'queued'
    CHECK (status IN (
      'queued', 'uploading', 'understanding', 'generating',
      'composing', 'uploading_result', 'completed', 'failed', 'cancelled'
    )),
  source_object_key   TEXT NOT NULL,
  source_bucket       VARCHAR(100),
  result_object_key   TEXT,
  result_bucket       VARCHAR(100),
  result_url          TEXT,
  title_en            VARCHAR(120),
  subtitle_en         VARCHAR(200),
  abstract_prompt     TEXT,
  error_code          VARCHAR(50),
  error_message       TEXT,
  quota_source        VARCHAR(20)
    CHECK (quota_source IS NULL OR quota_source IN ('plan', 'credit', 'admin')),
  progress            INT NOT NULL DEFAULT 0 CHECK (progress >= 0 AND progress <= 100),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  started_at          TIMESTAMPTZ,
  completed_at        TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_poster_jobs_user_created
  ON poster_jobs(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_poster_jobs_source_photo
  ON poster_jobs(user_id, source_photo_id, created_at DESC)
  WHERE source_photo_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_poster_jobs_status_created
  ON poster_jobs(status, created_at ASC)
  WHERE status IN ('queued', 'understanding', 'generating', 'composing');

COMMENT ON TABLE poster_jobs IS 'AI 明信片生成任务（App 轮询 / Worker 认领）';
COMMENT ON COLUMN poster_jobs.source_photo_id IS '关联游记照片 ID，用于下次进入回显上次成品';
