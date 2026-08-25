# Local deploy: build jar on this PC, scp to Windows ECS, restart service.
# Usage:
#   .\server\scripts\local-deploy-ecs.ps1 -HostIp 1.2.3.4
#   .\server\scripts\local-deploy-ecs.ps1 -SkipBuild
#
# Env: ECS_HOST ECS_USERNAME ECS_SSH_PORT ECS_DEPLOY_DIR ECS_SSH_KEY

param(
  [string]$HostIp = $(if ($env:ECS_HOST) { $env:ECS_HOST } else { '119.91.155.38' }),
  [string]$User = $(if ($env:ECS_USERNAME) { $env:ECS_USERNAME } else { 'Administrator' }),
  [int]$Port = $(if ($env:ECS_SSH_PORT) { [int]$env:ECS_SSH_PORT } else { 22 }),
  [string]$DeployDir = $(if ($env:ECS_DEPLOY_DIR) { $env:ECS_DEPLOY_DIR } else { 'C:/travel-album' }),
  [string]$ServiceName = $(if ($env:ECS_SERVICE_NAME) { $env:ECS_SERVICE_NAME } else { 'TravelAlbum' }),
  [string]$IdentityFile = $(if ($env:ECS_SSH_KEY) { $env:ECS_SSH_KEY } else { '' }),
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
  throw 'Run from repo root, or call this script under server/scripts.'
}

function Resolve-IdentityFile([string]$path) {
  if ($path -and (Test-Path -LiteralPath $path)) {
    return (Resolve-Path -LiteralPath $path).Path
  }
  $candidates = @(
    (Join-Path $env:USERPROFILE '.ssh\ecs_deploy'),
    (Join-Path $env:USERPROFILE '.ssh\id_ed25519'),
    (Join-Path $env:USERPROFILE '.ssh\id_rsa')
  )
  foreach ($c in $candidates) {
    if (Test-Path -LiteralPath $c) {
      return (Resolve-Path -LiteralPath $c).Path
    }
  }
  return ''
}

function Initialize-JavaAndMaven {
  $jdkCandidates = @(
    $env:JAVA_HOME_17,
    'D:\JavaHome',
    'D:\jdk17',
    'C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot',
    'C:\Program Files\Eclipse Adoptium\jdk-17*',
    'C:\Program Files\Microsoft\jdk-17*',
    'C:\Program Files\Java\jdk-17*'
  )
  $jdk = $null
  foreach ($c in $jdkCandidates) {
    if (-not $c) { continue }
    $resolved = Get-Item $c -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($resolved -and (Test-Path (Join-Path $resolved.FullName 'bin\java.exe'))) {
      $jdk = $resolved.FullName
      break
    }
  }
  if (-not $jdk) {
    throw 'JDK 17 not found. Install Temurin 17 or set JAVA_HOME_17.'
  }
  $env:JAVA_HOME = $jdk

  $mvnCandidates = [System.Collections.Generic.List[string]]::new()
  if ($env:MAVEN_HOME) {
    [void]$mvnCandidates.Add((Join-Path $env:MAVEN_HOME 'bin\mvn.cmd'))
  }
  [void]$mvnCandidates.Add('G:\MAYUN\globeApp\tools\apache-maven-3.9.6\bin\mvn.cmd')
  [void]$mvnCandidates.Add('C:\Program Files\Apache\maven\bin\mvn.cmd')
  $mvn = $null
  foreach ($c in $mvnCandidates) {
    if ($c -and (Test-Path -LiteralPath $c)) {
      $mvn = (Resolve-Path -LiteralPath $c).Path
      break
    }
  }
  if (-not $mvn) {
    $cmd = Get-Command mvn.cmd -ErrorAction SilentlyContinue
    if ($cmd) { $mvn = $cmd.Source }
  }
  if (-not $mvn) {
    throw 'Maven not found. Install Maven or set MAVEN_HOME.'
  }

  $settings = 'G:\MAYUN\globeApp\tools\maven\conf\settings-globe.xml'
  $env:Path = "$jdk\bin;" + (Split-Path $mvn -Parent) + ';' + (
    ($env:Path -split ';' | Where-Object { $_ -and $_ -notmatch 'jdk8|java8|E:\\Java' }) -join ';'
  )

  Write-Host "JAVA_HOME=$env:JAVA_HOME"
  Write-Host "MVN=$mvn"
  return @{
    Mvn = $mvn
    Settings = $(if (Test-Path -LiteralPath $settings) { $settings } else { '' })
  }
}

