# What an uninstalled app left behind, and how to remove it without losing anything for good.
# Dot-source it. Files go to the Recycle Bin; registry keys are exported before being deleted.

# Only a child (or vendor\app) of one of these is ever offered or removed.
# data: settings and documents of the user, not program files.
$LeftoverRoots = @(
    @{ kind = 'pasta'; path = $env:ProgramFiles; data = $false; admin = $true }
    @{ kind = 'pasta'; path = ${env:ProgramFiles(x86)}; data = $false; admin = $true }
    @{ kind = 'pasta'; path = "$env:LOCALAPPDATA\Programs"; data = $false; admin = $false }
    @{ kind = 'pasta'; path = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages"; data = $false; admin = $false }
    @{ kind = 'pasta'; path = $env:APPDATA; data = $true; admin = $false }
    @{ kind = 'pasta'; path = $env:LOCALAPPDATA; data = $true; admin = $false }
    @{ kind = 'pasta'; path = "$env:USERPROFILE\.config"; data = $true; admin = $false }
    @{ kind = 'pasta'; path = $env:ProgramData; data = $true; admin = $true }
    @{ kind = 'atalho'; path = [Environment]::GetFolderPath('Programs'); data = $false; admin = $false }
    @{ kind = 'atalho'; path = [Environment]::GetFolderPath('CommonPrograms'); data = $false; admin = $true }
    @{ kind = 'atalho'; path = [Environment]::GetFolderPath('Desktop'); data = $false; admin = $false }
    @{ kind = 'atalho'; path = [Environment]::GetFolderPath('CommonDesktopDirectory'); data = $false; admin = $true }
    @{ kind = 'registro'; path = 'HKCU:\Software'; data = $true; admin = $false }
    @{ kind = 'registro'; path = 'HKLM:\SOFTWARE'; data = $true; admin = $true }
    @{ kind = 'registro'; path = 'HKLM:\SOFTWARE\WOW6432Node'; data = $true; admin = $true }
)
$ArpKeys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
)
# Names too generic or too important to ever be taken for an app.
$NeverName = 'microsoft', 'windows', 'windowsapps', 'windows nt', 'windows defender', 'google', 'common files', 'programs', 'packages', 'temp',
    'cache', 'data', 'config', 'system', 'software', 'classes', 'policies', 'clients', 'wow6432node', 'program files', 'users', 'desktop',
    'startup', 'default', 'public', 'intel', 'amd', 'nvidia', 'nvidia corporation', 'odbc', 'registeredapplications', 'openssh', 'winget',
    'app', 'apps', 'bin', 'lib', 'logs', 'powershell', 'windowspowershell'   # Windows PowerShell lives under these names
# A vendor folder may be "Microsoft" (PowerToys lives there); these never hold an app of its own.
$NeverVendor = 'windows', 'windowsapps', 'windows nt', 'common files', 'programs', 'packages', 'temp', 'classes', 'policies'
$LeftoverFile = "$env:LOCALAPPDATA\pc-config\leftovers.json"

function Test-LeftoverName($name) {
    $name.Length -ge 3 -and $NeverName -notcontains $name -and $name -notmatch '[\\/:*?"<>|]' -and $name -eq $name.Trim(' .')
}

function Get-ArpEntry {
    foreach ($key in $ArpKeys) { Get-ItemProperty "$key\*" -ErrorAction SilentlyContinue }
}

# "Tool 1.2.3" and "Tool (x64)" are both "Tool".
function Get-PlainName($name) { ("$name" -replace '\s*\((x64|x86|64-bit|32-bit|user|machine)[^)]*\)', '' -replace '\s+v?\d+(\.\d+)+\s*$', '').Trim() }

# Taken before uninstalling: afterwards the uninstall entry is gone.
function Get-Footprint($manager, $id) {
    $vendor = $null
    if ($manager -eq 'winget' -and $id -match '^([^.]+)\.') { $vendor = $Matches[1] }
    [pscustomobject]@{ id = $id; vendor = $vendor; short = (Get-ShortName $manager $id); before = @(Get-ArpEntry) }
}

