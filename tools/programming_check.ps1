<#
.SYNOPSIS
  Runs what the Programacao tab does: font, extension, saved alias and VS Code settings.
  Changes the machine, so it only runs inside Windows Sandbox:
  .\sandbox.ps1 -Passos shell,vscode,programacao -InstalarAntes Microsoft.VisualStudioCode
#>
if ($env:USERNAME -ne 'WDAGUtilityAccount') { Write-Host 'x so roda no Windows Sandbox.' -ForegroundColor Red; exit 1 }
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
$engine = "$PSScriptRoot\..\engine.ps1"
function Invoke-Engine([string[]]$arguments) { powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $engine @arguments }

Write-Host '==> fonte e extensao pela fila do app'
Invoke-Engine '-Action', 'font', '-Items', 'JetBrainsMono'
Invoke-Engine '-Action', 'extensions', '-Items', 'usernamehw.errorlens'

Write-Host '==> salvar preferencias e abrir um pwsh'
$state = Invoke-Engine '-Action', 'terminal' | ConvertFrom-Json
Write-Host "perfil ligado=$($state.linked) wt=$([bool]$state.wt) fontes=$($state.installedFonts -join ', ')"
$request = @{
    prefs           = @{ theme = ''; prediction = 'inline'; tab = 'Complete'; historySearch = $true; historySize = 2000; noDuplicates = $true
        aliases = @(@{ name = 'pcteste'; command = 'Write-Output "ola do sandbox"' }) }
    font            = $(if ($state.wt) { 'JetBrainsMono Nerd Font' })
    profile         = ''
    defaultTerminal = 'wt'
}
$request | ConvertTo-Json -Depth 5 -Compress | powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $engine -Action terminal-save
$out = pwsh -NoProfile -Command '. $PROFILE; (Get-PSReadLineOption).MaximumHistoryCount; pcteste'
Write-Host "pwsh respondeu: $($out -join ' | ')"

Write-Host '==> settings do VS Code'
Invoke-Engine '-Action', 'vscode-apply'
$vscode = Invoke-Engine '-Action', 'vscode' | ConvertFrom-Json
$same = (Get-FileHash "$env:APPDATA\Code\User\settings.json").Hash -eq (Get-FileHash "$PSScriptRoot\..\vscode\settings.json").Hash
Write-Host "settings igual ao repo=$same extensoes instaladas=$(@($vscode.extensions | Where-Object installed).Count) de $(@($vscode.extensions).Count)"
