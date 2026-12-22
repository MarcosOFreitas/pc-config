<#
.SYNOPSIS
  Installs apps from apps.json.
  Order per entry: "uv" (Python tools/interpreter) > "npm" > "winget" > "choco" (fallback).
  Entries with "opcional" are only installed one by one (-Item or the app).
.EXAMPLE
  .\install.ps1                          # all categories (admin)
  .\install.ps1 -Categoria Dev,Terminal  # selected categories (admin)
  .\install.ps1 -Item winget:Git.Git     # one app (used by the desktop app; admin optional)
  .\install.ps1 -Exportar                # list installed winget apps missing from apps.json
#>
param([string[]]$Categoria, [switch]$Exportar, [string]$Item)
# Not 'Stop': in Windows PowerShell 5.1 any stderr text from uv/winget/choco would abort the script.
# Native results are checked through $LASTEXITCODE instead.
$ErrorActionPreference = 'Continue'

if ($Exportar) {
    $known = (Get-Content "$PSScriptRoot\apps.json" -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties.Value.winget
    $tmp = Join-Path $env:TEMP 'winget-export.json'
    winget export -o $tmp --accept-source-agreements *> $null
    # Runtimes and frameworks come in as dependencies; not worth listing.
    $noise = '^(Microsoft\.(VCRedist|VCLibs|UI\.Xaml|WindowsAppRuntime|DotNet|AppInstaller|GameInput|WindowsSDK))'
    $missing = (Get-Content $tmp -Raw | ConvertFrom-Json).Sources.Packages.PackageIdentifier |
        Where-Object { $_ -notin $known -and $_ -notmatch $noise } | Sort-Object
    Remove-Item $tmp
    if ($missing) { Write-Host 'Instalados e fora do apps.json:' -ForegroundColor Yellow; $missing | ForEach-Object { "  $_" } }
    else { Write-Host 'apps.json cobre tudo que esta instalado.' -ForegroundColor Green }
    exit
}

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)  # language independent
# A single item runs without admin too: the desktop app lets the user choose.
if (-not $admin -and -not $Item) { Write-Host 'x Rode como administrador.' -ForegroundColor Red; exit 1 }
if ($Item -and $Item -notmatch '^(winget|choco|uv):[A-Za-z0-9][A-Za-z0-9._+-]*\z|^npm:(@[a-z0-9][a-z0-9._-]*/)?[a-z0-9][a-z0-9._-]*\z') {
    Write-Host 'x Item invalido (use manager:id).' -ForegroundColor Red; exit 1
}

function Update-SessionPath {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

function Install-Choco {
    if (Get-Command choco -ErrorAction SilentlyContinue) { return }
    Write-Host '==> Instalando Chocolatey' -ForegroundColor Cyan
    Set-ExecutionPolicy Bypass -Scope Process -Force
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
    Invoke-Expression ((New-Object Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))
    Update-SessionPath
    if (-not (Get-Command choco -ErrorAction SilentlyContinue)) { throw 'Chocolatey nao instalou' }
}

# winget can be missing (Windows Sandbox, LTSC, old builds): then everything goes through choco.
$hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
if (-not $hasWinget) { Write-Host '! winget ausente: usando so o choco (apps sem entrada choco vao falhar)' -ForegroundColor Yellow }

function Install-App($app) {
    $name = @($app.nome, $app.uv, $app.npm, $app.winget, $app.choco) -ne $null | Select-Object -First 1

    if ($app.uv) {
        Update-SessionPath  # uv may have been installed earlier in this run
        if (-not (Get-Command uv -ErrorAction SilentlyContinue)) { Write-Host "  x $name (uv ausente)" -ForegroundColor Red; return $false }
        # "python" = interpreter; anything else = CLI tool in an isolated env.
        # TODO: drop --preview once `uv python install --default` is stable.
        # Out-Host: native output must not leak into this function's return value.
        if ($app.uv -eq 'python') { uv python install --default --preview | Out-Host } else { uv tool install $app.uv | Out-Host }
        if ($LASTEXITCODE -eq 0) { Write-Host "  + $name (uv)" -ForegroundColor Green; return $true }
    }
    if ($app.npm) {
        Update-SessionPath  # Node may have been installed earlier in this run
        if (-not (Get-Command npm.cmd -ErrorAction SilentlyContinue)) { Write-Host "  x $name (npm ausente)" -ForegroundColor Red; return $false }
        npm.cmd install -g $app.npm | Out-Host
        if ($LASTEXITCODE -eq 0) { Write-Host "  + $name (npm)" -ForegroundColor Green; return $true }
    }
    if ($app.winget -and $hasWinget) {
        # Store IDs (9XXXXXXXXXXX or XPXXXXXXXXXXXX) live in the msstore source.
        # TODO: msstore installs may fail without a Microsoft account signed in to the Store.
        $source = if ($app.winget -match '^(9[A-Z0-9]{11}|XP[A-Z0-9]{12})$') { 'msstore' } else { 'winget' }
        winget list --id $app.winget --exact --source $source --accept-source-agreements *> $null
        if ($LASTEXITCODE -eq 0) { Write-Host "  = $name (ja instalado)" -ForegroundColor DarkGray; return $true }
        $wingetArgs = @('install', '--id', $app.winget, '--exact', '--source', $source, '--silent',
            '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
        winget @wingetArgs | Out-Host
        if ($LASTEXITCODE -eq 0) { Write-Host "  + $name (winget)" -ForegroundColor Green; return $true }
    }
    if ($app.choco) {
        Install-Choco
        choco install $app.choco -y --no-progress | Out-Host
        if ($LASTEXITCODE -in 0, 1641, 3010) { Write-Host "  + $name (choco)" -ForegroundColor Green; return $true }
    }
    Write-Host "  x $name falhou" -ForegroundColor Red
    return $false
}

$apps = Get-Content "$PSScriptRoot\apps.json" -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json

if ($Item) {
    $manager, $id = $Item -split ':', 2
    # The apps.json entry carries the choco fallback; a search result may not be in the list.
    $app = @($apps.PSObject.Properties.Value) | ForEach-Object { $_ } | Where-Object { $_.$manager -eq $id } | Select-Object -First 1
    if (-not $app) { $app = [pscustomobject]@{ $manager = $id } }
    $ok = try { Install-App $app } catch { Write-Host "  x $_" -ForegroundColor Red; $false }
    if ($ok) { exit 0 } else { exit 1 }
}

$failed = @()
foreach ($cat in $apps.PSObject.Properties) {
    if ($Categoria -and $cat.Name -notin $Categoria) { continue }
    Write-Host "==> $($cat.Name)" -ForegroundColor Cyan
    foreach ($app in $cat.Value | Where-Object { -not $_.opcional }) {
        $ok = try { Install-App $app } catch { Write-Host "  x $_" -ForegroundColor Red; $false }
        if (-not $ok) { $failed += @($app.nome, $app.uv, $app.npm, $app.winget, $app.choco) -ne $null | Select-Object -First 1 }
    }
}
Update-SessionPath

if ($failed) { Write-Host "`nFalharam: $($failed -join ', ')" -ForegroundColor Red; exit 1 }
Write-Host "`nApps instalados." -ForegroundColor Green
exit 0
