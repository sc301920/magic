-- =============================================================================
-- 通用触发器：updated_at 自动维护
-- =============================================================================

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
DECLARE
  t RECORD;
BEGIN
  FOR t IN
    SELECT unnest(ARRAY[
      'profiles',
      'user_settings',
      'travel_albums',
      'locations',
      'user_devices',
      'user_subscriptions',
      'subscription_plans'
    ]) AS tbl
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_updated_at ON %I', t.tbl, t.tbl);
    EXECUTE format(
      'CREATE TRIGGER trg_%I_updated_at BEFORE UPDATE ON %I
       FOR EACH ROW EXECUTE PROCEDURE set_updated_at()',
      t.tbl, t.tbl
    );
  END LOOP;
END $$;

-- 每地点仅一张封面
CREATE OR REPLACE FUNCTION enforce_single_cover_photo()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.is_cover THEN
    UPDATE location_photos
    SET is_cover = FALSE
    WHERE location_id = NEW.location_id
      AND id <> NEW.id
      AND deleted_at IS NULL;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_location_photos_single_cover ON location_photos;
CREATE TRIGGER trg_location_photos_single_cover
  BEFORE INSERT OR UPDATE OF is_cover ON location_photos
  FOR EACH ROW
  WHEN (NEW.is_cover)
  EXECUTE PROCEDURE enforce_single_cover_photo();

-- 新用户默认 settings + free 订阅占位（可选，由 API 层替代亦可）
CREATE OR REPLACE FUNCTION handle_new_profile()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO user_settings (user_id) VALUES (NEW.id)
  ON CONFLICT (user_id) DO NOTHING;

  INSERT INTO user_subscriptions (user_id, tier, status, billing_cycle)
  VALUES (NEW.id, 'free', 'active', 'yearly')
  ON CONFLICT (user_id) DO NOTHING;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_profiles_after_insert ON profiles;
CREATE TRIGGER trg_profiles_after_insert
  AFTER INSERT ON profiles
  FOR EACH ROW
  EXECUTE PROCEDURE handle_new_profile();

-- 统计辅助：用户旅行概览（个人页 cityCount / photoTotal / albumCount）
CREATE OR REPLACE VIEW user_travel_stats AS
SELECT
  p.id AS user_id,
  COUNT(DISTINCT ta.id) FILTER (WHERE ta.deleted_at IS NULL) AS album_count,
  COUNT(DISTINCT l.id) FILTER (WHERE l.deleted_at IS NULL AND l.status = 'visited') AS city_count,
  COUNT(lp.id) FILTER (WHERE lp.deleted_at IS NULL) AS photo_count,
  COUNT(DISTINCT l.id) FILTER (WHERE l.deleted_at IS NULL AND l.status = 'wishlist') AS wishlist_count
FROM profiles p
LEFT JOIN travel_albums ta ON ta.user_id = p.id
LEFT JOIN locations l ON l.user_id = p.id
LEFT JOIN location_photos lp ON lp.user_id = p.id
GROUP BY p.id;

COMMENT ON VIEW user_travel_stats IS 'MyProfilePage 统计卡片数据源';
