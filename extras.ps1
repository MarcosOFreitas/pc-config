<#
.SYNOPSIS
  Desktop tools that are not in winget or choco: Smooth and WinRust.
  Downloads a pinned release to <Pasta>\<name> and checks its SHA256.
  Run:  .\extras.ps1                   download both
        .\extras.ps1 -Instalar smooth  install Smooth and start it at sign-in (not as admin)
        .\extras.ps1 -Testar smooth    Smooth beside the Windows taskbar, no keys taken
        .\extras.ps1 -Testar winrust   WinRust top bar for -Minutos, then removed (asks for admin)
#>
param(
    [ValidateSet('smooth', 'winrust')][string]$Testar,
    # WinRust stays trial only: installed, its top bar fights Smooth.
    [ValidateSet('smooth')][string]$Instalar,
    [ValidateRange(1, 120)][int]$Minutos = 15,
    [string]$Pasta = "$env:USERPROFILE\Apps",
    # Download root; only tests.ps1 changes it (local fake files).
    [string]$Origem = 'https://github.com'
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\lib.ps1"

# New release: change the version in the path and the hash together.
$extras = @(
    @{ id = 'smooth'; path = 'fursonek/smooth/releases/download/v0.6.0/smooth.exe'
        sha256 = 'bf679294d0c67624f6a3b18cb7696f0d0abe8dab573194613a09f0adfe42cfc8' }
    @{ id = 'winrust'; path = 'HuhDept/WinRust/releases/download/v0.9.0/WinRust.exe'
        sha256 = '4fe374a3b960cc1a7d1cdcf80cecb418960c457b2ee693be333e57c7cb8ec55d' }
)
if ($Testar) { $extras = @($extras | Where-Object { $_.id -eq $Testar }) }
if ($Instalar) { $extras = @($extras | Where-Object { $_.id -eq $Instalar }) }

[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$failed = 0
foreach ($e in $extras) {
    $dir = Join-Path $Pasta $e.id
    $exe = Join-Path $dir (Split-Path $e.path -Leaf)
    $part = "$exe.part"
    try {
        if ((Test-Path $exe) -and (Get-FileHash $exe).Hash -eq $e.sha256) { Write-Host "= $($e.id) ja baixado: $exe"; continue }
        New-Item -ItemType Directory -Force $dir | Out-Null
        (New-Object Net.WebClient).DownloadFile("$Origem/$($e.path)", $part)
        if ((Get-FileHash $part).Hash -ne $e.sha256) { throw 'SHA256 nao confere, arquivo descartado' }
        if (Test-Path $exe) { Move-Item $exe "$exe.bak" -Force }
        Move-Item $part $exe
        Write-Host "+ $($e.id) baixado: $exe" -ForegroundColor Green
    } catch {
        if (Test-Path $part) { Remove-Item $part }
        Write-Host "x $($e.id): $($_.Exception.Message)" -ForegroundColor Red
        $failed++
    }
}
if ($failed) { exit 1 }

if ($Instalar -eq 'smooth') {
    # An elevated install would leave the whole shell running as administrator.
    if (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host 'x smooth: rode sem admin' -ForegroundColor Red; exit 1
    }
    $installed = "$env:LOCALAPPDATA\Programs\Smooth\smooth.exe"
    # Smooth updates itself: an installed copy is never replaced with the pinned one.
    if (Test-Path $installed) { Write-Host '= smooth ja instalado' }
    else {
        # Not Start-Process -Wait: that also waits for the Smooth it starts.
        $setup = Start-Process "$Pasta\smooth\smooth.exe" -ArgumentList '--install' -PassThru
        $null = $setup.Handle
        $setup.WaitForExit()
        if ($setup.ExitCode -or -not (Test-Path $installed)) { Write-Host 'x smooth: a instalacao falhou' -ForegroundColor Red; exit 1 }
        # --install does not create the autostart entry; this is the one Smooth's own settings write.
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' 'Smooth' "`"$installed`"" 'String'
        Write-Host '+ smooth instalado e iniciando com o Windows' -ForegroundColor Green
    }
}
if ($Testar -eq 'smooth') {
    Start-Process "$Pasta\smooth\smooth.exe" -ArgumentList '--try'
    Write-Host "Smooth em modo teste. Para fechar: & '$Pasta\smooth\smooth.exe' --quit"
}
if ($Testar -eq 'winrust') {
    try { Start-Process "$Pasta\winrust\WinRust.exe" -ArgumentList "try $Minutos" -Verb RunAs }
    catch { Write-Host "x winrust: $($_.Exception.Message)" -ForegroundColor Red; exit 1 }
    Write-Host "WinRust em teste por $Minutos min. A barra do Windows volta no fim."
}
exit 0
