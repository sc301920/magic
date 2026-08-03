# Creates Windows plugin junctions (no admin needed) so Flutter can skip symlink creation.
# Usage: powershell -ExecutionPolicy Bypass -File tool/fix_windows_plugin_links.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$depsFile = Join-Path $root '.flutter-plugins-dependencies'
if (-not (Test-Path $depsFile)) {
  Write-Error "Missing .flutter-plugins-dependencies. Run: fvm flutter pub get"
}

$json = Get-Content $depsFile -Raw | ConvertFrom-Json
$plugins = $json.plugins.windows
if (-not $plugins) {
  Write-Error 'No windows plugins found in .flutter-plugins-dependencies'
}

$destRoot = Join-Path $root 'windows\flutter\ephemeral\.plugin_symlinks'
New-Item -ItemType Directory -Force -Path $destRoot | Out-Null

$ok = 0
foreach ($plugin in $plugins) {
  $name = $plugin.name
  $src = $plugin.path.TrimEnd('\')
  $dest = Join-Path $destRoot $name

  if (-not (Test-Path $src)) {
    Write-Warning "Skip $name (source missing): $src"
    continue
  }

  if (Test-Path $dest) {
    # Remove existing junction/symlink/dir so we can recreate cleanly.
    cmd /c "rmdir `"$dest`"" 2>$null | Out-Null
    if (Test-Path $dest) {
      Remove-Item -LiteralPath $dest -Recurse -Force -ErrorAction SilentlyContinue
    }
  }

  $out = cmd /c "mklink /J `"$dest`" `"$src`"" 2>&1
  if ($LASTEXITCODE -ne 0) {
    Write-Warning "Failed $name : $out"
    continue
  }
  $ok++
  Write-Host "OK  $name"
}

Write-Host ""
Write-Host "Created $ok / $($plugins.Count) plugin junctions."
Write-Host "Next: fvm flutter run -d windows"