# The entries that went away with the uninstall are the app's own: they carry the name Windows
# shows for it and where it was. Needs no winget module.
function Resolve-Footprint($footprint) {
    $now = @(Get-ArpEntry | ForEach-Object { $_.PSPath })
    $names = @($footprint.short)
    $locations = @()
    foreach ($entry in $footprint.before | Where-Object { $now -notcontains $_.PSPath }) {
        $names += Get-PlainName $entry.DisplayName
        # The entry key is often the folder name too ("7-Zip").
        if ($entry.PSChildName -notmatch '^\{|_') { $names += $entry.PSChildName }
        $location = "$($entry.InstallLocation)".Trim('"').TrimEnd('\')
        if ($location) { $locations += $location }
    }
    [pscustomobject]@{
        id = $footprint.id; vendor = $footprint.vendor; locations = @($locations | Sort-Object -Unique)
        names = @($names | Where-Object { $_ -and (Test-LeftoverName $_) } | Sort-Object -Unique)
    }
}

# An installed program still points inside this folder: it is not a leftover.
function Test-InUse($path, $entries) {
    foreach ($entry in $entries) {
        foreach ($value in $entry.InstallLocation, $entry.DisplayIcon, $entry.UninstallString) {
            $used = "$value".Trim().TrimStart('"')
            if ($used -eq $path -or $used.StartsWith("$path\", [StringComparison]::OrdinalIgnoreCase)) { return $true }
        }
    }
    $false
}

# The gate, checked when listing and again right before removing (the list sits in a user file).
function Test-Leftover($kind, $path, $entries) {
    $roots = @($LeftoverRoots | Where-Object { $_.kind -eq $kind } | ForEach-Object { $_.path })
    if (-not $roots -or -not $path -or -not (Test-Path -LiteralPath $path)) { return $false }
    # SOFTWARE\Microsoft is Windows itself: an app name there ("Edge") does not prove the app owns it.
    if ($kind -eq 'registro' -and ($path -replace '/', '\') -match '\\SOFTWARE\\(WOW6432Node\\)?Microsoft(\\|\z)') { return $false }
    if ($kind -ne 'registro' -and [IO.Path]::GetFullPath($path) -ne $path) { return $false }
    $parent = Split-Path $path -Parent
    $leaf = Split-Path $path -Leaf
    if ($kind -eq 'atalho') {
        return $leaf -like '*.lnk' -and [bool]($roots | Where-Object { $path.StartsWith("$_\", [StringComparison]::OrdinalIgnoreCase) })
    }
    if (-not (Test-LeftoverName $leaf)) { return $false }
    if ($roots -notcontains $parent) {
        $vendor = Split-Path $parent -Leaf
        if ($roots -notcontains (Split-Path $parent -Parent) -or $NeverVendor -contains $vendor) { return $false }
    }
    if ($kind -eq 'registro') { return $true }
    $item = Get-Item -LiteralPath $path -Force
    # A junction would take the files of wherever it points to.
    if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
    -not (Test-InUse $path $entries)
}

function Get-LeftoverId($kind, $path) {
    $hash = [Security.Cryptography.SHA1]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes("$kind|$($path.ToLowerInvariant())"))
    -join ($hash[0..5] | ForEach-Object { $_.ToString('x2') })
}

function Find-Leftover($footprint) {
    $footprint = Resolve-Footprint $footprint
    $entries = @(Get-ArpEntry)
    $shell = New-Object -ComObject WScript.Shell
    $seen = @{}
    foreach ($root in $LeftoverRoots) {
        if (-not $root.path -or -not (Test-Path -LiteralPath $root.path)) { continue }
        $paths = @()
        if ($root.kind -eq 'atalho') {
            # Only a shortcut that now leads nowhere.
            foreach ($link in Get-ChildItem -LiteralPath $root.path -Recurse -Filter *.lnk -ErrorAction SilentlyContinue) {
                if ($footprint.names -notcontains $link.BaseName) { continue }
                $target = $shell.CreateShortcut($link.FullName).TargetPath
                if ($target -and -not (Test-Path -LiteralPath $target)) { $paths += $link.FullName }
            }
        } else {
            foreach ($name in $footprint.names) {
                $paths += "$($root.path)\$name"
                if ($footprint.vendor) { $paths += "$($root.path)\$($footprint.vendor)\$name" }
            }
            if ($root.kind -eq 'pasta') {
                $paths += $footprint.locations | Where-Object { (Split-Path $_ -Parent) -eq $root.path }
                if ($root.path -like '*\WinGet\Packages') {
                    $paths += Get-ChildItem -LiteralPath $root.path -Directory -ErrorAction SilentlyContinue |
                        Where-Object { $_.Name.StartsWith("$($footprint.id)_", [StringComparison]::OrdinalIgnoreCase) } | ForEach-Object { $_.FullName }
                }
            }
        }
        foreach ($path in $paths) {
            if ($seen[$path] -or -not (Test-Leftover $root.kind $path $entries)) { continue }
            $seen[$path] = $true
            [pscustomobject]@{ id = (Get-LeftoverId $root.kind $path); kind = $root.kind; path = $path; data = $root.data; admin = $root.admin }
        }
    }
}

function Save-Leftover($items, $file = $LeftoverFile) {
    New-Item -ItemType Directory -Force (Split-Path $file) -ErrorAction Stop | Out-Null
    ConvertTo-Json @($items) -Depth 3 | Set-Content $file -Encoding UTF8 -ErrorAction Stop
}

function Read-Leftover($file = $LeftoverFile) {
    # Assigned first: 5.1 sends a JSON array down the pipeline as one object.
    if (Test-Path $file) { $items = Get-Content $file -Raw -Encoding UTF8 | ConvertFrom-Json; $items }
}

function Move-ToRecycleBin($path) {
    Add-Type -AssemblyName Microsoft.VisualBasic
    if (Test-Path -LiteralPath $path -PathType Container) {
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($path, 'OnlyErrorDialogs', 'SendToRecycleBin')
    } else { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($path, 'OnlyErrorDialogs', 'SendToRecycleBin') }
}

# Returns what was done, for the log; throws when the item does not pass the gate.
function Remove-Leftover($item, $backupDir) {
    if (-not (Test-Leftover $item.kind $item.path @(Get-ArpEntry))) { throw "recusado, nao e um residuo removivel: $($item.path)" }
    if ($item.kind -ne 'registro') {
        Move-ToRecycleBin $item.path
        return "na Lixeira: $($item.path)"
    }
    New-Item -ItemType Directory -Force $backupDir -ErrorAction Stop | Out-Null
    $backup = Join-Path $backupDir "$(Get-LeftoverId 'registro' $item.path).reg"
    reg.exe export ($item.path -replace ':\\', '\') $backup /y 2>&1 | Out-Null
    if ($LASTEXITCODE) { throw "nao consegui salvar a chave antes de apagar: $($item.path)" }
    Remove-Item -LiteralPath $item.path -Recurse -Force -ErrorAction Stop
    "chave apagada, copia em $backup"
}
