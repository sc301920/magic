# 临时将当前 PowerShell 会话切换到 JDK 17（不修改系统环境变量）
# 用法：.\scripts\use-jdk17.ps1

$candidates = @(
    $env:JAVA_HOME_17,
    "C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot",
    "D:\jdk17",
    "C:\Program Files\Eclipse Adoptium\jdk-17*",
    "C:\Program Files\Microsoft\jdk-17*",
    "C:\Program Files\Java\jdk-17*"
)

$jdk17 = $null
foreach ($c in $candidates) {
    if (-not $c) { continue }
    $resolved = Get-Item $c -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($resolved -and (Test-Path "$($resolved.FullName)\bin\java.exe")) {
        $jdk17 = $resolved.FullName
        break
    }
}

if (-not $jdk17) {
    Write-Error @"
未找到 JDK 17。请先安装（例如 winget install EclipseAdoptium.Temurin.17.JDK）
并安装到 D:\jdk17，或设置环境变量 JAVA_HOME_17 指向安装目录。
Spring Boot 3 不支持 Java 8。
"@
    exit 1
}

$env:JAVA_HOME = $jdk17
$env:Path = "$jdk17\bin;" + (
    $env:Path -split ';' |
    Where-Object { $_ -and $_ -notmatch 'jdk8|jdk11|java8path' }
) -join ';'

Write-Host "JAVA_HOME=$env:JAVA_HOME"
& "$jdk17\bin\java.exe" -version
