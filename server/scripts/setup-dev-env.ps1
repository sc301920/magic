# 一键配置本终端：JDK 17 + 项目内 Maven + 阿里云镜像
# 用法：.\scripts\setup-dev-env.ps1

$ErrorActionPreference = "Stop"

$jdk17 = "C:\Program Files\Eclipse Adoptium\jdk-17.0.19.10-hotspot"
$mvnHome = "G:\MAYUN\globeApp\tools\apache-maven-3.9.6"
$settings = "G:\MAYUN\globeApp\tools\maven\conf\settings-globe.xml"

if (-not (Test-Path "$jdk17\bin\java.exe")) {
    Write-Error "未找到 JDK 17，请先运行: winget install EclipseAdoptium.Temurin.17.JDK --source winget"
}
if (-not (Test-Path "$mvnHome\bin\mvn.cmd")) {
    Write-Error "未找到 Maven，请确认 G:\MAYUN\globeApp\tools\apache-maven-3.9.6 存在"
}

$env:JAVA_HOME = $jdk17
$env:MAVEN_HOME = $mvnHome
$env:Path = "$jdk17\bin;$mvnHome\bin;" + (
    $env:Path -split ';' | Where-Object { $_ -and $_ -notmatch 'jdk8|jdk11|java8path' }
) -join ';'

Write-Host "JAVA_HOME=$env:JAVA_HOME"
& "$jdk17\bin\java.exe" -version
Write-Host ""
Write-Host "Maven: $mvnHome"
Write-Host "使用镜像: $settings"
Write-Host ""
Write-Host "编译 API: mvn -s `"$settings`" -q test compile"
Write-Host "启动 API（免 PostgreSQL）: mvn -s `"$settings`" spring-boot:run `"-Dspring-boot.run.profiles=local,dev`""
