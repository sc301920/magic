-- UGC 内容审核字段（图片 + 地点文本）
ALTER TABLE location_photos
  ADD COLUMN IF NOT EXISTS moderation_status VARCHAR(16) NOT NULL DEFAULT 'PENDING',
  ADD COLUMN IF NOT EXISTS moderation_reason VARCHAR(255);

ALTER TABLE locations
  ADD COLUMN IF NOT EXISTS moderation_status VARCHAR(16) NOT NULL DEFAULT 'PASS',
  ADD COLUMN IF NOT EXISTS moderation_reason VARCHAR(255);

COMMENT ON COLUMN location_photos.moderation_status IS 'PASS | PENDING | BLOCK';
COMMENT ON COLUMN location_photos.moderation_risk_level IS 'none | low | medium | high';
COMMENT ON COLUMN locations.moderation_status IS 'thought/companions 文本审核结果';

ALTER TABLE location_photos
  ADD COLUMN IF NOT EXISTS moderation_risk_level VARCHAR(16);
