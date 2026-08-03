# 旅行相册 · 数据库脚本

PostgreSQL 14+（与 Supabase 云库兼容）。Spring Boot `apps/api` 通过 JDBC 直连，Flutter 客户端经 REST API 访问，不直连库。

## 目录结构

```text
apps/api/db/
├── apply_local.sql      # 本地：schema + 主数据 + 演示 seed
├── apply_cloud.sql      # 云端：schema + 主数据 + Supabase RLS
├── schema/
│   ├── 001_extensions.sql
│   ├── 002_core.sql           # 用户、旅行本、地点、照片、同步
│   ├── 003_subscription.sql   # 三档订阅 + 支付 + 权益视图
│   ├── 004_feature_flags.sql
│   ├── 005_triggers_views.sql
│   ├── 007_auth_password_oauth.sql
│   └── 008_sms_otp_security.sql # 频率限制、发送日志、人机验证审计
├── data/
│   ├── reference_data.sql     # 套餐 + Feature Flags（生产也要跑）
│   └── seed_dev.sql           # 演示用户/城市（仅 local）
└── cloud/
    └── supabase_rls.sql       # Row Level Security + auth 触发器
```

## 表与 App 功能映射

| 表 | 对应功能 |
|----|---------|
| `profiles` | 登录用户 / 个人页（`phone_e164` 为主标识） |
| `phone_otp_requests` | 短信 OTP（仅存 hash，5 分钟过期） |
| `sms_send_logs` | 每次发码审计（手机号、时间、成败、人机验证） |
| `user_sessions` | Refresh Token 会话 |
| `password_reset_tokens` | 找回密码中间凭证 |
| `oauth_identities` | Google 等第三方绑定 |
| `travel_albums` | 旅行本（PRD Trip） |
| `locations` | 已访城市 + 愿望清单（`status` 区分） |
| `location_photos` | 宝丽来照片（Storage 路径） |
| `location_companions` | 城市详情 · 同行人 |
| `travel_posters` | 旅行海报生成记录 |
| `user_subscriptions` | 三档订阅状态 |
| `subscription_plans` | Free / Pro / Explorer 权益 |
| `feature_flags` | 功能开关（ADR-004） |
| `user_devices` / `sync_logs` | 云同步 |
| `user_entitlements` (view) | API `GET /v1/me/subscription` |
| `user_travel_stats` (view) | 个人页统计 |

## 手机号 + 验证码登录

**推荐流程（Spring Boot）：**

1. **验证码 Tab**：`POST /v1/auth/sms/send` → `POST /v1/auth/sms/verify` → 新用户 `POST /v1/auth/register/complete`（昵称 + 可选密码）
2. **密码 Tab**：`POST /v1/auth/password/login`（无密码返回 401 + 提示切验证码）
3. **忘记密码**：发码 `purpose=reset_password` → `POST /v1/auth/password/reset/verify` → `POST /v1/auth/password/reset/confirm`（吊销除当前设备外 `user_sessions`）
4. **Google**：`POST /v1/auth/oauth/google` → 写入 `oauth_identities`
5. 客户端后续请求带 `Authorization: Bearer <accessToken>`

**约束：**

- 手机号存 E.164（如 `+8613800138000`），API 入参为 `13800138000` + `countryCode=+86`
- **60s 冷却**：同一号码距上次成功发码 < 60s 拒绝（`cooldown_active`）
- **单日 5 次**：自然日（Asia/Shanghai）成功发码 ≥ 5 次拒绝（`daily_limit_exceeded`）
- **5 分钟过期**：`phone_otp_requests.expires_at = created_at + 300s`；验码时过期返回 `otp_expired`
- **人机验证**：`POST /v1/auth/sms/send` 必传 `captchaToken`（阿里云验证码 2.0）
- **审计日志**：每次发码写入 `sms_send_logs`（成功/失败均记录）
- 发码前可调用 SQL 函数 `can_send_sms_otp(phone)` 或查视图 `phone_otp_rate_limit`

**Supabase 可选路径：** Dashboard 开启 Phone Auth，客户端 `signInWithOtp({ phone })`；`handle_auth_user_created` 触发器会把 `auth.users.phone` 同步到 `profiles`。

## 本地 PostgreSQL

```bash
# 1. 创建数据库
createdb travel_album

# 2. 执行（必须在 db 目录下，以便 \ir 相对路径生效）
cd apps/api/db
psql -h localhost -U postgres -d travel_album -f apply_local.sql
```

Docker 示例：

```bash
docker run -d --name travel-album-pg \
  -e POSTGRES_PASSWORD=postgres \
  -e POSTGRES_DB=travel_album \
  -p 5432:5432 postgres:16

cd apps/api/db
psql "postgresql://postgres:postgres@localhost:5432/travel_album" -f apply_local.sql
```

Spring Boot `application.yml` 示例：

```yaml
spring:
  datasource:
    url: jdbc:postgresql://localhost:5432/travel_album
    username: postgres
    password: postgres
```

## Supabase 云数据库

1. 在 Supabase Dashboard → SQL Editor 中，将 `apply_cloud.sql` 及各 `\ir` 引用的文件内容**按顺序合并执行**；或克隆仓库后在本地用 `psql "$DATABASE_URL" -f apply_cloud.sql`（工作目录为 `apps/api/db`）。
2. 在 Storage 中创建 bucket：`photos`、`posters`。
3. 将 `DATABASE_URL` 填入 CI / `application-prod.yml`。

> **注意**：`cloud/supabase_rls.sql` 依赖 `auth.users`，仅适用于 Supabase；本地纯 PostgreSQL 请用 `apply_local.sql`（跳过 RLS）。

## 常用查询

```sql
-- 当前用户权益
SELECT * FROM user_entitlements WHERE user_id = '...';

-- 个人页统计
SELECT * FROM user_travel_stats WHERE user_id = '...';

-- 地图已访 + 愿望清单
SELECT name, latitude, longitude, status
FROM locations
WHERE user_id = '...' AND deleted_at IS NULL
ORDER BY sort_order;
```

## 迁移约定

- 新增表/字段：在 `schema/` 追加 `00N_*.sql`，并更新 `apply_*.sql` 的 `\ir` 列表。
- 主数据变更：修改 `data/reference_data.sql`（保持 UPSERT 可重复执行）。
- 生产环境**不要**执行 `data/seed_dev.sql`。
