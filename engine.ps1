<#
.SYNOPSIS
  Engine used by the desktop app (app\). One JSON object per output line.
.EXAMPLE
  .\engine.ps1 -Action list          # apps.json with the installed state
  .\engine.ps1 -Action probe -Admin  # elevation self-test: changes nothing on the system
#>
param(
    [Parameter(Mandatory)][ValidateSet('list', 'probe')][string]$Action,
    [switch]$Admin,
    [string]$LogFile   # set only on the elevated child: where its progress goes
)
# Not 'Stop': uv/choco write to stderr, fatal in 5.1 when redirected.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
if ($LogFile -and $LogFile -notmatch '\\pc-config\\logs\\probe-\d+\.jsonl$') { exit 1 }

function Write-Line($text) {
    if (-not $LogFile) { [Console]::Out.WriteLine($text); [Console]::Out.Flush(); return }
    # ReadWrite share: the parent is reading the file while we append.
    $stream = [IO.File]::Open($LogFile, 'Append', 'Write', 'ReadWrite')
    $bytes = [Text.Encoding]::UTF8.GetBytes("$text`n")
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Close()
}
function Write-Event($data) { Write-Line ($data | ConvertTo-Json -Compress) }

# Runs this script elevated and relays its progress: an elevated process cannot return stdout.
function Invoke-Elevated {
    $dir = Join-Path $env:LOCALAPPDATA 'pc-config\logs'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $log = Join-Path $dir "probe-$PID.jsonl"
    Set-Content $log -Value $null
    $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Action $Action -LogFile `"$log`""
    try { $child = Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList $arguments -PassThru -ErrorAction Stop }
    catch { Write-Event @{ error = "elevacao recusada: $($_.Exception.Message)" }; return 1 }
    $null = $child.Handle   # without this ExitCode comes back empty
    $reader = New-Object IO.StreamReader ([IO.File]::Open($log, 'Open', 'Read', 'ReadWrite'))
    while ($true) {
        $line = $reader.ReadLine()
        if ($null -ne $line) { if ($line) { Write-Line $line }; continue }
        if ($child.HasExited) { break }
        Start-Sleep -Milliseconds 200
    }
    while ($null -ne ($line = $reader.ReadLine())) { if ($line) { Write-Line $line } }
    $reader.Close()
    Remove-Item $log
    return $child.ExitCode
}

function Get-AppList {
    $apps = Get-Content "$PSScriptRoot\apps.json" -Raw -ErrorAction Stop | ConvertFrom-Json

    $winget = @{}
    $hasModule = [bool](Get-Module -ListAvailable Microsoft.WinGet.Client)
    if ($hasModule) { foreach ($p in Get-WinGetPackage) { if ($p.Source) { $winget[$p.Id] = $p } } }

    $choco = @{}
    if (Get-Command choco -ErrorAction SilentlyContinue) {
        foreach ($line in choco list -r) { $id, $version = $line -split '\|'; $choco[$id] = $version }
    }
    $uv = @{}
    if (Get-Command uv -ErrorAction SilentlyContinue) {
        foreach ($line in uv tool list 2>$null) { if ($line -match '^(\S+) v(\S+)') { $uv[$Matches[1]] = $Matches[2] } }
        # Not --managed-python: uv rejects it when UV_PYTHON_PREFERENCE (windows.ps1) is set.
        if (uv python list --only-installed --python-preference only-managed 2>$null) { $uv['python'] = $null }
    }

    $categories = foreach ($category in $apps.PSObject.Properties) {
        $items = foreach ($app in $category.Value) {
            $id = @($app.uv, $app.winget, $app.choco) -ne $null | Select-Object -First 1
            $manager = if ($app.uv) { 'uv' } elseif ($app.winget) { 'winget' } else { 'choco' }
            $state = [ordered]@{
                id = $id; name = $(if ($app.nome) { $app.nome } else { $id }); manager = $manager
                installed = $null; version = $null; latest = $null; update = $false
            }
            if ($app.uv) {
                $state.installed = $uv.ContainsKey($app.uv); $state.version = $uv[$app.uv]
            } elseif ($app.winget -and $winget.ContainsKey($app.winget)) {
                $p = $winget[$app.winget]
                if (-not $app.nome) { $state.name = $p.Name }
                $state.installed = $true; $state.version = $p.InstalledVersion
                $state.update = $p.IsUpdateAvailable
                if ($p.IsUpdateAvailable) { $state.latest = $p.AvailableVersions | Select-Object -First 1 }
            } elseif ($app.choco -and $choco.ContainsKey($app.choco)) {
                $state.installed = $true; $state.version = $choco[$app.choco]; $state.manager = 'choco'
            } elseif ($hasModule -or -not $app.winget) {
                $state.installed = $false
            }
            $state
        }
        [ordered]@{ name = $category.Name; apps = @($items) }
    }
    [ordered]@{ module = $hasModule; categories = @($categories) }
}

switch ($Action) {
    'list' { Write-Line (Get-AppList | ConvertTo-Json -Depth 6 -Compress) }
    'probe' {
        $elevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        if ($Admin -and -not $elevated) { exit (Invoke-Elevated) }
        foreach ($step in 1..5) { Write-Event ([ordered]@{ step = $step; of = 5; admin = $elevated }); Start-Sleep -Milliseconds 400 }
        Write-Event @{ done = $true }
    }
}
exit 0
