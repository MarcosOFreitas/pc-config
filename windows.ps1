#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Windows preferences: dark mode, taskbar, Start menu, region, files, power.
  debloat.ps1 removes things; this one only sets preferences (and the uv-only Python variables).
  Values Windows locks (UCPD) only warn. Run again after changing your mind: it is idempotent.
  The tweaks are data: entries of tweaks.json with "scripts": ["windows"]. Region stays here.
#>
. "$PSScriptRoot\lib.ps1"
. "$PSScriptRoot\tweaks.ps1"
$ErrorActionPreference = 'Continue'

Write-Host '==> Regiao, hora e teclado' -ForegroundColor Cyan
try {
    Set-TimeZone -Id 'E. South America Standard Time'
    Set-Service w32time -StartupType Automatic
    Start-Service w32time -ErrorAction SilentlyContinue
    w32tm /resync 2>&1 | Out-Null
    if ((Get-WinUserLanguageList)[0].LanguageTag -ne 'pt-BR') {
        Set-WinUserLanguageList (New-WinUserLanguageList pt-BR) -Force   # includes the ABNT2 layout
    }
    Set-Culture pt-BR
    Set-WinHomeLocation -GeoId 32                                         # Brazil
} catch { Write-Warning "regiao/idioma: $_" }

# Taskbar auto-hide is left to the Windhawk mod mac-island-dock (hiding.hideWhen = mouseAway): it
# turns Windows' auto-hide on and off by itself, and a permanent registry value would fight it.
Write-Host '==> Preferencias' -ForegroundColor Cyan
Invoke-TweakSet 'windows'

Stop-Process -Name explorer -Force   # applies taskbar changes
Write-Host "`nPronto. Idioma e teclado valem apos reiniciar." -ForegroundColor Green
exit 0
