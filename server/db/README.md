# 旅行相册 · 数据库脚本

PostgreSQL 14+。**生产 / 云库结构变更由 Flyway 管理**（随 Spring Boot 启动自动迁移）。

## 目录

```text
server/db/
├── migration/           # ★ Flyway 正式迁移（打进 jar）
│   ├── V1__….sql … V15__….sql
│   └── R__reference_data.sql   # 可重复：套餐 / Feature Flags UPSERT
├── schema/              # 历史脚本（仅参考；新改动请写 migration/）
├── data/                # reference_data / seed_dev（seed 仅本地）
├── cloud/               # Supabase RLS（可选）
├── apply_local.sql      # 可选：psql 手工灌本地 PG（不含 Flyway 历史表）
└── apply_cloud.sql      # 可选：空库手工初始化（推荐改用 Flyway）
```

## Flyway（推荐）

依赖已在 `server/pom.xml`；配置见 `application.yml`：

| Profile | Flyway | Hibernate ddl-auto |
|---------|--------|--------------------|
| 默认 / prod（PostgreSQL） | **开启** | `validate` |
| `local`（H2） | 关闭 | `update` |

### 空库（新 RDS）

1. 配好 `SPRING_DATASOURCE_*`
2. 启动 API：`mvn spring-boot:run`（或部署 jar）
3. Flyway 自动执行 `V1`…`V15` + `R__reference_data`

### 已有库（以前手跑过 schema）

首次带 Flyway 启动即可：`baseline-on-migrate=true` + `baseline-version=0`，会建立 `flyway_schema_history` 并再跑一遍版本脚本（均为 `IF NOT EXISTS` / UPSERT，可重复）。

若你希望**跳过**历史版本、只跑新脚本，可临时设：

```text
SPRING_FLYWAY_BASELINE_VERSION=15
```

（表示「库已等价于 V15」，之后只应用 `V16+`。）

### 以后改表怎么做

1. 在 `server/db/migration/` **新增**文件，例如 `V16__add_xxx.sql`  
   - 不要改已发布的 `V1`…`Vn`（会 checksum 失败）
2. 用 `ADD COLUMN IF NOT EXISTS` / `CREATE TABLE IF NOT EXISTS` 等幂等写法
3. 提交并部署：启动时自动 migrate，**无需**再手跑 `apply_*.sql`
4. 发版顺序：**先部署能跑通迁移的 jar**（或先确认迁移成功），再依赖新列的业务代码

主数据变更：改 `R__reference_data.sql`（或新增 `R__xxx.sql`），Flyway 按校验和变化会重新执行。

本地演示数据仍用 `data/seed_dev.sql`（**不要**放进 Flyway）。

## 本地 PostgreSQL（可选手工）

```bash
createdb travel_album
cd server/db
psql -h localhost -U postgres -d travel_album -f apply_local.sql
```

更推荐：不跑 apply，直接用 Flyway 启动 Spring（同一套 `migration/`）。

## Supabase

若仍用 Dashboard SQL Editor：可按 `apply_cloud.sql` 合并执行，或改用指向 Supabase 的 JDBC + Flyway。  
`cloud/supabase_rls.sql` 依赖 `auth.users`，仅 Supabase 需要。

## 迁移约定（摘要）

- **唯一真相**：`db/migration/V*.sql`
- `schema/` 不再追加新文件；旧文档可保留对照
- 生产禁止 `ddl-auto: update`
- 生产不要执行 `seed_dev.sql`
