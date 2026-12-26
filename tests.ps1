<#
.SYNOPSIS
  Static checks for the repo scripts. Run in both `powershell` and `pwsh`:
    .\tests.ps1
#>
$failed = 0
function Assert($ok, $msg) {
    if ($ok) { Write-Host "  ok   $msg" -ForegroundColor Green }
    else { Write-Host "  FAIL $msg" -ForegroundColor Red; $script:failed++ }
}
$scripts = Get-ChildItem "$PSScriptRoot\*.ps1"

foreach ($f in $scripts) {
    $errors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errors)
    Assert ($errors.Count -eq 0) "$($f.Name) parses"
}

# 'Administrators' is the English group name; on pt-BR Windows it is 'Administradores',
# so IsInRole('Administrators') is false even in an elevated shell.
foreach ($f in $scripts | Where-Object Name -ne 'tests.ps1') {
    Assert (-not (Select-String -Path $f.FullName -Pattern "IsInRole\('" -Quiet)) "$($f.Name) admin check is language independent"
}

# The mac-island-dock Windhawk mod switches Windows' taskbar auto-hide on and off itself;
# a permanent registry auto-hide would fight it.
Assert (-not (Select-String -Path "$PSScriptRoot\windows.ps1", "$PSScriptRoot\tweaks.json" -Pattern 'StuckRects3' -Quiet)) 'windows.ps1 leaves taskbar auto-hide to the Windhawk mod'

# Windows PowerShell 5.1 turns stderr text of a native command into a terminating error when
# stderr is redirected (`2>&1`, `*>`, logging) and $ErrorActionPreference is 'Stop' (uv prints
# download progress, `code` prints Node warnings): that aborted install.ps1 and vscode.ps1 in the
# Sandbox run. These scripts mostly run native tools and check $LASTEXITCODE instead.
foreach ($n in 'install', 'vscode', 'git', 'wsl', 'engine') {
    Assert (-not (Select-String -Path "$PSScriptRoot\$n.ps1" -Pattern "ErrorActionPreference\s*=\s*'Stop'" -Quiet)) "$n.ps1 does not use ErrorActionPreference Stop with native commands"
}

# Native output inside Install-App must go to the host: left in the pipeline it pollutes the
# function's return value (so a failure may not be counted) and never reaches the log.
$leaky = Select-String -Path "$PSScriptRoot\install.ps1" -Pattern '(winget @|choco install|npm\.cmd install|uv python install|uv tool install)' | Where-Object { $_.Line -notmatch 'Out-Host' -and $_.Line.TrimStart() -notmatch '^#' }
Assert (-not $leaky) 'install.ps1 sends native installer output to Out-Host'

# Python packages only through uv: pip refuses to install outside a venv (even with
# --break-system-packages) and uv never picks a system Python.
$tweaks = (Get-Content "$PSScriptRoot\tweaks.json" -Raw -Encoding UTF8 | ConvertFrom-Json).tweaks
$windowsEnv = @($tweaks | Where-Object { $_.scripts -contains 'windows' } | ForEach-Object { $_.env.name })
foreach ($v in 'PIP_REQUIRE_VIRTUALENV', 'UV_PYTHON_PREFERENCE') {
    Assert ($windowsEnv -contains $v) "windows.ps1 sets $v"
}

# Public repo: no machine-specific user paths in any script (tests.ps1 itself excluded).
foreach ($f in $scripts | Where-Object Name -ne 'tests.ps1') {
    Assert (-not (Select-String -Path $f.FullName -Pattern 'C:\\Users\\[A-Za-z]' -Quiet)) "$($f.Name) has no hardcoded user path"
}

# UCPD (Windows 11 24H2+) blocks any write to TaskbarDa with "unauthorized operation".
Assert (-not (Select-String -Path "$PSScriptRoot\debloat.ps1", "$PSScriptRoot\tweaks.json" -Pattern 'TaskbarDa' -Quiet)) 'debloat.ps1 does not write TaskbarDa'

# tweaks.json: ids are command arguments, and every entry must say what it is and do something.
$bad = @($tweaks | Where-Object { $_.id -notmatch '^[a-z0-9-]+\z' -or -not $_.title -or -not $_.description -or -not $_.category -or
        -not ($_.registry -or $_.services -or $_.appx -or $_.env -or $_.power -or $_.plan) })
Assert (($tweaks.Count -gt 0) -and ($bad.Count -eq 0)) "tweaks.json entries are complete ($($bad.id -join ', '))"
Assert (@($tweaks.id | Sort-Object -Unique).Count -eq $tweaks.Count) 'tweaks.json ids are unique'
# The app adds "Vale após reiniciar" to these: the description must not say it again.
$twice = @($tweaks | Where-Object { $_.restart -and $_.description -match 'reinici' })
Assert ($twice.Count -eq 0) "no description repeats the restart note ($($twice.id -join ', '))"

$odd = @($tweaks | Where-Object { @('baixo', 'medio', 'alto') -cnotcontains $_.risk })
Assert ($odd.Count -eq 0) "every tweak has a known risk ($($odd.id -join ', '))"
# Two tweaks writing one value would undo each other.
$written = @($tweaks | ForEach-Object { $_.registry } | Where-Object { $_ } | ForEach-Object { "$($_.path)\$($_.name)".ToLower() })
$repeated = @($written | Group-Object | Where-Object Count -gt 1)
Assert ($repeated.Count -eq 0) "no registry value belongs to two tweaks ($($repeated.Name -join ', '))"
Assert (-not ($tweaks | ForEach-Object { $_.services } | Where-Object { $_ -and -not $_.default })) 'every service says its Windows default'

