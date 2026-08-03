-- =============================================================================
-- 本地 PostgreSQL 一键初始化
-- 用法（在 apps/api/db 目录下）：
--   psql -h localhost -U postgres -d travel_album -f apply_local.sql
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

\echo '>>> [8/9] sms otp security'
\ir schema/008_sms_otp_security.sql

\echo '>>> [9/11] content moderation + account deletion'
\ir schema/009_content_moderation.sql
\ir schema/010_account_deletion.sql

\echo '>>> [10/11] reference data + dev seed'
\ir data/reference_data.sql
\ir data/seed_dev.sql

\echo '>>> local database ready'
