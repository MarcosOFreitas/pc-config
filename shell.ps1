# Admin only needed without -SoPerfil (install.ps1 enforces it).
<#
.SYNOPSIS
  Installs PowerShell 7 + terminal tools (category "Terminal" of apps.json),
  links profile.ps1 into $PROFILE, installs the Nerd Font and points Windows Terminal at pwsh.
.EXAMPLE
  .\shell.ps1               # tools + profile
  .\shell.ps1 -SoPerfil     # profile only
#>
param([switch]$SoPerfil)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

if (-not $SoPerfil) {
    & "$root\install.ps1" -Categoria Terminal
    if ($LASTEXITCODE) { Write-Host 'x Falha ao instalar ferramentas do terminal; perfil nao configurado.' -ForegroundColor Red; exit 1 }
}

. "$root\terminal.ps1"

Write-Host '==> Perfil do PowerShell 7' -ForegroundColor Cyan
if ((Connect-Profile $root) -eq 'ja') { Write-Host '  = perfil ja aponta para o repo' -ForegroundColor DarkGray }
else { Write-Host "  + $ProfileTarget (o anterior virou .bak)" -ForegroundColor Green }

Write-Host '==> Fonte Nerd Font' -ForegroundColor Cyan
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) { oh-my-posh font install meslo }
else { Write-Host '  x oh-my-posh ausente' -ForegroundColor Red }

Write-Host '==> Windows Terminal: pwsh padrao + fonte' -ForegroundColor Cyan
if (Test-Path $WtSettingsPath) {
    try {
        Set-WtSettings 'MesloLGM Nerd Font' '{574e775e-4f2a-5b96-ac1e-a2962a402336}'   # PowerShell 7 (fixed GUID)
        Write-Host '  + settings.json atualizado (backup .bak)' -ForegroundColor Green
    } catch { Write-Host "  x nao alterou settings.json: $_" -ForegroundColor Yellow }
} else { Write-Host '  Abra o Windows Terminal uma vez e rode .\shell.ps1 -SoPerfil' -ForegroundColor Yellow }

Write-Host '==> Windows Terminal como terminal padrao do Windows' -ForegroundColor Cyan
# Any console app (cmd, powershell, pwsh) opens inside Windows Terminal instead of conhost.
Set-DefaultTerminal 'wt'

Write-Host "`nPronto. Abra um novo pwsh." -ForegroundColor Green
exit 0
