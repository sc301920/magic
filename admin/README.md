# 自游记管理后台

React + Ant Design + React Router 独立前端，对接 Spring Boot `/v1/admin/**`。

## 技术栈

- Vite 6
- React 18 + TypeScript
- Ant Design 5
- React Router 6
- Axios

## 启动

先启动后端（默认 `http://127.0.0.1:8080`），再：

```bash
cd admin
npm install
npm run dev
```

浏览器打开：http://127.0.0.1:5173

本地管理员：`10000000000` / `Admin@123456`

## 路由

| 路径 | 页面 |
|------|------|
| `/login` | 登录 |
| `/users` | 用户管理 |
| `/orders` | 用户订单 |
| `/help` | 帮助列表 |
| `/feedbacks` | 反馈列表 |
| `/plans` | 订阅套餐 |
| `/photos` | 照片审核 |
| `/travels` | 旅行记录 |

开发环境通过 Vite 代理把 `/v1` 转发到后端 8080。
