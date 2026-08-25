# Travel Album API（Spring Boot）

基于 `packages/api-spec/openapi.json` 实现的 Java 后端，对接 Flutter 客户端的登录、订阅能力。

## Java 版本（重要）

本项目使用 **Spring Boot 3.2**，最低要求 **JDK 17**。  
**JDK 8 / 11 无法编译或运行**（不是改 `JAVA_HOME` 就能兼容的问题）。

| 你当前的情况 | 说明 |
|-------------|------|
| `JAVA_HOME=D:\jdk8` | 版本过低，需安装 JDK 17 |
| PATH 里有 `D:\jdk11` 且报 `jvm.cfg` 错误 | 该 JDK 安装已损坏，应从 PATH 中移除 |

### Windows：安装 JDK 17（推荐 Temurin）

```powershell
# 任选其一
winget install EclipseAdoptium.Temurin.17.JDK
# 或从 https://adoptium.net/ 下载 17 LTS，解压/安装到 D:\jdk17
```

安装后**仅在本终端**切换（不污染全局也可）：

```powershell
$env:JAVA_HOME = "D:\jdk17"   # 按实际安装路径修改
$env:Path = "$env:JAVA_HOME\bin;" + ($env:Path -split ';' | Where-Object { $_ -notmatch 'jdk8|jdk11' }) -join ';'
java -version    # 应显示 17.x
cd g:\MAYUN\globeApp\apps\api
mvn -q test compile
```

本项目已安装 **Temurin 17**（路径见下），并附带便携 Maven + 阿里云镜像。

```powershell
# 推荐：一键配置当前终端
.\scripts\setup-dev-env.ps1
mvn -s G:\MAYUN\globeApp\tools\maven\conf\settings-globe.xml spring-boot:run "-Dspring-boot.run.profiles=dev"
```

仅切换 JDK：

```powershell
.\scripts\use-jdk17.ps1
```

**已安装路径：** `C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot`  
**用户级 `JAVA_HOME`：** 已写入，新开终端后生效。
## 技术栈

- Java 17 + Spring Boot 3.2
- Spring Security + JWT（Access）/ 数据库会话（Refresh）
- Spring Data JPA + PostgreSQL
- springdoc-openapi（Swagger UI）

## 已实现接口

| 方法 | 路径 | 说明 |
|------|------|------|
| POST | `/v1/auth/sms/send` | 发送验证码（60s 冷却、日限 5 次） |
| POST | `/v1/auth/sms/verify` | 验证码登录/注册 |
| POST | `/v1/auth/password/login` | 密码登录 |
| POST | `/v1/auth/register/complete` | 完善资料（需 Bearer） |
| POST | `/v1/auth/password/reset/verify` | 找回密码 · 验码 |
| POST | `/v1/auth/password/reset/confirm` | 找回密码 · 设新密码 |
| POST | `/v1/auth/oauth/google` | Google 登录（dev 可用 `dev-google-token`） |
| POST | `/v1/auth/token/refresh` | 刷新 Token |
| POST | `/v1/auth/logout` | 退出（需 Bearer） |
| GET | `/v1/me` | 当前用户 |
| GET | `/v1/subscription/plans` | 套餐列表 |
| GET | `/v1/me/subscription` | 我的订阅 |
| POST | `/v1/subscription/subscribe` | 订阅/试用 |
| POST | `/v1/subscription/restore` | 恢复购买 |
| GET | `/v1/me/stats` | 个人统计（城市/照片/愿望/相册） |
| GET | `/v1/locations?status=` | 地图地点列表 |
| POST | `/v1/locations` | 新增地点 |
| GET | `/v1/locations/{id}` | 城市详情 |
| PATCH | `/v1/locations/{id}` | 更新感想/日期/同行人等 |
| DELETE | `/v1/locations/{id}` | 软删除地点 |
| GET | `/v1/locations/{id}/photos` | 地点照片列表 |
| POST | `/v1/locations/{id}/photos` | 上传照片（multipart `file`） |
| DELETE | `/v1/locations/{locationId}/photos/{photoId}` | 删除照片 |
| GET | `/v1/files/photos/{photoId}` | 下载照片（需 Bearer） |

