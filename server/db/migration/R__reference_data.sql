-- =============================================================================
-- 主数据：三档订阅套餐 + Feature Flags
-- 可重复执行（UPSERT）
-- =============================================================================

INSERT INTO subscription_plans (
  tier, name, tagline,
  yearly_price_cents, monthly_price_cents, original_yearly_price_cents,
  max_albums, max_photos_per_location,
  cloud_backup, poster_templates, ai_travel_summary, collaboration_map_members,
  supports_trial, trial_days
) VALUES
  (
    'free', '免费版', '轻量体验，随时开始',
    0, 0, NULL,
    3, 3,
    FALSE, 0, FALSE, NULL,
    FALSE, 0
  ),
  (
    'pro', 'Pro', '认真记录每一次旅行',
    2800, 500, 4800,
    NULL, 10,
    TRUE, 5, FALSE, NULL,
    TRUE, 7
  ),
  (
    'explorer', 'Explorer', '深度旅行者的首选',
    6800, 1200, 11800,
    NULL, NULL,
    TRUE, 12, TRUE, 5,
    FALSE, 0
  )
ON CONFLICT (tier) DO UPDATE SET
  name = EXCLUDED.name,
  tagline = EXCLUDED.tagline,
  yearly_price_cents = EXCLUDED.yearly_price_cents,
  monthly_price_cents = EXCLUDED.monthly_price_cents,
  original_yearly_price_cents = EXCLUDED.original_yearly_price_cents,
  max_albums = EXCLUDED.max_albums,
  max_photos_per_location = EXCLUDED.max_photos_per_location,
  cloud_backup = EXCLUDED.cloud_backup,
  poster_templates = EXCLUDED.poster_templates,
  ai_travel_summary = EXCLUDED.ai_travel_summary,
  collaboration_map_members = EXCLUDED.collaboration_map_members,
  supports_trial = EXCLUDED.supports_trial,
  trial_days = EXCLUDED.trial_days,
  updated_at = now();

INSERT INTO feature_flags (key, enabled, rollout, description) VALUES
  ('new_homepage', FALSE, 0, '新版首页'),
  ('ai_recommendations', TRUE, 20, 'AI 推荐（灰度 20%）'),
  ('dark_mode', TRUE, 100, '深色模式'),
  ('subscription_paywall', TRUE, 100, '订阅升级页'),
  ('cloud_sync', TRUE, 100, '云端同步（Pro+）'),
  ('travel_poster', TRUE, 100, '旅行海报生成'),
  ('collab_map', FALSE, 0, '协作地图（Explorer）')
ON CONFLICT (key) DO UPDATE SET
  enabled = EXCLUDED.enabled,
  rollout = EXCLUDED.rollout,
  description = EXCLUDED.description,
  updated_at = now();
