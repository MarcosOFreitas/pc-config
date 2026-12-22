<#
.SYNOPSIS
  Runs the app's full uninstall: install, uninstall, list the leftovers and remove them.
  Changes the machine, so it only runs inside Windows Sandbox:
  .\sandbox.ps1 -Passos desinstalar
#>
if ($env:USERNAME -ne 'WDAGUtilityAccount') { Write-Host 'x so roda no Windows Sandbox.' -ForegroundColor Red; exit 1 }
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
$engine = "$PSScriptRoot\..\engine.ps1"
function Invoke-Engine([string[]]$arguments) { powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $engine @arguments }
$items = 'winget:JesseDuffield.lazygit,winget:7zip.7zip'

Write-Host '==> instalar'
Invoke-Engine '-Action', 'install', '-Items', $items
# What using the apps would leave: settings folder and registry key.
New-Item -ItemType Directory -Force "$env:APPDATA\lazygit" | Out-Null
Set-Content "$env:APPDATA\lazygit\config.yml" 'gui: {}'
New-Item -Force 'HKCU:\Software\7-Zip', 'HKCU:\Software\lazygit' | Out-Null
# No uninstaller knows about this one: it proves the name Windows shows ("7-Zip") is matched.
New-Item -ItemType Directory -Force "$env:APPDATA\7-Zip" | Out-Null

Write-Host '==> desinstalacao completa'
Invoke-Engine '-Action', 'purge', '-Items', $items
Write-Host "o desinstalador do 7-Zip deixou a chave=$(Test-Path 'HKCU:\Software\7-Zip')"
$found = Get-Content "$env:LOCALAPPDATA\pc-config\leftovers.json" -Raw | ConvertFrom-Json
Write-Host "residuos=$(@($found).Count)"
foreach ($item in $found) { Write-Host "  $($item.kind) dados=$($item.data) $($item.path)" }

Write-Host '==> remover tudo que foi listado'
Invoke-Engine '-Action', 'clean', '-Items', (@($found | ForEach-Object { $_.id }) -join ',')
$left = @($found | Where-Object { Test-Path -LiteralPath $_.path })
$bin = @((New-Object -ComObject Shell.Application).NameSpace(10).Items()).Count
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
Write-Host "sobrou=$($left.Count) na_lixeira=$bin lazygit=$([bool](Get-Command lazygit -ErrorAction SilentlyContinue)) 7zip=$(Test-Path "$env:ProgramFiles\7-Zip\7z.exe") copias_reg=$(@(Get-ChildItem "$env:LOCALAPPDATA\pc-config\backups\*.reg" -ErrorAction SilentlyContinue).Count)"
