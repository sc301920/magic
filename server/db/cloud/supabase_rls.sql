-- =============================================================================
-- Supabase 云数据库：Row Level Security 策略
-- 在 schema + reference_data 执行之后运行
-- 依赖 Supabase auth.uid()；本地纯 PostgreSQL 可跳过本文件
-- =============================================================================

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE travel_albums ENABLE ROW LEVEL SECURITY;
ALTER TABLE locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE location_companions ENABLE ROW LEVEL SECURITY;
ALTER TABLE location_photos ENABLE ROW LEVEL SECURITY;
ALTER TABLE travel_posters ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_recommendation_states ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE sync_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE deletion_audit ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscription_payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE album_collaborators ENABLE ROW LEVEL SECURITY;
ALTER TABLE feature_flag_overrides ENABLE ROW LEVEL SECURITY;

-- profiles：仅本人读写
DROP POLICY IF EXISTS profiles_select_own ON profiles;
CREATE POLICY profiles_select_own ON profiles
  FOR SELECT USING (auth.uid() = id);

DROP POLICY IF EXISTS profiles_update_own ON profiles;
CREATE POLICY profiles_update_own ON profiles
  FOR UPDATE USING (auth.uid() = id);

DROP POLICY IF EXISTS profiles_insert_own ON profiles;
CREATE POLICY profiles_insert_own ON profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

-- user_settings
DROP POLICY IF EXISTS user_settings_own ON user_settings;
CREATE POLICY user_settings_own ON user_settings
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- travel_albums
DROP POLICY IF EXISTS travel_albums_own ON travel_albums;
CREATE POLICY travel_albums_own ON travel_albums
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- locations
DROP POLICY IF EXISTS locations_own ON locations;
CREATE POLICY locations_own ON locations
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- location_companions（通过 location 归属校验）
DROP POLICY IF EXISTS location_companions_own ON location_companions;
CREATE POLICY location_companions_own ON location_companions
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM locations l
      WHERE l.id = location_companions.location_id AND l.user_id = auth.uid()
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM locations l
      WHERE l.id = location_companions.location_id AND l.user_id = auth.uid()
    )
  );

-- location_photos
DROP POLICY IF EXISTS location_photos_own ON location_photos;
CREATE POLICY location_photos_own ON location_photos
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- travel_posters
DROP POLICY IF EXISTS travel_posters_own ON travel_posters;
CREATE POLICY travel_posters_own ON travel_posters
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- user_recommendation_states
DROP POLICY IF EXISTS user_recommendation_states_own ON user_recommendation_states;
CREATE POLICY user_recommendation_states_own ON user_recommendation_states
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- user_devices / sync_logs
DROP POLICY IF EXISTS user_devices_own ON user_devices;
CREATE POLICY user_devices_own ON user_devices
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS sync_logs_own ON sync_logs;
CREATE POLICY sync_logs_own ON sync_logs
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- deletion_audit
DROP POLICY IF EXISTS deletion_audit_own ON deletion_audit;
CREATE POLICY deletion_audit_own ON deletion_audit
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- user_subscriptions / subscription_payments
DROP POLICY IF EXISTS user_subscriptions_own ON user_subscriptions;
CREATE POLICY user_subscriptions_own ON user_subscriptions
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS subscription_payments_own ON subscription_payments;
CREATE POLICY subscription_payments_own ON subscription_payments
  FOR SELECT USING (auth.uid() = user_id);

-- album_collaborators：所有者可管理，成员可读
DROP POLICY IF EXISTS album_collaborators_member ON album_collaborators;
CREATE POLICY album_collaborators_member ON album_collaborators
  FOR SELECT USING (
    auth.uid() = user_id
    OR EXISTS (
      SELECT 1 FROM travel_albums ta
      WHERE ta.id = album_collaborators.album_id AND ta.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS album_collaborators_owner_write ON album_collaborators;
CREATE POLICY album_collaborators_owner_write ON album_collaborators
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM travel_albums ta
      WHERE ta.id = album_collaborators.album_id AND ta.user_id = auth.uid()
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM travel_albums ta
      WHERE ta.id = album_collaborators.album_id AND ta.user_id = auth.uid()
    )
  );

-- feature_flags：全员只读（管理后台/service role 写入）
ALTER TABLE feature_flags ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS feature_flags_read_all ON feature_flags;
CREATE POLICY feature_flags_read_all ON feature_flags
  FOR SELECT USING (TRUE);

DROP POLICY IF EXISTS feature_flag_overrides_own ON feature_flag_overrides;
CREATE POLICY feature_flag_overrides_own ON feature_flag_overrides
  FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

-- subscription_plans：全员只读
ALTER TABLE subscription_plans ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS subscription_plans_read_all ON subscription_plans;
CREATE POLICY subscription_plans_read_all ON subscription_plans
  FOR SELECT USING (TRUE);

-- phone_otp_requests / user_sessions / sms_send_logs：仅 Spring Boot service role 访问，客户端不可直连
ALTER TABLE phone_otp_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE sms_send_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_sessions_select_own ON user_sessions;
CREATE POLICY user_sessions_select_own ON user_sessions
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS user_sessions_revoke_own ON user_sessions;
CREATE POLICY user_sessions_revoke_own ON user_sessions
  FOR UPDATE USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- =============================================================================
-- Supabase Auth：新用户注册时自动创建 profile
-- =============================================================================

CREATE OR REPLACE FUNCTION public.handle_auth_user_created()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (
    id, email, display_name, phone_e164, phone_verified_at
  )
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(
      NEW.raw_user_meta_data->>'display_name',
      NULLIF(split_part(COALESCE(NEW.email, ''), '@', 1), ''),
      '用户' || right(COALESCE(NEW.phone, '0000'), 4)
    ),
    NEW.phone,
    NEW.phone_confirmed_at
  )
  ON CONFLICT (id) DO UPDATE SET
    phone_e164 = COALESCE(EXCLUDED.phone_e164, profiles.phone_e164),
    phone_verified_at = COALESCE(EXCLUDED.phone_verified_at, profiles.phone_verified_at),
    updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE PROCEDURE public.handle_auth_user_created();

-- Storage bucket 建议（在 Supabase Dashboard 或 CLI 创建）：
--   photos        — 地点照片（Pro+ 云备份）
--   posters       — 旅行海报导出
-- RLS 示例见 Supabase 文档 storage.objects 策略
