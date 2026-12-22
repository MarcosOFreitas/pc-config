<#
.SYNOPSIS
  Engine used by the desktop app (app\). One JSON object per output line.
.EXAMPLE
  .\engine.ps1 -Action list                                  # apps.json with the installed state
  .\engine.ps1 -Action search -Source npm -Query prettier    # winget, msstore, choco, npm or pypi
  .\engine.ps1 -Action update -Items winget:Git.Git -Admin   # install or update, one item at a time
  .\engine.ps1 -Action tweaks                                # tweaks.json with the detected state
  .\engine.ps1 -Action apply -Items modo-escuro,extensoes    # apply or undo; always elevated
  .\engine.ps1 -Action terminal                              # terminal preferences and state
  .\engine.ps1 -Action terminal-save < settings.json         # reads one JSON object from stdin
  .\engine.ps1 -Action vscode-diff                           # repo against this PC; also vscode, -apply, -export
  .\engine.ps1 -Action probe -Admin                          # elevation self-test: changes nothing
#>
param(
    [Parameter(Mandatory)][ValidateSet('list', 'search', 'icons', 'install', 'update', 'module', 'tweaks', 'apply', 'undo', 'probe',
        'terminal', 'terminal-save', 'terminal-link', 'font', 'vscode', 'vscode-diff', 'vscode-apply', 'vscode-export', 'extensions')][string]$Action,
    [ValidateSet('winget', 'msstore', 'choco', 'npm', 'pypi')][string]$Source,
    [string]$Query,
    [string]$Items,    # "manager:id,manager:id", tweak ids, font or extension ids (-File cannot pass an array)
    [switch]$Admin,
    [string]$LogFile   # set only on the elevated child: where its progress goes
)
# Not 'Stop': uv/choco/npm write to stderr, fatal in 5.1 when redirected.
$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
. "$PSScriptRoot\tweaks.ps1"
. "$PSScriptRoot\terminal.ps1"
$extensionList = @(Get-Content "$PSScriptRoot\vscode\extensions.txt" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
if ($LogFile -and $LogFile -notmatch '\\pc-config\\logs\\job-\d+\.jsonl\z') { exit 1 }

# Trust boundary: ids and search terms end up as arguments of native tools (npm is a .cmd).
# \z, not $: $ also matches before a trailing newline.
$itemPattern = '^(winget|choco|uv):[A-Za-z0-9][A-Za-z0-9._+-]*\z|^npm:(@[a-z0-9][a-z0-9._-]*/)?[a-z0-9][a-z0-9._-]*\z'
$queryPattern = '^[\p{L}\p{N}@][\p{L}\p{N} ._+@/-]{0,80}\z'
$storeId = '^(9[A-Z0-9]{11}|XP[A-Z0-9]{12})\z'
$itemList = @($Items -split ',' | Where-Object { $_ })

function Write-Line($text) {
    if (-not $LogFile) { [Console]::Out.WriteLine($text); [Console]::Out.Flush(); return }
    # ReadWrite share: the parent is reading the file while we append.
    $stream = [IO.File]::Open($LogFile, 'Append', 'Write', 'ReadWrite')
    $bytes = [Text.Encoding]::UTF8.GetBytes("$text`n")
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Close()
}
function Write-Event($data) { Write-Line ($data | ConvertTo-Json -Compress -Depth 6) }

function Stop-WithError($message) { Write-Event @{ error = $message }; exit 1 }

# Runs this script elevated and relays its progress: an elevated process cannot return stdout.
function Invoke-Elevated {
    $dir = Join-Path $env:LOCALAPPDATA 'pc-config\logs'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $log = Join-Path $dir "job-$PID.jsonl"
    Set-Content $log -Value $null
    $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Action $Action -LogFile `"$log`""
    if ($itemList) { $arguments += " -Items `"$($itemList -join ',')`"" }   # already validated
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

function Get-TweakList {
    $tweaks = foreach ($t in Get-Tweak) {
        [ordered]@{
            id = $t.id; category = $t.category; title = $t.title; description = $t.description; risk = $t.risk
            restart = [bool]$t.restart; undo = -not $t.appx; applied = (Test-Tweak $t)
        }
    }
    [ordered]@{ tweaks = @($tweaks) }
}

# Catalog order, not request order: the power plan has to change before the values inside it.
function Invoke-TweakQueue {
    if ($Action -eq 'apply') {
        # Windows allows one restore point a day and may have them off: say so and go on.
        $warnings = & {
            Enable-ComputerRestore -Drive "$env:SystemDrive\"
            Checkpoint-Computer -Description 'PC-Config' -RestorePointType MODIFY_SETTINGS
        } 3>&1 2>&1
        foreach ($w in $warnings) { Write-ToolLine 'ponto-de-restauracao' $w }
    }
    $messages = @{ ja = 'ja estava aplicado'; bloqueado = 'bloqueado pelo Windows'; 'sem-desfazer' = 'sem desfazer: reinstale pela Store'; nada = 'nada a desfazer' }
    $failed = @()
    foreach ($tweak in Get-Tweak | Where-Object { $itemList -contains $_.id }) {
        Write-Event ([ordered]@{ item = $tweak.id; status = 'running' })
        try {
            $out = @(& { Invoke-Tweak $tweak $Action } 3>&1 2>&1)
            $result = $out | Where-Object { $_ -is [string] } | Select-Object -Last 1
            foreach ($line in $out | Where-Object { $_ -isnot [string] }) { Write-ToolLine $tweak.id $line }
        } catch { $result = 'falhou'; Write-ToolLine $tweak.id $_ }
        if ($messages[$result]) { Write-ToolLine $tweak.id $messages[$result] }
        $ok = $result -in 'ok', 'ja', 'nada'
        Write-Event ([ordered]@{ item = $tweak.id; status = $(if ($ok) { 'ok' } else { 'fail' }) })
        if (-not $ok) { $failed += $tweak.id }
    }
    Write-Event ([ordered]@{ done = $true; admin = $elevated; failed = @($failed) })
}

function Get-TerminalState {
    [ordered]@{
        linked = [bool](Test-ProfileLinked $PSScriptRoot)
        pwsh = [bool](Get-Command pwsh -ErrorAction SilentlyContinue)
        prefs = Get-TerminalPrefs
        installedFonts = @(Get-InstalledNerdFonts)
        fonts = $NerdFonts
        wt = Get-WtState
        defaultTerminal = Get-DefaultTerminal
    }
}

# Everything is checked before the first write.
function Save-Terminal($request) {
    $wt = Get-WtState
    $font = "$($request.font)"; $profileGuid = "$($request.profile)"; $default = "$($request.defaultTerminal)"
    if ($wt -and $font -eq $wt.font) { $font = '' }
    if ($wt -and $profileGuid -eq $wt.profile) { $profileGuid = '' }
    if ($font -and (-not $wt -or (Get-InstalledNerdFonts) -cnotcontains $font)) { throw "fonte nao instalada: $font" }
    if ($profileGuid -and (-not $wt -or @($wt.profiles.guid) -cnotcontains $profileGuid)) { throw 'perfil do Windows Terminal desconhecido' }
    if ($default -eq (Get-DefaultTerminal)) { $default = '' }
    if ($default -and -not $Delegations.ContainsKey($default)) { throw 'terminal padrao invalido' }
    Save-TerminalPrefs $request.prefs
    if ($font -or $profileGuid) { Set-WtSettings $font $profileGuid }
    if ($default) { Set-DefaultTerminal $default }
}

function Get-VsCodeState {
    $code = [bool](Get-Command code -ErrorAction SilentlyContinue)
    $installed = @(if ($code) { code --list-extensions 2>$null })
    [ordered]@{
        code = $code
        extensions = @($extensionList | ForEach-Object { [ordered]@{ id = $_; installed = $installed -contains $_ } })
        extra = @($installed | Where-Object { $extensionList -notcontains $_ })
    }
}

# What "apply" and "export" would change. The repo is public: point at lines that look private.
function Get-VsCodeDiff {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Stop-WithError 'instale o git para ver as diferencas' }
    $files = foreach ($name in 'settings.json', 'keybindings.json') {
        $repo = "$PSScriptRoot\vscode\$name"; $user = "$env:APPDATA\Code\User\$name"
        if (-not (Test-Path $user)) { [ordered]@{ name = $name; state = 'ausente'; diff = ''; warnings = @() }; continue }
        $diff = @(git diff --no-index --ignore-cr-at-eol --no-color --no-ext-diff -- $repo $user 2>$null)
        $private = @($diff | Where-Object { $_ -match '^\+(?!\+\+)' -and $_ -match '(?i)token|secret|passw|api[_-]?key|[\\/]+users[\\/]+|[\w.+-]+@[\w-]+\.[a-z]{2,}' })
        [ordered]@{ name = $name; state = $(if ($diff -match '^@@') { 'diferente' } else { 'igual' }); diff = ($diff -join "`n"); warnings = $private }
    }
    [ordered]@{ files = @($files) }
}

function Get-WingetInstalled {
    $found = @{}
    if (Get-Module -ListAvailable Microsoft.WinGet.Client) {
        foreach ($p in Get-WinGetPackage) { if ($p.Source) { $found[$p.Id] = $p } }
    }
    $found
}
function Get-ChocoInstalled {
    $found = @{}
    if (Get-Command choco -ErrorAction SilentlyContinue) {
        foreach ($line in choco list -r) { $id, $version = $line -split '\|'; $found[$id] = $version }
    }
    $found
}
function Get-UvInstalled {
    $found = @{}
    if (Get-Command uv -ErrorAction SilentlyContinue) {
        foreach ($line in uv tool list 2>$null) { if ($line -match '^(\S+) v(\S+)') { $found[$Matches[1]] = $Matches[2] } }
        # Not --managed-python: uv rejects it when UV_PYTHON_PREFERENCE (windows.ps1) is set.
        if (uv python list --only-installed --python-preference only-managed 2>$null) { $found['python'] = $null }
    }
    $found
}
# Reads the package folders: npm's --json output gets redacted ("***") and stops being JSON.
function Get-NpmInstalled {
    $found = @{}
    if (Get-Command npm.cmd -ErrorAction SilentlyContinue) {
        $root = npm.cmd root -g
        foreach ($file in Get-ChildItem "$root\*\package.json", "$root\@*\*\package.json" -ErrorAction SilentlyContinue) {
            $p = Get-Content $file.FullName -Raw | ConvertFrom-Json
            $found[$p.name] = $p.version
        }
    }
    $found
}

function Invoke-Json($url) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
    Invoke-RestMethod $url -UseBasicParsing -ErrorAction Stop
}

