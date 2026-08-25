# 本机 → 阿里云 Windows ECS 发布（比 GitHub Actions 跨境 SCP 快很多）
#
# 用法（在仓库根目录或任意目录）：
#   .\server\scripts\local-deploy-ecs.ps1
#   .\server\scripts\local-deploy-ecs.ps1 -SkipBuild
#   .\server\scripts\local-deploy-ecs.ps1 -HostIp 1.2.3.4 -User Administrator
#
# 也可用环境变量（与 Actions Secrets 同名）：
#   ECS_HOST / ECS_USERNAME / ECS_SSH_PORT / ECS_DEPLOY_DIR / ECS_SERVICE_NAME

param(
  [string]$HostIp = $(if ($env:ECS_HOST) { $env:ECS_HOST } else { '' }),
  [string]$User = $(if ($env:ECS_USERNAME) { $env:ECS_USERNAME } else { 'Administrator' }),
  [int]$Port = $(if ($env:ECS_SSH_PORT) { [int]$env:ECS_SSH_PORT } else { 22 }),
  [string]$DeployDir = $(if ($env:ECS_DEPLOY_DIR) { $env:ECS_DEPLOY_DIR } else { 'C:/travel-album' }),
  [string]$IdentityFile = '',
  [switch]$SkipBuild,
  [switch]$SkipTests
)

$ErrorActionPreference = 'Stop'

function Resolve-RepoRoot {
  $here = $PSScriptRoot
  if (Test-Path (Join-Path $here '..\..\server\pom.xml')) {
    return (Resolve-Path (Join-Path $here '..\..')).Path
  }
  if (Test-Path (Join-Path (Get-Location) 'server\pom.xml')) {
    return (Get-Location).Path
  }
  throw '请在仓库根目录运行，或从 server/scripts 调用本脚本。'
}

if (-not $HostIp) {
  throw '请传 -HostIp，或设置环境变量 ECS_HOST（ECS 公网 IP）。'
}

$repo = Resolve-RepoRoot
$serverDir = Join-Path $repo 'server'
$deployScript = Join-Path $serverDir 'scripts\ecs-deploy.ps1'
$dirWin = ($DeployDir -replace '\\', '/').TrimEnd('/')
$dirPs = $dirWin -replace '/', '\'

$sshBase = @('-p', "$Port", '-o', 'StrictHostKeyChecking=accept-new', '-o', 'ConnectTimeout=20')
$scpBase = @('-P', "$Port", '-o', 'StrictHostKeyChecking=accept-new', '-o', 'ConnectTimeout=20')
if ($IdentityFile) {
  if (-not (Test-Path $IdentityFile)) {
    throw "找不到私钥: $IdentityFile"
  }
  $sshBase = @('-i', $IdentityFile) + $sshBase
  $scpBase = @('-i', $IdentityFile) + $scpBase
}

$remote = "${User}@${HostIp}"

Write-Host "==> SSH probe $remote:$Port"
& ssh @sshBase $remote 'powershell.exe -NoProfile -Command "Write-Output ''ssh-ok''"'
if ($LASTEXITCODE -ne 0) {
  throw 'SSH 失败：检查本机已装 OpenSSH Client、ECS sshd、安全组 22、authorized_keys。'
}

if (-not $SkipBuild) {
  Write-Host '==> Maven package'
  Push-Location $serverDir
  try {
    if ($SkipTests) {
      & mvn -B -DskipTests package
    } else {
      & mvn -B test package
    }
    if ($LASTEXITCODE -ne 0) {
      throw 'Maven 打包失败'
    }
  } finally {
    Pop-Location
  }
}

$jar = Get-ChildItem -Path (Join-Path $serverDir 'target') -Filter 'travel-album-api-*.jar' |
  Where-Object { $_.Name -notmatch 'original|sources' } |
  Sort-Object LastWriteTime -Descending |
  Select-Object -First 1
if ($null -eq $jar) {
  throw '未找到 jar：请先打包或去掉 -SkipBuild'
}
Write-Host ("==> Jar: {0} ({1:N1} MB)" -f $jar.FullName, ($jar.Length / 1MB))

Write-Host "==> Ensure dir $dirWin"
& ssh @sshBase $remote "powershell.exe -NoProfile -Command `"New-Item -ItemType Directory -Force -Path '$dirWin' | Out-Null`""

Write-Host '==> Stop service before upload'
& ssh @sshBase $remote "powershell.exe -NoProfile -Command `"`$s=Get-Service -Name 'TravelAlbum' -ErrorAction SilentlyContinue; if (`$s -and `$s.Status -ne 'Stopped') { Stop-Service -Name 'TravelAlbum' -Force; `$s.WaitForStatus('Stopped','00:00:60') }; Write-Output 'service-stopped'`""

Write-Host "==> Upload jar → ${remote}:${dirWin}/app.jar.new"
& scp @scpBase $jar.FullName "${remote}:${dirWin}/app.jar.new"
if ($LASTEXITCODE -ne 0) {
  throw 'scp jar 失败'
}

Write-Host "==> Upload script → ${remote}:${dirWin}/ecs-deploy.ps1"
& scp @scpBase $deployScript "${remote}:${dirWin}/ecs-deploy.ps1"
if ($LASTEXITCODE -ne 0) {
  throw 'scp 脚本失败'
}

Write-Host '==> Swap jar + start service + health check'
& ssh @sshBase $remote "powershell.exe -NoProfile -ExecutionPolicy Bypass -File '${dirPs}\ecs-deploy.ps1'"
if ($LASTEXITCODE -ne 0) {
  throw '远端 ecs-deploy.ps1 失败'
}

Write-Host '==> Done'
