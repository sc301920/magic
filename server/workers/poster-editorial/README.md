# AI 明信片 Worker（photo-abstract-editorial）

对接 [photo-abstract-editorial](https://github.com/ZzzLc0405/photo-abstract-editorial) 的构图规范：

`认领 job → 拉源图 → Seedream 5.0 Lite 生成抽象面板 → Sharp 与原片合成 → completed`

## 本地联调

Spring 需 `app.poster.embedded-worker=false`，再启动本 Worker：

```bash
cd server/workers/poster-editorial
npm install
# 在 .env 填写 ARK_API_KEY 后：
npm start
```

Key 来自 [火山方舟控制台](https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey)。未配置 Key 时任务会失败并提示，不会回退占位图。

## 环境变量

| 变量 | 说明 |
|------|------|
| `IMAGE_PROVIDER` | `seedream`（默认）或 `openai` |
| `ARK_API_KEY` | 火山方舟 Key（也可用 `VOLC_API_KEY`） |
| `ARK_BASE_URL` | 默认 `https://ark.cn-beijing.volces.com/api/v3` |
| `SEEDREAM_MODEL` | 默认 `doubao-seedream-5-0-260128`（Seedream 5.0 Lite） |
| `OPENAI_API_KEY` | 仅 `IMAGE_PROVIDER=openai` 时需要 |
| `MOCK` | `1` 时跳过生图，仅 Sharp 拼象牙面板 |
| `API_BASE` / `WORKER_KEY` | 对接 Spring |
| `LOCAL_UPLOAD_ROOT` | 与 `app.upload.photos-dir` 一致 |

方舟走国内直连；Clash 代理只用于 OpenAI。
