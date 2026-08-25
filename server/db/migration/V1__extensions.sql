-- =============================================================================
-- 旅行相册 · 数据库扩展（PostgreSQL 14+ / Supabase 兼容）
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "citext";

-- 可选：Supabase 已预装 uuid-ossp；本地若无则使用 gen_random_uuid()
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'uuid-ossp') THEN
    CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
  END IF;
EXCEPTION
  WHEN insufficient_privilege THEN
    RAISE NOTICE 'skip uuid-ossp: insufficient privilege (gen_random_uuid() still available via pgcrypto)';
END $$;