## 本地启动

### 1. 初始化数据库

```bash
createdb travel_album
cd apps/api/db
psql -h localhost -U postgres -d travel_album -f apply_local.sql
```

### 2. 配置环境变量（可选）

```bash
export JWT_SECRET=your-256-bit-secret-key-for-local-dev-only!!
export SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5432/travel_album
export SPRING_DATASOURCE_USERNAME=postgres
export SPRING_DATASOURCE_PASSWORD=postgres
```

### 3. 启动服务

```powershell
cd apps\api
.\scripts\use-jdk17.ps1   # 若系统仍是 JDK 8
mvn spring-boot:run "-Dspring-boot.run.profiles=dev"
```

- API：`http://localhost:8080`
- Swagger：`http://localhost:8080/swagger-ui.html`

## 开发模式说明

- **人机验证**：本地 `captchaToken` 以 `dev-captcha-` 开头即可通过；生产设置 `CAPTCHA_PROVIDER=aliyun` 并配置 `CAPTCHA_PREFIX` / `CAPTCHA_SCENE_ID`（见 `config/captcha-sms.example.env`）。客户端拉取 `GET /v1/auth/captcha/config` 后用 WebView 打开阿里云验证码 2.0。
- **短信**：`SMS_PROVIDER=noop` 时本地生成码并写日志；生产用 `pnvs`（号码认证·短信认证：`SendSmsVerifyCode` + `CheckSmsVerifyCode`，个人可用系统赠送签名/模板，**不要**用传统短信服务 Dysmsapi）。
- **演示账号**：seed 中 `13800138000` / 密码 `Travel123`（需先执行 `seed_dev.sql`）。

## 导出 OpenAPI

服务启动后：

```bash
cd apps/api
mvn verify -DskipTests
# 或 curl http://localhost:8080/v3/api-docs > ../../packages/api-spec/openapi.json
```

## 目录结构

```text
apps/api/
├── pom.xml
├── db/                    # PostgreSQL 脚本（已有）
└── src/main/java/com/travelalbum/
    ├── api/controller/    # REST 层
    ├── api/dto/           # 请求/响应 DTO
    ├── config/            # Security、配置
    ├── domain/entity/     # JPA 实体
    ├── domain/repository/
    ├── security/          # JWT
    └── service/           # 业务逻辑
```

## 数据库迁移（Flyway）

生产 / PostgreSQL：启动时自动执行 `server/db/migration/V*.sql`（见 `db/README.md`）。  
本地 H2（`local` profile）关闭 Flyway，仍用 `ddl-auto: update`。

## 后续扩展

- 地图/旅行本/地点 CRUD（`002_core.sql` 已有表结构）
- Google ID Token 正式校验
- 微信/Apple 支付回调与 `subscription_payments` 对账

## AI 明信片海报

基于 [photo-abstract-editorial](https://github.com/ZzzLc0405/photo-abstract-editorial) 构图规范。

| 接口 | 说明 |
|------|------|
| `GET /v1/poster/quota` | 套餐剩余 + 加购余额 |
| `POST /v1/poster/uploads` | 源图上传（本地联调） |
| `POST /v1/poster/jobs` | 创建任务并扣次 |
| `GET /v1/poster/jobs/{id}` | 轮询状态 |
| `GET /v1/poster/jobs/{id}/result` | 下载成品 |
| `POST /v1/poster/credits/purchase` | 演示加购（10 张/包） |

本地默认 `app.poster.embedded-worker=true`（Java 合成占位）。  
正式链路关闭嵌入式 worker，启动 `workers/poster-editorial`（Seedream 5.0 Lite + Sharp）。


配额：Free 1 张（终身） / Pro 20/月 / Max 100/月 / 加购 10 张/包。