if (-not $HostIp) {
  throw 'Missing -HostIp (or set env ECS_HOST).'
}

$IdentityFile = Resolve-IdentityFile $IdentityFile
if (-not $IdentityFile) {
  throw 'Missing SSH private key. Expected %USERPROFILE%\.ssh\ecs_deploy'
}

$repo = Resolve-RepoRoot
$serverDir = Join-Path $repo 'server'
$deployScript = Join-Path $serverDir 'scripts\ecs-deploy.ps1'
$dirWin = ($DeployDir -replace '\\', '/').TrimEnd('/')

$sshBase = @(
  '-i', $IdentityFile,
  '-p', "$Port",
  '-o', 'StrictHostKeyChecking=accept-new',
  '-o', 'BatchMode=yes',
  '-o', 'PreferredAuthentications=publickey',
  '-o', 'PubkeyAuthentication=yes',
  '-o', 'ConnectTimeout=20'
)
$scpBase = @(
  '-i', $IdentityFile,
  '-P', "$Port",
  '-o', 'StrictHostKeyChecking=accept-new',
  '-o', 'BatchMode=yes',
  '-o', 'PreferredAuthentications=publickey',
  '-o', 'PubkeyAuthentication=yes',
  '-o', 'ConnectTimeout=20'
)

$remote = "${User}@${HostIp}"

Write-Host "==> Using key: $IdentityFile"
Write-Host "==> SSH probe ${remote}:${Port}"
& ssh @sshBase $remote 'powershell.exe -NoProfile -Command "Write-Output ''ssh-ok''"'
if ($LASTEXITCODE -ne 0) {
  throw 'SSH key login failed.'
}

if (-not $SkipBuild) {
  $tool = Initialize-JavaAndMaven
  Write-Host '==> Maven package'
  Push-Location $serverDir
  try {
    $mvnArgs = @('-B')
    if ($tool.Settings) {
      $mvnArgs += @('-s', $tool.Settings)
    }
    if ($SkipTests) {
      $mvnArgs += @('-DskipTests', 'package')
    } else {
      $mvnArgs += @('test', 'package')
    }
    & $tool.Mvn @mvnArgs
    if ($LASTEXITCODE -ne 0) {
      throw 'Maven package failed'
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
  throw 'Jar not found. Build first, or remove -SkipBuild.'
}
Write-Host ("==> Jar: {0} ({1:N1} MB)" -f $jar.FullName, ($jar.Length / 1MB))

Write-Host "==> Ensure dir $dirWin"
& ssh @sshBase $remote "powershell.exe -NoProfile -Command `"[void](New-Item -ItemType Directory -Force -Path '$dirWin'); Write-Output 'dir-ok'`""
if ($LASTEXITCODE -ne 0) {
  throw 'Ensure deploy dir failed'
}

Write-Host "==> Stop service before upload: $ServiceName"
& ssh @sshBase $remote "powershell.exe -NoProfile -Command `"`$s=Get-Service -Name '$ServiceName' -ErrorAction SilentlyContinue; if (`$s -and `$s.Status -ne 'Stopped') { Stop-Service -Name '$ServiceName' -Force; `$s.WaitForStatus('Stopped','00:00:60') }; Write-Output 'service-stopped'`""
if ($LASTEXITCODE -ne 0) {
  throw 'Stop service failed'
}

Write-Host "==> Upload jar -> ${remote}:${dirWin}/app.jar.new"
& scp @scpBase $jar.FullName "${remote}:${dirWin}/app.jar.new"
if ($LASTEXITCODE -ne 0) {
  throw 'scp jar failed'
}

Write-Host "==> Upload script -> ${remote}:${dirWin}/ecs-deploy.ps1"
& scp @scpBase $deployScript "${remote}:${dirWin}/ecs-deploy.ps1"
if ($LASTEXITCODE -ne 0) {
  throw 'scp ecs-deploy.ps1 failed'
}

Write-Host '==> Swap jar + start service + health check'
# No quotes / no &: path has no spaces. Avoid cmd splitting on &.
& ssh @sshBase $remote "powershell.exe -NoProfile -ExecutionPolicy Bypass -File ${dirWin}/ecs-deploy.ps1"
if ($LASTEXITCODE -ne 0) {
  throw 'Remote ecs-deploy.ps1 failed'
}

Write-Host '==> Done'

