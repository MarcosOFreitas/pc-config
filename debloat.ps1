#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Removes Windows bloat, cuts telemetry/ads and applies performance tweaks.
  Creates a restore point first. Reboot after running.
  The tweaks are data: entries of tweaks.json with "scripts": ["debloat"].
  Undo one by one in the app (Otimizacao tab); removed apps come back from the Store.
#>
$ErrorActionPreference = 'Continue'

. "$PSScriptRoot\tweaks.ps1"

Write-Host '==> Ponto de restauracao' -ForegroundColor Cyan
Write-Host (New-RestorePoint).message

Write-Host '==> Ajustes' -ForegroundColor Cyan
Invoke-TweakSet 'debloat'

Stop-Process -Name explorer -Force
Write-Host "`nPronto. Reinicie o PC." -ForegroundColor Green
exit 0
