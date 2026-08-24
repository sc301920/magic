param(
  [string]$DeployDir = $(if ($env:ECS_DEPLOY_DIR) { $env:ECS_DEPLOY_DIR } else { 'D:\travel-album' }),
  [string]$ServiceName = $(if ($env:ECS_SERVICE_NAME) { $env:ECS_SERVICE_NAME } else { 'TravelAlbum' }),
  [string]$HealthUrl = $(if ($env:ECS_HEALTH_URL) { $env:ECS_HEALTH_URL } else { 'http://127.0.0.1:8080/v1/subscription/plans' })
)

$ErrorActionPreference = 'Stop'
$DeployDir = $DeployDir -replace '/', '\'

$newJar = Join-Path $DeployDir 'app.jar.new'
$jar = Join-Path $DeployDir 'app.jar'
$backup = Join-Path $DeployDir ('app.jar.bak-' + (Get-Date -Format 'yyyyMMddHHmmss'))

if (-not (Test-Path $newJar)) {
  $uploaded = Get-ChildItem -Path $DeployDir -Filter 'travel-album-api-*.jar' |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1
  if ($null -eq $uploaded) {
    throw "Missing staged jar: $newJar"
  }
  Copy-Item -Force $uploaded.FullName $newJar
  Write-Output ("Using uploaded " + $uploaded.Name)
}

Write-Output "Stopping service $ServiceName"
$svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
if ($null -eq $svc) {
  throw "Windows service '$ServiceName' not found. Create it with NSSM first."
}
if ($svc.Status -ne 'Stopped') {
  Stop-Service -Name $ServiceName -Force
  $svc.WaitForStatus('Stopped', '00:00:45')
}
Start-Sleep -Seconds 2

if (Test-Path $jar) {
  Copy-Item -Force $jar $backup
}

Copy-Item -Force $newJar $jar
Remove-Item -Force $newJar

Write-Output "Starting service $ServiceName"
Start-Service -Name $ServiceName

$ok = $false
for ($i = 1; $i -le 30; $i++) {
  try {
    $res = Invoke-WebRequest -Uri $HealthUrl -UseBasicParsing -TimeoutSec 5
    if ($res.StatusCode -ge 200 -and $res.StatusCode -lt 300) {
      $ok = $true
      Write-Output "Health check OK ($($res.StatusCode)) after $i attempt(s)"
      break
    }
  } catch {
    Start-Sleep -Seconds 3
  }
}

if (-not $ok) {
  throw "Health check failed: $HealthUrl"
}

Write-Output "Production deploy finished"
