-- 反馈多轮会话消息
CREATE TABLE IF NOT EXISTS feedback_messages (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  feedback_id UUID NOT NULL REFERENCES user_feedbacks(id) ON DELETE CASCADE,
  sender      VARCHAR(16) NOT NULL,
  content     VARCHAR(2000) NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_feedback_messages_feedback_id
  ON feedback_messages(feedback_id, created_at);