# Presets only tick boxes, but their names are a promise.
$presets = (Get-Content "$PSScriptRoot\tweaks.json" -Raw -Encoding UTF8 | ConvertFrom-Json).presets
$lost = @($presets | ForEach-Object { $_.tweaks } | Where-Object { $tweaks.id -cnotcontains $_ })
Assert (($presets.Count -gt 0) -and ($lost.Count -eq 0)) "every preset id exists ($($lost -join ', '))"
$seguro = @($tweaks | Where-Object { ($presets | Where-Object id -eq 'seguro').tweaks -contains $_.id })
Assert ($seguro.Count -and -not ($seguro | Where-Object { $_.risk -ne 'baixo' -or $_.appx })) 'the safe preset is low risk and can be undone'
$recomendado = ($presets | Where-Object id -eq 'recomendado').tweaks
Assert (-not ($tweaks | Where-Object { $recomendado -contains $_.id -and $_.risk -ne 'baixo' })) 'the recommended preset is low risk'
Assert (-not ($seguro | Where-Object { $recomendado -notcontains $_.id })) 'the recommended preset includes the safe one'
$inPresets = @($presets | ForEach-Object { $_.tweaks })
Assert (-not ($tweaks | Where-Object { $_.risk -eq 'alto' -and $inPresets -contains $_.id })) 'no preset ticks a high risk tweak'

# Every run of the old debloat.ps1 created one more "Ultimate Performance" copy.
Assert (Select-String -Path "$PSScriptRoot\tweaks.ps1" -Pattern 'duplicatescheme \$UltimateTemplate \$OurPlan' -Quiet) 'the power plan copy has a fixed id'

# Windows PowerShell 5.1 reads UTF-8 without BOM as ANSI: accented names came out broken.
foreach ($n in 'engine', 'install') {
    $reads = @(Select-String -Path "$PSScriptRoot\$n.ps1" -Pattern 'Get-Content "\$PSScriptRoot\\(apps\.json|\$file)"')
    Assert (($reads.Count -gt 0) -and -not ($reads | Where-Object { $_.Line -notmatch '-Encoding UTF8' })) "$n.ps1 reads apps.json as UTF-8"
}

# Apply, detect and undo on scratch keys (HKCU, no admin): undo restores what was there before.
. "$PSScriptRoot\tweaks.ps1"
$scratch = 'HKCU:\Software\PcConfigTests\Tweak'
$backup = Join-Path $env:TEMP 'pc-config-tests\backup.json'
Set-Reg $scratch old 5
Set-Reg $scratch bytes ([byte[]](1, 2, 3)) 'Binary'
$sample = [pscustomobject]@{ id = 'sample'; registry = @(
        [pscustomobject]@{ path = $scratch; name = 'old'; value = 1 }
        [pscustomobject]@{ path = $scratch; name = 'new'; value = 'x'; type = 'String' }
        [pscustomobject]@{ path = $scratch; name = 'bytes'; value = @(144, 18, 7); type = 'Binary' }
        [pscustomobject]@{ path = "$scratch\Sub"; name = '(default)'; value = ''; type = 'String'; removeKey = "$scratch\Sub" }
    )
}
Assert ((Test-Tweak $sample) -eq $false) 'a tweak that is not applied is detected'
Assert ((Invoke-Tweak $sample 'apply' $backup) -eq 'ok' -and (Test-Tweak $sample) -eq $true) 'apply makes the tweak detected'
Assert ((Invoke-Tweak $sample 'apply' $backup) -eq 'ja') 'applying twice does nothing'
$null = Invoke-Tweak $sample 'undo' $backup
$key = Get-Item -LiteralPath $scratch
Assert (((Get-RegValue $scratch 'old') -eq 5) -and ($key.GetValueNames() -notcontains 'new') -and -not (Test-Path "$scratch\Sub")) 'undo restores the old value and removes what apply created'
Assert (("$(Get-RegValue $scratch 'bytes')" -eq '1 2 3') -and ("$($key.GetValueKind('bytes'))" -eq 'Binary')) 'undo restores a binary value'

# Undo of something that is neither applied nor saved must not write the Windows default.
Set-Reg $scratch old 7
Assert ((Invoke-Tweak $sample 'undo' $backup) -eq 'nada' -and (Get-RegValue $scratch 'old') -eq 7) 'undo leaves alone what was never applied'

# Set-Reg only warns on a locked value: undo said "ok" and threw the backup away.
$locked = [pscustomobject]@{ id = 'sample-locked'; registry = @([pscustomobject]@{ path = $scratch; name = 'lock'; value = 1 }) }
Set-Reg $scratch lock 5
$null = Invoke-Tweak $locked 'apply' $backup
& {
    function Set-Reg { Write-Warning 'locked' }
    $result = Invoke-Tweak $locked 'undo' $backup 3>$null
    Assert ($result -eq 'bloqueado' -and (Read-TweakBackup $backup).ContainsKey('sample-locked')) "a blocked undo says so and keeps the backup (got $result)"
}
$null = Invoke-Tweak $locked 'undo' $backup
Assert ((Get-RegValue $scratch 'lock') -eq 5) 'the kept backup still restores the original'

