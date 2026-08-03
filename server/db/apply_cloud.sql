-- =============================================================================
-- Supabase / 云 PostgreSQL 初始化（不含 dev 演示数据）
-- 用法：
--   Supabase SQL Editor 粘贴执行，或
--   psql "$DATABASE_URL" -f apply_cloud.sql
-- =============================================================================

\echo '>>> [1/9] extensions'
\ir schema/001_extensions.sql

\echo '>>> [2/9] core tables'
\ir schema/002_core.sql

\echo '>>> [3/9] subscription'
\ir schema/003_subscription.sql

\echo '>>> [4/9] feature flags'
\ir schema/004_feature_flags.sql

\echo '>>> [5/9] triggers & views'
\ir schema/005_triggers_views.sql

\echo '>>> [6/9] phone auth + password/oauth'
\ir schema/006_auth_phone.sql
\ir schema/007_auth_password_oauth.sql

\echo '>>> [7/9] sms otp security'
\ir schema/008_sms_otp_security.sql

\echo '>>> [8/9] content moderation + account deletion'
\ir schema/009_content_moderation.sql
\ir schema/010_account_deletion.sql

\echo '>>> [9/9] reference data'
\ir data/reference_data.sql

\echo '>>> [9/9] supabase RLS + auth trigger'
\ir cloud/supabase_rls.sql

\echo '>>> cloud database ready'
