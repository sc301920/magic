-- =============================================================================
-- 订阅：三档套餐 Free / Pro / Max + 用户订阅 + 支付流水
-- 映射：SubscriptionPlansPage、SubscriptionService、openapi.json
-- =============================================================================

CREATE TABLE IF NOT EXISTS subscription_plans (
  tier                        VARCHAR(20) PRIMARY KEY
    CHECK (tier IN ('free', 'pro', 'max', 'explorer')),
  name                        VARCHAR(50) NOT NULL,
  tagline                     TEXT,
  yearly_price_cents          INT NOT NULL DEFAULT 0,
  monthly_price_cents         INT NOT NULL DEFAULT 0,
  original_yearly_price_cents INT,
  max_albums                  INT,
  max_photos_per_location     INT,
  cloud_backup                BOOLEAN NOT NULL DEFAULT FALSE,
  poster_templates            INT NOT NULL DEFAULT 0,
  ai_travel_summary           BOOLEAN NOT NULL DEFAULT FALSE,
  collaboration_map_members   INT,
  supports_trial              BOOLEAN NOT NULL DEFAULT FALSE,
  trial_days                  INT NOT NULL DEFAULT 0,
  is_active                   BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at                  TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT subscription_plans_prices_chk CHECK (
    yearly_price_cents >= 0 AND monthly_price_cents >= 0
  )
);

COMMENT ON TABLE subscription_plans IS '订阅套餐主数据；权益 NULL 表示无限制；poster_templates=-1 表示全部模板';
COMMENT ON COLUMN subscription_plans.max_albums IS 'NULL=无限多城市';
COMMENT ON COLUMN subscription_plans.max_photos_per_location IS 'Free=3 Pro=50 Max=100';

CREATE TABLE IF NOT EXISTS user_subscriptions (
  id                        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                   UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  tier                      VARCHAR(20) NOT NULL REFERENCES subscription_plans(tier),
  billing_cycle             VARCHAR(20) CHECK (billing_cycle IN ('monthly', 'yearly')),
  status                    VARCHAR(20) NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'trialing', 'past_due', 'cancelled', 'expired')),
  is_trialing               BOOLEAN NOT NULL DEFAULT FALSE,
  trial_ends_at             TIMESTAMPTZ,
  current_period_start      TIMESTAMPTZ,
  current_period_end        TIMESTAMPTZ,
  cancel_at_period_end      BOOLEAN NOT NULL DEFAULT FALSE,
  payment_channel           VARCHAR(20)
    CHECK (payment_channel IN ('wechat', 'apple', 'google', 'manual')),
  external_subscription_id  VARCHAR(255),
  created_at                TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at                TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT user_subscriptions_user_id_key UNIQUE (user_id)
);

COMMENT ON TABLE user_subscriptions IS '用户当前订阅（每用户一条，升降档时 UPDATE）';

CREATE INDEX IF NOT EXISTS idx_user_subscriptions_user_id ON user_subscriptions(user_id);

CREATE TABLE IF NOT EXISTS subscription_payments (
  id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id                 UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  subscription_id         UUID REFERENCES user_subscriptions(id) ON DELETE SET NULL,
  tier                    VARCHAR(20) NOT NULL REFERENCES subscription_plans(tier),
  billing_cycle           VARCHAR(20) CHECK (billing_cycle IN ('monthly', 'yearly')),
  amount_cents            INT NOT NULL,
  currency                CHAR(3) NOT NULL DEFAULT 'CNY',
  payment_channel         VARCHAR(20)
    CHECK (payment_channel IN ('wechat', 'apple', 'google', 'manual')),
  external_transaction_id VARCHAR(255),
  status                  VARCHAR(20) NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'succeeded', 'failed', 'refunded')),
  paid_at                 TIMESTAMPTZ,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_subscription_payments_user_id ON subscription_payments(user_id, created_at DESC);

-- 协作地图成员（Explorer 档，v2 预留）
CREATE TABLE IF NOT EXISTS album_collaborators (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  album_id        UUID NOT NULL REFERENCES travel_albums(id) ON DELETE CASCADE,
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  role            VARCHAR(20) NOT NULL DEFAULT 'editor'
    CHECK (role IN ('owner', 'editor', 'viewer')),
  invited_by      UUID REFERENCES profiles(id) ON DELETE SET NULL,
  joined_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (album_id, user_id)
);

COMMENT ON TABLE album_collaborators IS 'Explorer 协作地图，单本最多 5 人（应用层校验）';

-- 当前用户有效权益视图（API GET /v1/me/subscription 可直接查询）
CREATE OR REPLACE VIEW user_entitlements AS
SELECT
  p.id AS user_id,
  COALESCE(us.tier, 'free') AS tier,
  COALESCE(us.billing_cycle, 'yearly') AS billing_cycle,
  COALESCE(us.status, 'active') AS subscription_status,
  COALESCE(us.is_trialing, FALSE) AS is_trialing,
  us.trial_ends_at,
  us.current_period_end AS expires_at,
  sp.max_albums,
  sp.max_photos_per_location,
  sp.cloud_backup,
  sp.poster_templates,
  sp.ai_travel_summary,
  sp.collaboration_map_members
FROM profiles p
LEFT JOIN user_subscriptions us
  ON us.user_id = p.id AND us.status IN ('active', 'trialing')
LEFT JOIN subscription_plans sp
  ON sp.tier = COALESCE(us.tier, 'free');

COMMENT ON VIEW user_entitlements IS '合并 profiles + 当前订阅 + 套餐权益';
