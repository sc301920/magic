-- =============================================================================
-- 云 PostgreSQL 手工初始化（可选；推荐改用 Flyway 随应用启动）
-- 用法：
--   cd server/db && psql "$DATABASE_URL" -f apply_cloud.sql
-- =============================================================================

\echo '>>> Flyway 等价脚本（手工）'
\ir migration/V1__extensions.sql
\ir migration/V2__core.sql
\ir migration/V3__subscription.sql
\ir migration/V4__feature_flags.sql
\ir migration/V5__triggers_views.sql
\ir migration/V6__auth_phone.sql
\ir migration/V7__auth_password_oauth.sql
\ir migration/V8__sms_otp_security.sql
\ir migration/V9__content_moderation.sql
\ir migration/V10__account_deletion.sql
\ir migration/V11__ai_postcard_poster.sql
\ir migration/V12__user_feedbacks.sql
\ir migration/V13__admin_and_help.sql
\ir migration/V14__feedback_messages.sql
\ir migration/V15__jpa_parity_tables.sql
\ir migration/R__reference_data.sql

\echo '>>> supabase RLS + auth trigger（仅 Supabase）'
\ir cloud/supabase_rls.sql

\echo '>>> cloud database ready（注意：手工执行不会写入 flyway_schema_history）'
