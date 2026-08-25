@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0\..\.."

REM Fixed prod ECS (override with: set ECS_HOST=x.x.x.x  or  -HostIp x.x.x.x)
if "%ECS_HOST%"=="" set "ECS_HOST=119.91.155.38"

if not exist "%USERPROFILE%\.ssh\ecs_deploy" if not exist "%USERPROFILE%\.ssh\id_ed25519" if not exist "%USERPROFILE%\.ssh\id_rsa" (
  echo.
  echo No SSH private key on this PC.
  echo Expected: %USERPROFILE%\.ssh\ecs_deploy
  echo.
  pause
  exit /b 1
)

echo ECS_HOST=%ECS_HOST%

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0local-deploy-ecs.ps1" %*
set ERR=%ERRORLEVEL%
if not %ERR%==0 (
  echo.
  echo Deploy failed. Exit code %ERR%
  pause
  exit /b %ERR%
)

echo.
echo Deploy OK
pause
exit /b 0