function Get-AppList {
    $apps = Get-Content "$PSScriptRoot\apps.json" -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
    $hasModule = [bool](Get-Module -ListAvailable Microsoft.WinGet.Client)
    $winget = Get-WingetInstalled
    $choco = Get-ChocoInstalled
    $uv = Get-UvInstalled
    $npm = @{}
    if ($apps.PSObject.Properties.Value.npm) { $npm = Get-NpmInstalled }

    $categories = foreach ($category in $apps.PSObject.Properties) {
        $entries = foreach ($app in $category.Value) {
            $manager = if ($app.uv) { 'uv' } elseif ($app.npm) { 'npm' } elseif ($app.winget) { 'winget' } else { 'choco' }
            $id = $app.$manager
            $state = [ordered]@{
                id = $id; name = $(if ($app.nome) { $app.nome } else { $id }); manager = $manager
                installed = $null; version = $null; latest = $null; update = $false; optional = [bool]$app.opcional
            }
            if ($app.uv) {
                $state.installed = $uv.ContainsKey($id); $state.version = $uv[$id]
            } elseif ($app.npm) {
                $state.installed = $npm.ContainsKey($id); $state.version = $npm[$id]
            } elseif ($app.winget -and $winget.ContainsKey($app.winget)) {
                $p = $winget[$app.winget]
                if (-not $app.nome) { $state.name = $p.Name }
                $state.installed = $true; $state.version = $p.InstalledVersion
                $state.update = $p.IsUpdateAvailable
                if ($p.IsUpdateAvailable) { $state.latest = $p.AvailableVersions | Select-Object -First 1 }
            } elseif ($app.choco -and $choco.ContainsKey($app.choco)) {
                # Installed through the fallback: update it with choco, under its choco id.
                $state.manager = 'choco'; $state.id = $app.choco
                $state.installed = $true; $state.version = $choco[$app.choco]
            } elseif ($hasModule -or -not $app.winget) {
                $state.installed = $false
            }
            $state
        }
        [ordered]@{ name = $category.Name; apps = @($entries) }
    }

    # choco and npm only tell about updates through a separate (network) query.
    $all = @($categories | ForEach-Object { $_.apps })
    $byChoco = @($all | Where-Object { $_.manager -eq 'choco' -and $_.installed })
    if ($byChoco) {
        foreach ($line in choco outdated -r --ignore-pinned) {
            $id, $current, $latest = $line -split '\|'
            foreach ($state in $byChoco | Where-Object { $_.id -eq $id }) { $state.update = $true; $state.latest = $latest }
        }
    }
    $byNpm = @($all | Where-Object { $_.manager -eq 'npm' -and $_.installed })
    if ($byNpm) {
        foreach ($state in $byNpm) {
            try { $latest = (Invoke-Json "https://registry.npmjs.org/$($state.id)/latest").version } catch { continue }
            if ($latest -ne $state.version) { $state.update = $true; $state.latest = $latest }
        }
    }
    [ordered]@{ module = $hasModule; categories = @($categories) }
}

