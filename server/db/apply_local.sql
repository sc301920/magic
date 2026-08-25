-- =============================================================================
-- 本地 PostgreSQL 手工初始化（可选；推荐 Flyway + spring-boot）
-- 用法：
--   cd server/db && psql -h localhost -U postgres -d travel_album -f apply_local.sql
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

\echo '>>> dev seed'
\ir data/seed_dev.sql

\echo '>>> local database ready'