# Applying again after a half-blocked apply saved the half-changed state over the original.
$half = [pscustomobject]@{ id = 'sample-half'; registry = @(
        [pscustomobject]@{ path = $scratch; name = 'one'; value = 1 }, [pscustomobject]@{ path = $scratch; name = 'two'; value = 1 }) }
Set-Reg $scratch one 5
Set-Reg $scratch two 5
& {
    $real = ${function:Set-Reg}
    function Set-Reg($path, $name, $value, $type = 'DWord') { if ($name -ne 'two') { & $real $path $name $value $type } }
    $null = Invoke-Tweak $half 'apply' $backup
    $null = Invoke-Tweak $half 'apply' $backup
}
$null = Invoke-Tweak $half 'undo' $backup
Assert ((Get-RegValue $scratch 'one') -eq 5 -and (Get-RegValue $scratch 'two') -eq 5) 'applying twice keeps the first backup'
Remove-Item 'HKCU:\Software\PcConfigTests', (Split-Path $backup) -Recurse -ErrorAction SilentlyContinue

# Power values belong to one plan. With the plan switched in the same batch, undo wrote the values
# read from the new plan into the old one. powercfg is faked: nothing changes on the machine.
$script:active = 'aaaaaaaa-0000-0000-0000-000000000000'
$script:calls = @()
function powercfg {
    $script:calls += "$args"
    if ($args[0] -eq '/getactivescheme') { "GUID: $script:active" }
    if ($args[0] -eq '/qh') { '0x00000384'; '0x00000000' }   # AC 900, DC 0
}
$power = [pscustomobject]@{ id = 'sample-power'; power = @([pscustomobject]@{ subgroup = 'S'; setting = 'T'; value = 0; default = 1800 }) }
$null = Invoke-Tweak $power 'apply' $backup
$script:active = 'bbbbbbbb-0000-0000-0000-000000000000'
$null = Invoke-Tweak $power 'undo' $backup
Assert ($script:calls -contains '/setacvalueindex aaaaaaaa-0000-0000-0000-000000000000 S T 900') 'undo writes a power value back to the plan it was read from'
Remove-Item function:powercfg
Remove-Item (Split-Path $backup) -Recurse -ErrorAction SilentlyContinue

# Without winget (Sandbox, LTSC) install.ps1 must fall back to choco instead of crashing.
Assert (Select-String -Path "$PSScriptRoot\install.ps1" -Pattern 'Get-Command winget' -Quiet) 'install.ps1 checks that winget exists'

# A protected registry value must not print a red error or stop debloat.
foreach ($n in 'debloat', 'windows', 'windhawk') {
    # tweaks.ps1 brings lib.ps1 along.
    Assert (Select-String -Path "$PSScriptRoot\$n.ps1" -Pattern '\\(lib|tweaks)\.ps1"' -Quiet) "$n.ps1 uses the shared Set-Reg from lib.ps1"
}
. "$PSScriptRoot\lib.ps1"

# An app that is not installed has no name from Windows: the id's app part stands in.
$named = @(
    Get-ShortName 'winget' 'JesseDuffield.lazygit'; Get-ShortName 'winget' 'DBeaver.DBeaver.Community'
    Get-ShortName 'winget' '9NKSQGP7F2NH'; Get-ShortName 'npm' '@scope/tool'; Get-ShortName 'choco' 'maven'
)
Assert (($named -join ',') -eq 'lazygit,DBeaver,9NKSQGP7F2NH,tool,maven') "ids become short names ($($named -join ','))"
$warn = Set-Reg 'HKLM:\NoSuchHive\PcConfigTest' X 1 3>&1 2>&1
Assert ($warn -is [Management.Automation.WarningRecord]) 'Set-Reg turns a failed write into a warning'

# Negative DWords (Windhawk glassOpacity=-100): Get-ItemProperty reads them as 4294967196,
# so comparing against exported values must use the same API as the export (GetValue).
$tmp = 'HKCU:\Software\PcConfigTests'
Set-Reg $tmp neg -100 'DWord'
$read = if (Get-Command Get-RegValue -ErrorAction SilentlyContinue) { Get-RegValue $tmp neg } else { $null }
Remove-Item $tmp -Recurse -ErrorAction SilentlyContinue
Assert ($read -eq -100) 'Get-RegValue reads a negative DWord as -100'

# windhawk.ps1 restore: apply mods.json onto empty scratch keys (HKCU, no admin) and compare
# every setting's type and value, then run again to prove it is idempotent.
$scratch = 'HKCU:\Software\PcConfigTests\Windhawk'
Remove-Item $scratch -Recurse -ErrorAction SilentlyContinue
$mods = Get-Content "$PSScriptRoot\windhawk\mods.json" -Raw | ConvertFrom-Json
foreach ($m in $mods.PSObject.Properties) {
    New-Item "$scratch\$($m.Name)" -Force | Out-Null
    Set-ItemProperty "$scratch\$($m.Name)" Version $m.Value.version
}
$run1 = & "$PSScriptRoot\windhawk.ps1" -Raiz $scratch *>&1 | Out-String
$run2 = & "$PSScriptRoot\windhawk.ps1" -Raiz $scratch *>&1 | Out-String
$wrong = @(); $total = 0
foreach ($m in $mods.PSObject.Properties) {
    $key = "$scratch\$($m.Name)"
    if ("$(Get-RegValue $key 'Disabled')" -ne "$($m.Value.disabled)") { $wrong += "$($m.Name)\Disabled" }
    foreach ($s in $m.Value.settings.PSObject.Properties) {
        $total++
        $k = Get-Item -LiteralPath "$key\Settings" -ErrorAction SilentlyContinue
        if (-not $k -or "$($k.GetValue($s.Name))" -ne "$($s.Value.value)" -or "$($k.GetValueKind($s.Name))" -ne $s.Value.type) { $wrong += "$($m.Name)\$($s.Name)" }
    }
}
Remove-Item "HKCU:\Software\PcConfigTests" -Recurse -ErrorAction SilentlyContinue
Assert (($total -gt 0) -and ($wrong.Count -eq 0)) "windhawk.ps1 restores all $total settings with the right type ($($wrong.Count) wrong$(if ($wrong) { ': ' + ($wrong | Select-Object -First 3) -join ', ' }))"
Assert ($run2 -notmatch '\+ ') 'windhawk.ps1 is idempotent (second run changes nothing)'

