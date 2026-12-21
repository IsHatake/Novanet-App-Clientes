param([Parameter(Mandatory=$true)][string]$Nombre)
$ErrorActionPreference = 'Stop'
Start-Sleep -Seconds 2
adb shell screencap -p /sdcard/novanet-review.png
adb pull /sdcard/novanet-review.png (Join-Path $PSScriptRoot "$Nombre.png")
adb shell uiautomator dump /sdcard/novanet-ui.xml
adb pull /sdcard/novanet-ui.xml (Join-Path $PSScriptRoot 'estado-ui.xml')
$ui = [xml](Get-Content (Join-Path $PSScriptRoot 'estado-ui.xml'))
$ui.SelectNodes('//node') | Where-Object { $_.text -or $_.'content-desc' } | ForEach-Object { '{0} | {1} | {2}' -f $_.text,$_.'content-desc',$_.bounds }
