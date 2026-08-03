# 修复 java -version 指向损坏的 D:\jdk11
# 请以管理员身份运行 PowerShell 后执行（用于清理系统级 PATH）：
#   Set-ExecutionPolicy -Scope Process Bypass -Force
#   .\scripts\fix-java-path.ps1

$jdk17 = "C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot"
$jdk17bin = "$jdk17\bin"

function Remove-BadEntries([string]$pathValue) {
    ($pathValue -split ';' | Where-Object {
        $_ -and $_.Trim() -and $_ -notmatch 'jdk8\\bin|jdk11\\bin|\\java\\jdk\\bin|java8path|javapath'
    }) | Select-Object -Unique
}

# 用户 PATH（无需管理员）
$userParts = Remove-BadEntries ([Environment]::GetEnvironmentVariable('Path', 'User'))
$userNew = (@($jdk17bin) + $userParts) -join ';'
[Environment]::SetEnvironmentVariable('JAVA_HOME', $jdk17, 'User')
[Environment]::SetEnvironmentVariable('JAVA_HOME_17', $jdk17, 'User')
[Environment]::SetEnvironmentVariable('Path', $userNew, 'User')
Write-Host "[OK] 用户 PATH 已更新，JDK 17 已置顶"

# 系统 PATH（需管理员）
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    $machineParts = Remove-BadEntries ([Environment]::GetEnvironmentVariable('Path', 'Machine'))
    $machineNew = ($machineParts -join ';')
    [Environment]::SetEnvironmentVariable('Path', $machineNew, 'Machine')
    Write-Host "[OK] 系统 PATH 已移除 D:\jdk11\bin 等旧项"
} else {
    Write-Warning "未以管理员运行：系统 PATH 中的 D:\jdk11\bin 仍在。请右键 PowerShell -> 以管理员身份运行，再执行本脚本。"
}

Write-Host ""
Write-Host "请关闭并重新打开终端，然后运行: java -version"