# engine.ps1 (used by the app): every apps.json entry comes back, and each line is valid JSON.
$shell = (Get-Process -Id $PID).Path
# windows.ps1 sets UV_PYTHON_PREFERENCE, which made `uv python list --managed-python` fail.
$preference = $env:UV_PYTHON_PREFERENCE
$env:UV_PYTHON_PREFERENCE = 'only-managed'
$list = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action list | ConvertFrom-Json
if ((Get-Command uv -ErrorAction SilentlyContinue) -and (uv python list --only-installed 2>$null)) {
    $python = $list.categories.apps | Where-Object id -eq 'python'
    Assert $python.installed 'engine.ps1 sees the uv Python with UV_PYTHON_PREFERENCE set'
}
$env:UV_PYTHON_PREFERENCE = $preference
$expected = 0
foreach ($c in (Get-Content "$PSScriptRoot\apps.json" -Raw | ConvertFrom-Json).PSObject.Properties) { $expected += @($c.Value | Where-Object { $_ }).Count }
$got = 0
foreach ($c in $list.categories) { $got += @($c.apps | Where-Object { $_ }).Count }
Assert (($expected -gt 0) -and ($got -eq $expected)) "engine.ps1 list returns all $expected apps (got $got)"

$probe = @(& $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action probe | ForEach-Object { $_ | ConvertFrom-Json })
Assert (($probe.Count -eq 6) -and $probe[-1].done) 'engine.ps1 probe reports 5 steps and done'

# icons listed every app again (12 s more): it now takes the names from the caller.
$out = '[]' | & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action icons | Out-String
Assert ($out.Trim() -eq '{}') 'engine.ps1 icons only reads the apps it is given'

# Store ids also start with XP: treated as winget-source ids they never install.
foreach ($n in 'install', 'engine') {
    Assert (Select-String -Path "$PSScriptRoot\$n.ps1" -Pattern 'XP\[A-Z0-9\]\{12\}' -Quiet) "$n.ps1 sends XP store ids to msstore"
}

# Ids and search terms reach native tools: anything outside the pattern must be refused.
# Nothing is installed or searched here, the refusal comes first.
foreach ($case in @(
        @('-Action', 'install', '-Items', 'winget:a;calc'),
        @('-Action', 'update', '-Items', 'npm:x&calc'),
        @('-Action', 'update', '-Items', 'scoop:git'),
        @('-Action', 'search', '-Source', 'npm', '-Query', 'a&calc'),
        @('-Action', 'search', '-Source', 'npm', '-Query', '--registry=x'))) {
    $out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" @case | Out-String
    Assert (($LASTEXITCODE -eq 1) -and ($out -match '"error"')) "engine.ps1 refuses $($case[-1])"
}
# Tweak ids are checked against the catalog before any elevation.
foreach ($id in 'a;calc', 'nao-existe') {
    $out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action apply -Items $id | Out-String
    Assert (($LASTEXITCODE -eq 1) -and ($out -match 'item invalido')) "engine.ps1 refuses the tweak $id"
}
$answer = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action tweaks | ConvertFrom-Json
Assert (@($answer.tweaks).Count -eq $tweaks.Count) "engine.ps1 tweaks returns all $($tweaks.Count) entries"
Assert (@($answer.presets).Count -eq $presets.Count) 'engine.ps1 tweaks returns the presets'
$out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action restore -Items 'x' | Out-String
Assert (($LASTEXITCODE -eq 1) -and ($out -match 'item invalido')) 'engine.ps1 refuses a restore request with another item'
# Windows drops a second restore point within 24h with just a warning: say what really happened.
& {
    $points = New-Object Collections.ArrayList
    function Get-ComputerRestorePoint { $points }
    function Enable-ComputerRestore { }
    function Checkpoint-Computer { $null = $points.Add([pscustomobject]@{ SequenceNumber = 7; Description = 'PC-Config'; CreationTime = '20260101120000.000000-000' }) }
    $first = New-RestorePoint
    Assert ($first.created -and $first.message -match '7') 'a new restore point is reported'
    function Checkpoint-Computer { Write-Warning 'once a day' }
    $second = New-RestorePoint
    Assert (-not $second.created -and $second.message -match '24h.*PC-Config') 'a skipped restore point is not reported as created'
}
& $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\install.ps1" -Item 'winget:a;calc' *> $null
Assert ($LASTEXITCODE -eq 1) 'install.ps1 refuses an invalid -Item'

