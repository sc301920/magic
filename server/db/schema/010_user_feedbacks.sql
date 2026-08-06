-- 用户意见反馈
CREATE TABLE IF NOT EXISTS user_feedbacks (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES profiles(id),
  content VARCHAR(1000) NOT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'OPEN',
  reply VARCHAR(2000),
  replied_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_user_feedbacks_user_created
  ON user_feedbacks (user_id, created_at DESC);

COMMENT ON COLUMN user_feedbacks.status IS 'OPEN | REPLIED | CLOSED';
