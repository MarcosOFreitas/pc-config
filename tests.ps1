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

# Every run of the old debloat.ps1 created one more "Ultimate Performance" copy.
Assert (Select-String -Path "$PSScriptRoot\tweaks.ps1" -Pattern 'duplicatescheme \$UltimateTemplate \$OurPlan' -Quiet) 'the power plan copy has a fixed id'

# Windows PowerShell 5.1 reads UTF-8 without BOM as ANSI: accented names came out broken.
foreach ($n in 'engine', 'install') {
    $reads = @(Select-String -Path "$PSScriptRoot\$n.ps1" -Pattern 'Get-Content .*apps\.json')
    Assert (($reads.Count -gt 0) -and -not ($reads | Where-Object { $_.Line -notmatch '-Encoding UTF8' })) "$n.ps1 reads apps.json as UTF-8"
}

# Apply, detect and undo on scratch keys (HKCU, no admin): undo restores what was there before.
. "$PSScriptRoot\tweaks.ps1"
$scratch = 'HKCU:\Software\PcConfigTests\Tweak'
$backup = Join-Path $env:TEMP 'pc-config-tests\backup.json'
Set-Reg $scratch old 5
$sample = [pscustomobject]@{ id = 'sample'; registry = @(
        [pscustomobject]@{ path = $scratch; name = 'old'; value = 1 }
        [pscustomobject]@{ path = $scratch; name = 'new'; value = 'x'; type = 'String' }
        [pscustomobject]@{ path = "$scratch\Sub"; name = '(default)'; value = ''; type = 'String'; removeKey = "$scratch\Sub" }
    )
}
Assert ((Test-Tweak $sample) -eq $false) 'a tweak that is not applied is detected'
Assert ((Invoke-Tweak $sample 'apply' $backup) -eq 'ok' -and (Test-Tweak $sample) -eq $true) 'apply makes the tweak detected'
Assert ((Invoke-Tweak $sample 'apply' $backup) -eq 'ja') 'applying twice does nothing'
$null = Invoke-Tweak $sample 'undo' $backup
$key = Get-Item -LiteralPath $scratch
Assert (((Get-RegValue $scratch 'old') -eq 5) -and ($key.GetValueNames() -notcontains 'new') -and -not (Test-Path "$scratch\Sub")) 'undo restores the old value and removes what apply created'

# Undo of something that is neither applied nor saved must not write the Windows default.
Set-Reg $scratch old 7
Assert ((Invoke-Tweak $sample 'undo' $backup) -eq 'nada' -and (Get-RegValue $scratch 'old') -eq 7) 'undo leaves alone what was never applied'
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
    Assert (Select-String -Path "$PSScriptRoot\$n.ps1" -Pattern 'lib\.ps1' -Quiet) "$n.ps1 uses the shared Set-Reg from lib.ps1"
}
. "$PSScriptRoot\lib.ps1"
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
Assert (Select-String -Path "$PSScriptRoot\sandbox.ps1" -Pattern 'winget install --id \$id --exact --source winget' -Quiet) 'sandbox.ps1 installs prerequisites from the winget source'

# Engine: ids outside the fixed lists are refused; private lines are flagged before an export.
foreach ($case in @(@('font', 'Comic'), @('extensions', 'evil.extension'))) {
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

if ($failed) { Write-Host "`n$failed falha(s)" -ForegroundColor Red; exit 1 }
Write-Host "`nTudo ok" -ForegroundColor Green
exit 0