# Terminal preferences: defaults without a file, validation before writing, round trip.
. "$PSScriptRoot\terminal.ps1"
$temp = Join-Path $env:TEMP 'pc-config-tests-terminal'
New-Item -ItemType Directory -Force "$temp\pc-config", "$temp\Code\User" | Out-Null
$file = "$temp\pc-config\terminal.json"
$prefs = Get-TerminalPrefs $file
Assert ($prefs.prediction -eq 'list' -and $prefs.tab -eq 'MenuComplete' -and $prefs.historySearch -and -not $prefs.aliases) 'without terminal.json the profile behaves as before'
foreach ($name in '.', '..', 'a b', 'x;calc') {
    $prefs.aliases = @(@{ name = $name; command = 'git' })
    Assert ([bool](Get-PrefsError $prefs)) "alias name '$name' is refused"
}
$prefs.aliases = @([pscustomobject]@{ name = 'zz'; command = 'Write-Output "ola mundo"' }); $prefs.historySize = 1234
Save-TerminalPrefs $prefs $file
$read = Get-TerminalPrefs $file
Assert ($read.historySize -eq 1234 -and @($read.aliases).Count -eq 1 -and $read.aliases[0].command -eq 'Write-Output "ola mundo"') 'terminal preferences survive a round trip'

# Moving the repo left $PROFILE dot-sourcing a path that no longer exists.
$moved = "$temp\it's moved"
$linked = "$temp\profile\Microsoft.PowerShell_profile.ps1"
$null = Connect-Profile $moved $linked
Assert (Test-ProfileLinked $moved $linked) 'the profile link is detected, apostrophe included'
$out = & (Get-Process -Id $PID).Path -NoProfile -ExecutionPolicy Bypass -File $linked *>&1 | Out-String
Assert (($LASTEXITCODE -eq 0) -and ($out -match 'shell\.ps1 -SoPerfil') -and ($out -notmatch 'CommandNotFound')) 'a moved repo warns instead of failing'

# The old shell.ps1 replaced the whole font object and read the file as ANSI on 5.1.
$wtFile = "$temp\wt.json"
$accented = 'Sess' + [char]0x00E3 + 'o'
[IO.File]::WriteAllText($wtFile, "{`"profiles`":{`"defaults`":{`"font`":{`"face`":`"A`",`"size`":14}},`"list`":[{`"guid`":`"{1}`",`"name`":`"$accented`"}]}}")
Set-WtSettings 'B' '{1}' $wtFile
$state = Get-WtState $wtFile
$raw = [IO.File]::ReadAllText($wtFile) | ConvertFrom-Json
Assert ($state.font -eq 'B' -and $raw.profiles.defaults.font.size -eq 14 -and $state.profiles[0].name -ceq $accented) 'Windows Terminal keeps font size and accented names'

if (Get-Command pwsh -ErrorAction SilentlyContinue) {
    $appData = $env:APPDATA; $env:APPDATA = $temp
    $out = pwsh -NoProfile -NonInteractive -Command ". '$PSScriptRoot\profile.ps1'; (Get-PSReadLineOption).MaximumHistoryCount; zz" 2>$null
    $env:APPDATA = $appData
    Assert (($out -contains '1234') -and ($out -contains 'ola mundo')) 'profile.ps1 applies the saved preferences'
}

Assert (Select-String -Path "$PSScriptRoot\install.ps1" -Pattern 'Where-Object \{ -not \$_\.opcional \}' -Quiet) 'install.ps1 skips optional apps in a full run'

