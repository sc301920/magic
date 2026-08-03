-- =============================================================================
-- 核心表：用户、旅行本、地点、照片、同行人
-- 映射：HomeMapPage 已访/愿望清单、CityDetailPage 详情、MyProfilePage 统计
-- =============================================================================

-- 用户资料
-- Supabase：id 与 auth.users.id 一致，由注册触发器或 API 写入
-- 本地 Spring Boot：JWT sub / 自建 users 表 UUID 写入此表
CREATE TABLE IF NOT EXISTS profiles (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email           CITEXT UNIQUE,
  display_name    VARCHAR(100),
  avatar_url      TEXT,
  locale          VARCHAR(10) NOT NULL DEFAULT 'zh-CN',
  is_guest        BOOLEAN NOT NULL DEFAULT FALSE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE profiles IS '用户资料；云环境 id 对齐 Supabase auth.users';
COMMENT ON COLUMN profiles.is_guest IS '游客模式（仅本地、未登录云同步）';

-- 用户偏好（地图轨迹显示等）
CREATE TABLE IF NOT EXISTS user_settings (
  user_id         UUID PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  show_route      BOOLEAN NOT NULL DEFAULT TRUE,
  map_style       VARCHAR(30) NOT NULL DEFAULT 'default',
  recommend_filter VARCHAR(20) NOT NULL DEFAULT 'all'
    CHECK (recommend_filter IN ('all', 'nearby', 'coastal')),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

COMMENT ON TABLE user_settings IS '用户级 UI/地图偏好';

-- 旅行本（PRD Trip；个人页「旅行本」统计）
CREATE TABLE IF NOT EXISTS travel_albums (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  name            VARCHAR(30) NOT NULL,
  description     VARCHAR(200),
  cover_photo_id  UUID,
  color_hex       CHAR(7) NOT NULL DEFAULT '#C83030',
  sort_order      INT NOT NULL DEFAULT 0,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at      TIMESTAMPTZ,
  CONSTRAINT travel_albums_color_hex_chk CHECK (color_hex ~ '^#[0-9A-Fa-f]{6}$')
);

COMMENT ON TABLE travel_albums IS '旅行本/行程分组；Free 档默认最多 3 本（应用层校验）';
CREATE INDEX IF NOT EXISTS idx_travel_albums_user_id ON travel_albums(user_id) WHERE deleted_at IS NULL;

-- 地点 / 城市记忆
-- status: visited=已访（地图图钉+轨迹） wishlist=愿望清单 planned=计划中
CREATE TABLE IF NOT EXISTS locations (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id           UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  album_id          UUID REFERENCES travel_albums(id) ON DELETE SET NULL,
  name              VARCHAR(50) NOT NULL,
  latitude          DOUBLE PRECISION NOT NULL,
  longitude         DOUBLE PRECISION NOT NULL,
  adcode_prefix     VARCHAR(12),
  country_code      CHAR(2) NOT NULL DEFAULT 'CN',
  visit_start_date  DATE,
  visit_end_date    DATE,
  notes             VARCHAR(500),
  thought           TEXT,
  status            VARCHAR(20) NOT NULL DEFAULT 'visited'
    CHECK (status IN ('visited', 'wishlist', 'planned')),
  sort_order        INT NOT NULL DEFAULT 0,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at        TIMESTAMPTZ,
  CONSTRAINT locations_lat_chk CHECK (latitude BETWEEN -90 AND 90),
  CONSTRAINT locations_lng_chk CHECK (longitude BETWEEN -180 AND 180),
  CONSTRAINT locations_date_range_chk CHECK (
    visit_start_date IS NULL
    OR visit_end_date IS NULL
    OR visit_end_date >= visit_start_date
  )
);

COMMENT ON TABLE locations IS '地图地点：已访城市、愿望清单、计划目的地';
COMMENT ON COLUMN locations.adcode_prefix IS '中国区划 adcode 前缀，对应 HomeMapPage 省/市聚焦';
COMMENT ON COLUMN locations.thought IS 'CityDetailPage 旅行感想';
CREATE INDEX IF NOT EXISTS idx_locations_user_status ON locations(user_id, status) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_locations_album_id ON locations(album_id) WHERE deleted_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_locations_geo ON locations(user_id, latitude, longitude) WHERE deleted_at IS NULL;

-- 同行人（CityDetailPage）
CREATE TABLE IF NOT EXISTS location_companions (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  location_id     UUID NOT NULL REFERENCES locations(id) ON DELETE CASCADE,
  name            VARCHAR(50) NOT NULL,
  sort_order      INT NOT NULL DEFAULT 0,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_location_companions_location_id ON location_companions(location_id);

-- 地点照片（宝丽来卡片；文件存 Supabase Storage / 对象存储）
CREATE TABLE IF NOT EXISTS location_photos (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  location_id     UUID NOT NULL REFERENCES locations(id) ON DELETE CASCADE,
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  storage_bucket  VARCHAR(100) NOT NULL DEFAULT 'photos',
  storage_path    TEXT NOT NULL,
  mime_type       VARCHAR(50),
  file_size_bytes INT,
  width           INT,
  height          INT,
  sort_order      INT NOT NULL DEFAULT 0,
  is_cover        BOOLEAN NOT NULL DEFAULT FALSE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at      TIMESTAMPTZ,
  CONSTRAINT location_photos_file_size_chk CHECK (
    file_size_bytes IS NULL OR file_size_bytes > 0
  )
);

COMMENT ON TABLE location_photos IS '地点照片元数据；每地点张数上限由订阅档位决定';
CREATE INDEX IF NOT EXISTS idx_location_photos_location_id ON location_photos(location_id, sort_order)
  WHERE deleted_at IS NULL;

-- 旅行本封面外键（需在 location_photos 之后）
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'travel_albums_cover_photo_id_fkey'
  ) THEN
    ALTER TABLE travel_albums
      ADD CONSTRAINT travel_albums_cover_photo_id_fkey
      FOREIGN KEY (cover_photo_id) REFERENCES location_photos(id) ON DELETE SET NULL;
  END IF;
END $$;

-- 旅行海报（TravelPosterPage 生成记录）
CREATE TABLE IF NOT EXISTS travel_posters (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  album_id        UUID REFERENCES travel_albums(id) ON DELETE SET NULL,
  location_id     UUID REFERENCES locations(id) ON DELETE SET NULL,
  template_key    VARCHAR(50) NOT NULL,
  storage_path    TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_travel_posters_user_id ON travel_posters(user_id, created_at DESC);

-- 热门推荐「已浏览」状态（HomeMapPage _viewedRecommendedCityNames）
CREATE TABLE IF NOT EXISTS user_recommendation_states (
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  city_name       VARCHAR(50) NOT NULL,
  viewed_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, city_name)
);

-- 云同步 · 设备与日志（GuestSyncBanner / 账号同步 v1.1）
CREATE TABLE IF NOT EXISTS user_devices (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  device_id       VARCHAR(255) NOT NULL,
  platform        VARCHAR(20) NOT NULL
    CHECK (platform IN ('ios', 'android', 'web', 'windows', 'macos', 'linux')),
  app_version     VARCHAR(20),
  last_sync_at    TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, device_id)
);

CREATE TABLE IF NOT EXISTS sync_logs (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  device_id       UUID REFERENCES user_devices(id) ON DELETE SET NULL,
  direction       VARCHAR(10) NOT NULL CHECK (direction IN ('push', 'pull', 'full')),
  status          VARCHAR(20) NOT NULL CHECK (status IN ('started', 'completed', 'failed')),
  records_pushed  INT NOT NULL DEFAULT 0,
  records_pulled  INT NOT NULL DEFAULT 0,
  error_message   TEXT,
  started_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  completed_at    TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_sync_logs_user_id ON sync_logs(user_id, started_at DESC);

-- 软删除审计（PRD：删除确认 + 撤销窗口）
CREATE TABLE IF NOT EXISTS deletion_audit (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id         UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  entity_type     VARCHAR(30) NOT NULL
    CHECK (entity_type IN ('location', 'location_photo', 'travel_album')),
  entity_id       UUID NOT NULL,
  payload         JSONB,
  deleted_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  restored_at     TIMESTAMPTZ,
  expires_at      TIMESTAMPTZ NOT NULL DEFAULT (now() + INTERVAL '3 seconds')
);

COMMENT ON TABLE deletion_audit IS '3 秒撤销窗口内的删除快照';
