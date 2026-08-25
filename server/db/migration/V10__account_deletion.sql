-- 账号注销冷静期
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS pending_deletion_at TIMESTAMPTZ;

COMMENT ON COLUMN profiles.pending_deletion_at IS '注销冷静期截止时间；非空表示账号待删除';

CREATE INDEX IF NOT EXISTS idx_profiles_pending_deletion
  ON profiles(pending_deletion_at)
  WHERE pending_deletion_at IS NOT NULL;
