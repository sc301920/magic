# 自游记

自游记 Flutter 项目（内部工程名 `globe_app`）。

## Windows 运行说明

Windows 桌面端已验证可编译运行，但 **工程路径必须是纯英文/数字/下划线**。  
如果路径包含中文或不可见特殊字符，Flutter 在 Windows 构建阶段可能报错（如无法读取 `app.dill`）。

### 推荐目录

- `G:\globe_app_win`

### 运行步骤

```powershell
flutter clean
flutter pub get
flutter run -d windows
```

### Windows 高德地图（WebView）

Windows 无高德原生 SDK，通过 **WebView2 + 高德 JS API 2.0** 加载合规底图。需在高德控制台单独申请 **Web 端 Key** 与安全密钥。

1. 复制配置模板并填入 Key：

```powershell
copy config\amap.local.properties.example config\amap.local.properties
# 编辑 config\amap.local.properties，填入 AMAP_WEB_KEY 与 AMAP_WEB_SECURITY_CODE
```

2. 运行（无需每次传 `--dart-define`）：

```powershell
flutter run -d windows
```

`config/amap.local.properties` 已加入 `.gitignore`，请勿提交。CI / 发布仍可用 `--dart-define=AMAP_WEB_KEY=...` 覆盖本地配置。

移动端（iOS / Android）打包时工程目录里的 properties **不会**进包，请在 CI 注入：

```bash
flutter build ipa --release \
  --dart-define=AMAP_WEB_KEY=$AMAP_WEB_KEY \
  --dart-define=AMAP_WEB_SECURITY_CODE=$AMAP_WEB_SECURITY_CODE

# 或使用本地文件（勿提交）：
# cp config/amap.defines.json.example config/amap.defines.json
flutter build apk --release --dart-define-from-file=config/amap.defines.json
```

左下角角标显示 **「高德地图（WebView）」** 表示已走高德 JS API 通道。系统需安装 [WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/)。

### 对接本地 API（登录联调）

1. 启动后端（H2 本地库）：

```powershell
cd ..\api
.\scripts\setup-dev-env.ps1
mvn -s G:\MAYUN\globeApp\tools\maven\conf\settings-globe.xml spring-boot:run "-Dspring-boot.run.profiles=local,dev"
```

2. 启动 Flutter 并指定 API 地址（默认 `http://127.0.0.1:8080`）：

```powershell
flutter pub get
flutter run -d windows --dart-define=API_URL=http://127.0.0.1:8080
```

若曾只热重载、未完整重启，登录态插件可能未加载，注册完成会报错——请 **停止应用后重新 `flutter run`**。

3. 登录流程：滑块验证 → 发码 → 在 **API 终端日志** 查看 `[DEV SMS] ... code=xxxxxx` → 输入 6 位验证码。

4. 密码登录需账号已设置密码（注册完成页可选设置，或使用已执行 `seed_dev.sql` 的演示号）。

### 已验证

在纯英文路径下可成功执行：

```powershell
flutter build windows
```

产物路径：

- `build\windows\x64\runner\Release\globe_app.exe`