function New-Result($manager, $id, $name, $version, $installed) {
    if ($version -eq 'Unknown') { $version = $null }
    [ordered]@{ manager = $manager; id = $id; name = $name; version = $version; installed = [bool]$installed }
}

function Search-App {
    switch ($Source) {
        { $_ -in 'winget', 'msstore' } {
            if (-not (Get-Module -ListAvailable Microsoft.WinGet.Client)) { Stop-WithError 'modulo Microsoft.WinGet.Client ausente' }
            $installed = Get-WingetInstalled
            foreach ($p in Find-WinGetPackage -Query $Query -Source $Source -Count 20) {
                New-Result 'winget' $p.Id $p.Name $p.Version $installed.ContainsKey($p.Id)
            }
        }
        'choco' {
            if (-not (Get-Command choco -ErrorAction SilentlyContinue)) { Stop-WithError 'choco ausente' }
            $installed = Get-ChocoInstalled
            foreach ($line in choco search $Query -r --page-size=20) {
                $id, $version = $line -split '\|'
                if ($version) { New-Result 'choco' $id $id $version $installed.ContainsKey($id) }
            }
        }
        'npm' {
            # The registry API instead of `npm search`, whose --json output can be broken.
            $installed = Get-NpmInstalled
            try { $found = Invoke-Json "https://registry.npmjs.org/-/v1/search?size=20&text=$([uri]::EscapeDataString($Query))" }
            catch { Stop-WithError "npm: $($_.Exception.Message)" }
            foreach ($o in $found.objects) {
                $p = $o.package
                New-Result 'npm' $p.name $p.name $p.version $installed.ContainsKey($p.name)
            }
        }
        'pypi' {
            # PyPI has no search API: exact name only.
            if ($Query -match '[ /@+]') { return }
            try { $p = (Invoke-Json "https://pypi.org/pypi/$Query/json").info }
            catch {
                if ($_.Exception.Response.StatusCode.value__ -eq 404) { return }
                Stop-WithError "PyPI: $($_.Exception.Message)"
            }
            New-Result 'uv' $p.name $p.name $p.version (Get-UvInstalled).ContainsKey($p.name)
        }
    }
}

