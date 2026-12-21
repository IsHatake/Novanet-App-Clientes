# Compila solo en modo debug. El certificado público queda fijado a la IP del servidor.
param([string]$Equipo = '172.20.2.178')
$ErrorActionPreference = 'Stop'
$cert = Get-Item 'Cert:/CurrentUser/My/ACE39B659283186AE12AE6B8D66A0E00C4805326'
if ($cert.NotAfter -le (Get-Date)) { throw 'Certificado HTTPS vencido.' }
$publico = [Convert]::ToBase64String($cert.RawData)
Push-Location $PSScriptRoot
try {
    # Este recurso solo se incluye en APK debug, incluso al ejecutar desde VS Code.
    $assets = New-Item -ItemType Directory -Force -Path 'android/app/src/debug/assets'
    $config = @{ host = $Equipo; cert = $publico } | ConvertTo-Json
    [IO.File]::WriteAllText((Join-Path $assets.FullName 'chat-local.json'), $config)
    flutter build apk --debug --no-pub
    if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación para Android.' }
} finally { Pop-Location }