# Long Nerd Font names are shortened by their authors to "NF"/"NFM": JetBrainsMono was never listed.
$families = 'JetBrainsMono NF', 'CaskaydiaCove NFM', 'MesloLGM Nerd Font', 'JetBrainsMono NFP', 'Arial'
Assert (((Select-NerdFont $families) -join ',') -eq 'JetBrainsMono NF,CaskaydiaCove NFM,MesloLGM Nerd Font') 'Nerd Fonts with the short NF name are listed'
$noisy = [string][char]27 + ']7501;state=working' + [char]27 + '\' + [char]27 + '[?25l' + [char]27 + '[2KInstalled'
Assert ((Remove-Ansi $noisy) -ceq 'Installed') 'terminal escape codes stay out of the job log'
# Color scheme and font size of the preview reach Windows Terminal, and nothing else does.
$schemes = Get-ColorScheme @([pscustomobject]@{ name = 'Mine'; background = '#000000' }, [pscustomobject]@{ name = 'Nord'; background = '#111111' })
Assert (($schemes.name -contains 'Campbell') -and ($schemes.name -contains 'Mine') -and @($schemes | Where-Object name -eq 'Nord').Count -eq 1 -and ($schemes | Where-Object name -eq 'Nord').background -eq '#111111') 'the schemes of the user win over the ones of the repo'
$wtFile = Join-Path ([IO.Path]::GetTempPath()) "pc-config-wt-$PID.json"
Set-Content $wtFile '{"profiles":{"defaults":{"font":{"face":"Old","weight":"bold"}},"list":[]}}' -Encoding utf8
Set-WtSettings '' '' $wtFile ($schemes | Where-Object name -eq 'Dracula') 14
$after = Read-WtJson $wtFile
Assert ($after.profiles.defaults.colorScheme -eq 'Dracula' -and $after.schemes[0].name -eq 'Dracula' -and -not $after.schemes[0].PSObject.Properties['builtin']) 'a scheme of the repo is added to settings.json'
Assert ($after.profiles.defaults.font.size -eq 14 -and $after.profiles.defaults.font.face -eq 'Old' -and $after.profiles.defaults.font.weight -eq 'bold') 'the font size is set and the rest of the font stays'
Set-WtSettings '' '' $wtFile ($schemes | Where-Object name -eq 'Campbell') 0
$after = Read-WtJson $wtFile
Assert ($after.profiles.defaults.colorScheme -eq 'Campbell' -and @($after.schemes).Count -eq 1 -and $after.profiles.defaults.font.size -eq 14) 'a built-in scheme adds nothing'
$state = Get-WtState $wtFile
Assert ($state.scheme -eq 'Campbell' -and $state.size -eq 14 -and @($state.schemes).Count -eq 1) 'the preview reads scheme and size back'
Remove-Item $wtFile, "$wtFile.bak" -ErrorAction SilentlyContinue
foreach ($theme in '-x', 'C:\nada\x.omp.json', 'a;calc') {
    Assert ([bool](Get-ThemeError $theme)) "the prompt preview refuses the theme $theme"
    $out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action prompt -Query " $theme" | Out-String
    Assert (($LASTEXITCODE -eq 1) -and ($out -match '"error"')) "engine.ps1 refuses the theme $theme"
}

Assert (Select-String -Path "$PSScriptRoot\sandbox.ps1" -Pattern 'winget install --id \$id --exact --source winget' -Quiet) 'sandbox.ps1 installs prerequisites from the winget source'

# Personalization tab: every choice is listed, and only listed values are written.
. "$PSScriptRoot\personalize.ps1"
$settings = Get-Setting
$bad = @($settings | Where-Object { $_.id -notmatch '^[a-z0-9-]+\z' -or -not $_.group -or -not $_.title -or
        -not ($_.special -or ($_.mod -and $_.name) -or ($_.path -like 'HKCU:\*' -and $_.name)) -or @($_.options.value) -notcontains $_.default })
Assert ($settings.Count -and -not $bad.Count -and @($settings.id | Sort-Object -Unique).Count -eq $settings.Count) "settings are complete, unique and per user ($($bad.id -join ', '))"
$scratch = 'HKCU:\Software\PcConfigTests\Setting'
$choice = [pscustomobject]@{ id = 'x'; path = $scratch; name = 'v'; default = 1; options = @([pscustomobject]@{ value = 0 }, [pscustomobject]@{ value = 1 }) }
Assert ((Get-SettingValue $choice) -eq 1) 'a setting never written reads as the Windows default'
Assert ((Set-SettingValue $choice 0) -and (Get-SettingValue $choice) -eq 0) 'a setting is written and read back'
$refused = $false; try { Set-SettingValue $choice 7 } catch { $refused = $true }
Assert ($refused -and (Get-RegValue $scratch 'v') -eq 0) 'a value outside the options is not written'
$tray = 'HKCU:\Software\PcConfigTests\Tray'
$apps = Join-Path $env:TEMP "pc-config-tray-$PID"
foreach ($n in '1', '2') {
    New-Item -ItemType Directory -Force "$apps\v$n" | Out-Null
    Set-Content "$apps\v$n\chat.exe" 'x'
    Set-Reg "$tray\$n" 'ExecutablePath' "$apps\v$n\chat.exe" 'String'
}
Set-Reg "$tray\3" 'ExecutablePath' "$apps\uninstalled\gone.exe" 'String'
$icons = @(Get-TrayIcon $tray)
Assert ($icons.Count -eq 1 -and $icons[0].name -eq 'chat' -and $icons[0].shown -eq 0 -and -not $icons[0].running) 'tray icons are one per program, without the uninstalled ones'
Assert ((Resolve-TrayPath '{6D809377-6AF0-444B-8957-A3773F02200E}\App\a.exe') -eq "$env:ProgramW6432\App\a.exe") 'folder GUIDs of the tray paths are resolved'
Set-TrayIcon 'chat' 1 $tray
Assert ((Get-RegValue "$tray\1" 'IsPromoted') -eq 1 -and (Get-RegValue "$tray\2" 'IsPromoted') -eq 1) 'every icon of the program is shown together'
$refused = $false; try { Set-TrayIcon 'other' 1 $tray } catch { $refused = $true }
Assert $refused 'an unknown tray program is refused'
Remove-Item $apps -Recurse -Force
# The tray icons of Windows itself only hide through a Windhawk mod (the registry policies are ignored).
$ModRoot = 'HKCU:\Software\PcConfigTests\Mods'
$modded = [pscustomobject]@{ id = 'y'; mod = 'tray-mod'; name = 'hideNetworkIcon'; default = 0; options = $choice.options }
$refused = $false; try { Set-SettingValue $modded 1 } catch { $refused = $_ -match 'tray-mod' }
Assert ($refused -and -not (Test-SettingAvailable $modded) -and -not (Test-Path "$ModRoot\tray-mod")) 'a mod that is not installed is reported, not written'
Set-Reg "$ModRoot\tray-mod" 'Version' '1' 'String'
Assert ((Set-SettingValue $modded 1) -and (Get-RegValue "$ModRoot\tray-mod\Settings" 'hideNetworkIcon') -eq 1) 'the choice is written to the mod settings'
Assert ([bool](Get-RegValue "$ModRoot\tray-mod" 'SettingsChangeTime')) 'the mod is told to reload'
Remove-Item 'HKCU:\Software\PcConfigTests' -Recurse -Force
# Auto-hide is only saved when the shell closes cleanly: restarting Explorer brought the old state back.
& {
    $script:barHidden = $true
    function Get-TaskbarAutoHide { $script:barHidden }
    function Set-TaskbarAutoHide($on) { $script:barHidden = $on }
    function Stop-Process { $script:barHidden = $false }
    function Start-Process { }
    function Get-Process { $true }
    function Start-Sleep { }
    Restart-Explorer
    Assert $script:barHidden 'restarting Explorer keeps the taskbar auto-hide'
}
# PowerShell 5.1 sends "{}", not null, for a command that returned nothing: the app took it as true.
# Every option of the tab came disabled, and a Windows Terminal that was never opened looked present.
$state = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action personalize | ConvertFrom-Json
$plain = $state.settings | Where-Object { $_.id -eq 'barra-alinhamento' }
Assert ($plain -and $null -eq $plain.missingMod) 'a setting that needs no mod says so with null'
. "$PSScriptRoot\terminal.ps1"
Assert ((@{ wt = (Get-WtState "$PSScriptRoot\nao-existe.json") } | ConvertTo-Json -Compress) -eq '{"wt":null}') 'a missing Windows Terminal is sent as null'
$out = '{"id":"nao-existe","value":1}' | & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action personalize-set | Out-String
Assert (($LASTEXITCODE -eq 1) -and ($out -match '"error"')) 'engine.ps1 refuses an unknown setting'

# Engine: ids outside the fixed lists are refused; private lines are flagged before an export.
# Any Marketplace id can be installed now, but only something shaped like one reaches code.cmd.
$out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action gallery -Query 'a&calc' | Out-String
Assert (($LASTEXITCODE -eq 1) -and ($out -match 'busca invalida')) 'engine.ps1 refuses a gallery query with shell characters'
foreach ($case in @(@('font', 'Comic'), @('extensions', 'a&calc.x'), @('extensions', 'sem-ponto'))) {
    $out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action $case[0] -Items $case[1] | Out-String
    Assert (($LASTEXITCODE -eq 1) -and ($out -match 'item invalido')) "engine.ps1 refuses the $($case[0]) $($case[1])"
}
$appData = $env:APPDATA; $env:APPDATA = $temp
$out = '{"prefs":{"prediction":"x"}}' | & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action terminal-save | Out-String
Assert (($LASTEXITCODE -eq 1) -and ($out -match 'sugestao')) 'engine.ps1 reads and validates settings from stdin'
if (Get-Command git -ErrorAction SilentlyContinue) {
    Set-Content "$temp\Code\User\settings.json" '{ "myExtension.apiKey": "abc" }'
    $diff = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action vscode-diff | ConvertFrom-Json
    Assert ($diff.files[0].state -eq 'diferente' -and @($diff.files[0].warnings).Count -ge 1 -and $diff.files[1].state -eq 'ausente') 'vscode-diff flags a key before it reaches the public repo'
}
if (Get-Command code -ErrorAction SilentlyContinue) {
    $out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action vscode-apply | Out-String
    $applied = (Get-FileHash "$temp\Code\User\settings.json").Hash -eq (Get-FileHash "$PSScriptRoot\vscode\settings.json").Hash
    Assert ($applied -and (Test-Path "$temp\Code\User\settings.json.bak")) 'vscode-apply copies the repo settings and keeps a .bak'
}
$env:APPDATA = $appData
Remove-Item $temp -Recurse -ErrorAction SilentlyContinue

# Uninstalling: what counts as a leftover, and what is never touched. Everything here is scratch.
. "$PSScriptRoot\uninstall.ps1"
# Uninstalling Microsoft.PowerShell offered the keys and folder of Windows PowerShell itself.
foreach ($path in 'HKLM:\SOFTWARE\Microsoft\PowerShell', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\PowerShell', 'HKLM:\SOFTWARE/Microsoft/PowerShell') {
    Assert (-not (Test-Leftover 'registro' $path @())) "$path is never a leftover"
}
Assert (-not (Test-LeftoverName 'PowerShell') -and -not (Test-LeftoverName 'WindowsPowerShell')) 'a PowerShell folder is never a leftover'
# GetFullPath: TEMP may be a short 8.3 name (GitHub runner), which the leftover gate refuses.
$box = Join-Path ([IO.Path]::GetFullPath($env:TEMP)) "pc-config-leftovers-$PID"
$key = 'HKCU:\Software\PcConfigTests\Leftover'
foreach ($dir in 'program\PcTool', 'program\Other', 'program\Microsoft', 'program\Shared', 'data\Vendor\PcTool', 'data\PcToolKept', 'menu', 'real') {
    New-Item -ItemType Directory -Force "$box\$dir" | Out-Null
}
New-Item -Force "$key\reg\PcTool", "$key\arp\other" | Out-Null
Set-ItemProperty "$key\arp\other" InstallLocation "$box\program\Shared"
Set-Content "$box\real\tool.exe" 'x'
$com = New-Object -ComObject WScript.Shell
foreach ($pair in @(@('menu\PcTool.lnk', "$box\gone.exe"), @('menu\PcToolKept.lnk', "$box\real\tool.exe"))) {
    $link = $com.CreateShortcut("$box\$($pair[0])"); $link.TargetPath = $pair[1]; $link.Save()
}
$LeftoverRoots = @(
    @{ kind = 'pasta'; path = "$box\program"; data = $false; admin = $true }
    @{ kind = 'pasta'; path = "$box\data"; data = $true; admin = $false }
    @{ kind = 'atalho'; path = "$box\menu"; data = $false; admin = $false }
    @{ kind = 'registro'; path = "$key\reg"; data = $true; admin = $false }
)
$ArpKeys = @("$key\arp")
# The name comes from the uninstall entry that goes away, not from the id.
New-Item -Force "$key\arp\{11111111-2222-3333-4444-555555555555}" | Out-Null
Set-ItemProperty -LiteralPath "$key\arp\{11111111-2222-3333-4444-555555555555}" DisplayName 'PcTool 2.0.1 (x64)'
$print = Get-Footprint 'winget' 'Vendor.pctool-cli'
Remove-Item -LiteralPath "$key\arp\{11111111-2222-3333-4444-555555555555}"
$seen = Resolve-Footprint $print
Assert (($seen.names -join ',') -eq 'PcTool,pctool-cli' -and $seen.vendor -eq 'Vendor') "the removed uninstall entry names the app, without version or architecture ($($seen.names -join ','))"
Assert ((Resolve-Footprint (Get-Footprint 'winget' 'DBeaver.DBeaver.Community')).names -notcontains 'Community') 'the edition of an id is never taken for the app'
$found = @(Find-Leftover $print)
$paths = @($found | ForEach-Object { $_.path }) | Sort-Object
$expected = @("$box\data\Vendor\PcTool", "$box\menu\PcTool.lnk", "$box\program\PcTool", "$key\reg\PcTool") | Sort-Object
Assert (($paths -join '|') -eq ($expected -join '|')) "leftovers are the folder, the vendor folder, the dead shortcut and the key ($($paths -join ', '))"
$entries = @(Get-ArpEntry)
Assert (-not (Test-Leftover 'pasta' "$box\program\Microsoft" $entries)) 'a generic folder name is never a leftover'
Assert (-not (Test-Leftover 'pasta' "$box\program\Shared" $entries)) 'a folder an installed program uses is never a leftover'
Assert (-not (Test-Leftover 'pasta' "$box\real" $entries) -and -not (Test-Leftover 'pasta' "$box\program" $entries) -and
    -not (Test-Leftover 'pasta' $env:SystemRoot $entries) -and -not (Test-Leftover 'pasta' "$box\program\Other\..\PcTool" $entries)) 'nothing outside the known places is removable'
cmd.exe /c mklink /J "$box\data\PcJunction" "$box\real" | Out-Null
Assert (-not (Test-Leftover 'pasta' "$box\data\PcJunction" $entries)) 'a junction is never removed'
Save-Leftover $found "$box\leftovers.json"
Assert (@(Read-Leftover "$box\leftovers.json").Count -eq 4) 'the scan is read back as a list'
$recycled = @()
function Move-ToRecycleBin($path) { $script:recycled += $path; Remove-Item -LiteralPath $path -Recurse -Force }
foreach ($item in Read-Leftover "$box\leftovers.json") { $null = Remove-Leftover $item "$box\backup" }
Assert ($recycled.Count -eq 3 -and -not (Test-Path "$key\reg\PcTool") -and @(Get-ChildItem "$box\backup\*.reg").Count -eq 1) 'files go to the recycle bin and the key is exported before it is deleted'
$refused = try { $null = Remove-Leftover ([pscustomobject]@{ kind = 'pasta'; path = "$box\program\Microsoft" }) "$box\backup"; $false } catch { $true }
Assert ($refused -and (Test-Path "$box\program\Microsoft")) 'removing checks the gate again'
[IO.Directory]::Delete("$box\data\PcJunction")
Remove-Item $box -Recurse -Force
Remove-Item 'HKCU:\Software\PcConfigTests' -Recurse -Force -ErrorAction SilentlyContinue
# A queue the app asked to stop runs no further item.
$local = $env:LOCALAPPDATA; $env:LOCALAPPDATA = Join-Path $env:TEMP "pc-config-cancel-$PID"
New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\pc-config" | Out-Null
Set-Content "$env:LOCALAPPDATA\pc-config\cancel" ''
$out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action update -Items 'choco:pc-config-nao-existe' | Out-String
Assert (($out -match '"cancelled":true') -and ($out -notmatch '"status"')) 'a cancelled queue starts nothing more'
Remove-Item $env:LOCALAPPDATA -Recurse -Force
$env:LOCALAPPDATA = $local
foreach ($case in @(@('uninstall', 'winget:a&calc'), @('clean', '..\..\Windows'))) {
    $out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\engine.ps1" -Action $case[0] -Items $case[1] | Out-String
    Assert (($LASTEXITCODE -eq 1) -and ($out -match 'item invalido')) "engine.ps1 refuses $($case[0]) of $($case[1])"
}

# extras.ps1: a download that does not match the pinned hash is discarded and nothing runs.
$box = Join-Path ([IO.Path]::GetFullPath($env:TEMP)) "pc-config-extras-$PID"
$fake = "$box\server\fursonek\smooth\releases\download\v0.6.0"
New-Item -ItemType Directory -Force $fake | Out-Null
Set-Content "$fake\smooth.exe" 'tampered'
$out = & $shell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\extras.ps1" -Testar smooth -Pasta "$box\apps" -Origem ([Uri]"$box\server").AbsoluteUri | Out-String
Assert (($LASTEXITCODE -eq 1) -and ($out -match 'SHA256') -and -not (Get-ChildItem "$box\apps\smooth")) 'extras.ps1 discards a download with the wrong hash'
Remove-Item $box -Recurse -Force

if ($failed) { Write-Host "`n$failed falha(s)" -ForegroundColor Red; exit 1 }
Write-Host "`nTudo ok" -ForegroundColor Green
exit 0