# Icon of an installed app as a data URI: uninstall entry, Store package logo or Start menu shortcut.
function Get-Icons {
    Add-Type -AssemblyName System.Drawing
    $uninstall = @(Get-ItemProperty -ErrorAction SilentlyContinue -Path @(
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*') | Where-Object { $_.DisplayName -and $_.DisplayIcon })
    $startApps = @(Get-StartApps)
    $packages = @(Get-AppxPackage)
    $menus = [Environment]::GetFolderPath('CommonStartMenu'), [Environment]::GetFolderPath('StartMenu')
    $shortcuts = @(Get-ChildItem $menus -Recurse -Filter *.lnk -ErrorAction SilentlyContinue)
    $shell = New-Object -ComObject WScript.Shell

    $icons = [ordered]@{}
    # ponytail: rebuilds the list to get names (a few seconds, loaded after it); cache if it bothers.
    foreach ($app in (Get-AppList).categories.apps | Where-Object { $_.installed }) {
        $like = [WildcardPattern]::Escape($app.name) + '*'
        try {
            $path = $null
            $entry = $uninstall | Where-Object { $_.DisplayName -like $like } | Sort-Object { $_.DisplayName.Length } | Select-Object -First 1
            if ($entry) { $path = [Environment]::ExpandEnvironmentVariables(($entry.DisplayIcon -replace ',-?\d+$').Trim('"')) }
            if (-not $path -or -not (Test-Path -LiteralPath $path)) {
                $path = $null
                $start = $startApps | Where-Object { $_.Name -like $like -and $_.AppID -like '*!*' } | Select-Object -First 1
                if ($start) {
                    $package = $packages | Where-Object PackageFamilyName -eq $start.AppID.Split('!')[0] | Select-Object -First 1
                    $logo = @(($package | Get-AppxPackageManifest).Package.Applications.Application)[0].VisualElements.Square44x44Logo
                    $folder = Join-Path $package.InstallLocation (Split-Path $logo)
                    $path = Get-ChildItem $folder -Filter "$([IO.Path]::GetFileNameWithoutExtension($logo))*.png" |
                        Where-Object Name -notmatch 'contrast' | Sort-Object Length -Descending | Select-Object -First 1 -ExpandProperty FullName
                } else {
                    $link = $shortcuts | Where-Object { $_.BaseName -like $like } | Sort-Object { $_.BaseName.Length } | Select-Object -First 1
                    if ($link) { $path = $shell.CreateShortcut($link.FullName).TargetPath }
                }
            }
            if (-not $path -or -not (Test-Path -LiteralPath $path)) { continue }
            if ($path -like '*.png') { $bytes = [IO.File]::ReadAllBytes($path) }
            else {
                $memory = New-Object IO.MemoryStream
                [Drawing.Icon]::ExtractAssociatedIcon($path).ToBitmap().Save($memory, [Drawing.Imaging.ImageFormat]::Png)
                $bytes = $memory.ToArray()
            }
            $icons["$($app.manager):$($app.id)"] = 'data:image/png;base64,' + [Convert]::ToBase64String($bytes)
        } catch { }   # no icon: the app shows the initial
    }
    $icons
}

function Write-ToolLine($item, $line) {
    $text = (Remove-Ansi $line).Trim()
    # winget draws spinners and progress bars even when redirected (oh-my-posh uses braille).
    if ($text -match '^[-\\|/]?\z' -or $text -match '[\u2580-\u259F\u2800-\u28FF]') { return }
    Write-Event ([ordered]@{ item = $item; log = $text })
}

function Invoke-AppAction($item) {
    $manager, $id = $item -split ':', 2
    $global:LASTEXITCODE = 1   # stays 1 when the tool does not exist
    & {
        if ($Action -eq 'font') {
            oh-my-posh font install $item
        } elseif ($Action -eq 'extensions') {
            code --install-extension $item --force
        } elseif ($Action -eq 'install') {
            # Same order and fallback as a fresh machine.
            powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PSScriptRoot\install.ps1" -Item $item
        } elseif ($manager -eq 'winget') {
            $from = if ($id -match $storeId) { 'msstore' } else { 'winget' }
            winget upgrade --id $id --exact --source $from --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
        } elseif ($manager -eq 'choco') {
            choco upgrade $id -y --no-progress
        } elseif ($manager -eq 'npm') {
            npm.cmd install -g "$id@latest"
        } else {
            uv tool upgrade $id
        }
    } 2>&1 | ForEach-Object { Write-ToolLine $item $_ }
    return $LASTEXITCODE -in 0, 1641, 3010
}

# Everything is checked before elevating.
if ($Action -in 'apply', 'undo') {
    $known = @((Get-Tweak).id)
    if (@($itemList | Where-Object { $known -cnotcontains $_ })) { Stop-WithError 'item invalido' }
} elseif ($Action -eq 'font') {
    if (@($itemList | Where-Object { $NerdFonts -cnotcontains $_ })) { Stop-WithError 'item invalido' }
} elseif ($Action -eq 'extensions') {
    if (@($itemList | Where-Object { $extensionList -cnotcontains $_ })) { Stop-WithError 'item invalido' }
} elseif (@($itemList | Where-Object { $_ -notmatch $itemPattern })) { Stop-WithError 'item invalido' }
if ($Action -in 'install', 'update', 'apply', 'undo', 'font', 'extensions' -and -not $itemList) { Stop-WithError 'nenhum item' }
if ($Action -eq 'search' -and (-not $Source -or $Query -notmatch $queryPattern)) { Stop-WithError 'busca invalida' }

$elevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
# TODO: elevating with another account's password writes HKCU tweaks to that account.
if (-not $elevated -and ($Action -in 'apply', 'undo' -or ($Admin -and $Action -in 'install', 'update', 'probe'))) { exit (Invoke-Elevated) }

switch ($Action) {
    'list' { Write-Event (Get-AppList) }
    'search' { Write-Event ([ordered]@{ source = $Source; results = @(Search-App) }) }
    'icons' { Write-Event (Get-Icons) }
    'tweaks' { Write-Event (Get-TweakList) }
    'terminal' { Write-Event (Get-TerminalState) }
    'terminal-link' {
        try { $null = Connect-Profile $PSScriptRoot } catch { Stop-WithError $_.Exception.Message }
        Write-Event @{ done = $true }
    }
    'terminal-save' {
        # stdin, not an argument: alias commands have quotes that -File would mangle.
        $reader = New-Object IO.StreamReader ([Console]::OpenStandardInput()), ([Text.Encoding]::UTF8)
        try { Save-Terminal ($reader.ReadToEnd() | ConvertFrom-Json) } catch { Stop-WithError $_.Exception.Message }
        Write-Event @{ done = $true }
    }
    'vscode' { Write-Event (Get-VsCodeState) }
    'vscode-diff' { Write-Event (Get-VsCodeDiff) }
    { $_ -in 'vscode-apply', 'vscode-export' } {
        $switches = @('-SoConfig'); if ($Action -eq 'vscode-export') { $switches += '-Exportar' }
        $output = powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PSScriptRoot\vscode.ps1" @switches 2>&1 | Out-String
        if ($LASTEXITCODE) { Stop-WithError $output.Trim() }
        Write-Event @{ done = $true }
    }
    { $_ -in 'apply', 'undo' } { Invoke-TweakQueue }
    'module' {
        # Asked for in the interface first. Current user only, from the PowerShell Gallery.
        try {
            if (-not (Get-PackageProvider -ListAvailable -Name NuGet -ErrorAction SilentlyContinue)) {
                Install-PackageProvider -Name NuGet -Scope CurrentUser -Force -ErrorAction Stop | Out-Null
            }
            Install-Module Microsoft.WinGet.Client -Scope CurrentUser -Repository PSGallery -Force -ErrorAction Stop
        } catch { Stop-WithError $_.Exception.Message }
        Write-Event @{ done = $true }
    }
    'probe' {
        foreach ($step in 1..5) { Write-Event ([ordered]@{ step = $step; of = 5; admin = $elevated }); Start-Sleep -Milliseconds 400 }
        Write-Event @{ done = $true }
    }
    default {
        $failed = @()
        foreach ($item in $itemList) {
            Write-Event ([ordered]@{ item = $item; status = 'running' })
            $ok = Invoke-AppAction $item
            Write-Event ([ordered]@{ item = $item; status = $(if ($ok) { 'ok' } else { 'fail' }) })
            if (-not $ok) { $failed += $item }
        }
        Write-Event ([ordered]@{ done = $true; admin = $elevated; failed = @($failed) })
    }
}
exit 0
