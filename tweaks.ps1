# Detect, apply and undo the tweaks of tweaks.json. Dot-source: . "$PSScriptRoot\tweaks.ps1"
# Used by debloat.ps1, windows.ps1 and engine.ps1. Messages have no accents (5.1 reads this as ANSI).
. "$PSScriptRoot\lib.ps1"

$UltimateTemplate = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
$OurPlan = '9c1f5a3e-7d2b-4c8a-b6e4-50c0f1a7e001'   # fixed id: one copy, however many runs
$HighPlan = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$BalancedPlan = '381b4222-f694-41f0-9685-ff5bb260df2e'
$DefaultBackup = Join-Path $env:APPDATA 'pc-config\tweaks-backup.json'

function Get-TweakCatalog {
    Get-Content "$PSScriptRoot\tweaks.json" -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
}
function Get-Tweak { (Get-TweakCatalog).tweaks }

# Needs admin. Windows creates one point per 24h and drops the rest with only a warning, so
# the answer comes from the list of points, not from the command.
function New-RestorePoint {
    $last = { Get-ComputerRestorePoint -ErrorAction SilentlyContinue | Select-Object -Last 1 }
    $before = & $last
    $problem = ''
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        Checkpoint-Computer -Description 'PC-Config' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningAction SilentlyContinue
    } catch { $problem = "$_" }
    $after = & $last
    if ($after -and (-not $before -or $after.SequenceNumber -ne $before.SequenceNumber)) {
        return @{ created = $true; message = "ponto de restauracao $($after.SequenceNumber) criado" }
    }
    $message = if ($problem) { "ponto de restauracao nao criado: $problem" }
    elseif ($after) {
        $when = [Management.ManagementDateTimeConverter]::ToDateTime($after.CreationTime).ToString('dd/MM HH:mm')
        "o Windows cria um ponto de restauracao por 24h; o ultimo e de $when ($($after.Description))"
    } else { 'o Windows nao criou o ponto: confira a Protecao do Sistema' }
    @{ created = $false; message = $message }
}

function Test-Elevated {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-RegEntry($entry) {
    $name = if ($entry.name -eq '(default)') { '' } else { $entry.name }
    $key = Get-Item -LiteralPath $entry.path -ErrorAction SilentlyContinue
    if (-not $key -or $key.GetValueNames() -notcontains $name) { return @{ key = [bool]$key; exists = $false } }
    @{ key = $true; exists = $true; value = $key.GetValue($name); kind = "$($key.GetValueKind($name))" }
}

# powercfg prints localized text: the last two 0x values are always the AC and DC indexes.
function Get-PowerIndex($scheme, $subgroup, $setting) {
    $found = [regex]::Matches((powercfg /qh $scheme $subgroup $setting 2>$null | Out-String), '0x[0-9a-fA-F]{8}')
    if ($found.Count -ge 2) { [Convert]::ToInt64($found[$found.Count - 2].Value, 16) }
}
function Get-ActivePlan {
    if ((powercfg /getactivescheme | Out-String) -match '[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}') { $Matches[0] }
}

# Store apps, read once. Elevated also sees other users and what new accounts would get.
function Test-AppxPresent($name) {
    if ($null -eq $script:AppxNames) {
        if (Test-Elevated) {
            $script:AppxNames = @(Get-AppxPackage -AllUsers | ForEach-Object Name) + @(Get-AppxProvisionedPackage -Online | ForEach-Object DisplayName)
        } else { $script:AppxNames = @(Get-AppxPackage | ForEach-Object Name) }
    }
    $script:AppxNames -contains $name
}

# $true applied, $false not applied, $null cannot tell on this machine.
function Test-Tweak($tweak) {
    foreach ($entry in $tweak.registry) {
        $now = Get-RegEntry $entry
        if (-not $now.exists -or "$($now.value)" -ne "$($entry.value)") { return $false }
    }
    foreach ($service in $tweak.services) {
        $now = Get-Service $service.name -ErrorAction SilentlyContinue
        if ($now -and "$($now.StartType)" -ne 'Disabled') { return $false }
    }
    if ($tweak.appx -and (Test-AppxPresent $tweak.appx)) { return $false }
    foreach ($variable in $tweak.env) {
        if ([Environment]::GetEnvironmentVariable($variable.name, 'User') -ne $variable.value) { return $false }
    }
    foreach ($power in $tweak.power) {
        $now = Get-PowerIndex 'SCHEME_CURRENT' $power.subgroup $power.setting
        if ($null -eq $now) { return $null }
        if ($now -ne $power.value) { return $false }
    }
    if ($tweak.plan) {
        $personality = Get-PowerIndex 'SCHEME_CURRENT' 'SUB_NONE' 'PERSONALITY'
        if ($null -eq $personality) { return $null }
        if ($personality -ne 1) { return $false }   # 1 = high performance, ultimate copies included
    }
    return $true
}

function Get-TweakPrevious($tweak) {
    @{
        registry = @($tweak.registry | Where-Object { $_ } | ForEach-Object { Get-RegEntry $_ })
        services = @($tweak.services | Where-Object { $_ } | ForEach-Object { "$((Get-Service $_.name -ErrorAction SilentlyContinue).StartType)" })
        env      = @($tweak.env | Where-Object { $_ } | ForEach-Object { @{ value = [Environment]::GetEnvironmentVariable($_.name, 'User') } })
        power    = @($tweak.power | Where-Object { $_ } | ForEach-Object { Get-PowerIndex 'SCHEME_CURRENT' $_.subgroup $_.setting })
        scheme   = "$(if ($tweak.power) { Get-ActivePlan })"   # power values belong to one plan
        plan     = "$(if ($tweak.plan) { Get-ActivePlan })"
    }
}

function Set-Tweak($tweak) {
    foreach ($entry in $tweak.registry) {
        $type = if ($entry.type) { $entry.type } else { 'DWord' }
        Set-Reg $entry.path $entry.name $entry.value $type
    }
    foreach ($service in $tweak.services) {
        Stop-Service $service.name -Force -ErrorAction SilentlyContinue
        Set-Service $service.name -StartupType Disabled -ErrorAction SilentlyContinue
    }
    if ($tweak.appx) {
        Get-AppxPackage -AllUsers -Name $tweak.appx | Remove-AppxPackage -AllUsers -ErrorAction SilentlyContinue
        Get-AppxProvisionedPackage -Online | Where-Object DisplayName -eq $tweak.appx |
            Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
        $script:AppxNames = $null
    }
    foreach ($variable in $tweak.env) { [Environment]::SetEnvironmentVariable($variable.name, $variable.value, 'User') }
    foreach ($power in $tweak.power) { powercfg /setacvalueindex SCHEME_CURRENT $power.subgroup $power.setting $power.value }
    if ($tweak.power) { powercfg /setactive SCHEME_CURRENT }
    if ($tweak.plan) {
        if (-not (powercfg /list | Select-String $OurPlan)) { powercfg -duplicatescheme $UltimateTemplate $OurPlan 2>$null | Out-Null }
        powercfg /setactive $OurPlan 2>$null
        if ($LASTEXITCODE) { powercfg /setactive $HighPlan }
    }
}

# Puts back what was saved; without a saved value, the Windows default.
function Reset-Tweak($tweak, $previous) {
    $i = 0
    foreach ($entry in $tweak.registry) {
        $old = if ($previous) { @($previous.registry)[$i] }; $i++
        if ($old -and $old.exists) { Set-Reg $entry.path $entry.name $old.value $old.kind; continue }
        if ($entry.removeKey -and (-not $old -or -not $old.key)) {
            if (Test-Path -LiteralPath $entry.removeKey) { Remove-Item -LiteralPath $entry.removeKey -Recurse -ErrorAction Stop }
        } elseif ((Get-RegEntry $entry).exists) {
            Remove-ItemProperty -LiteralPath $entry.path -Name $entry.name -ErrorAction Stop
        }
    }
    $i = 0
    foreach ($service in $tweak.services) {
        $start = if ($previous) { @($previous.services)[$i] }; $i++
        if (-not $start) { $start = $service.default }
        Set-Service $service.name -StartupType $start -ErrorAction SilentlyContinue
        if ($start -eq 'Automatic') { Start-Service $service.name -ErrorAction SilentlyContinue }
    }
    $i = 0
    foreach ($variable in $tweak.env) {
        $old = if ($previous) { @($previous.env)[$i].value }; $i++
        [Environment]::SetEnvironmentVariable($variable.name, $old, 'User')   # $null removes it
    }
    $i = 0
    foreach ($power in $tweak.power) {
        $old = if ($previous) { @($previous.power)[$i] }; $i++
        if ($null -eq $old) { $old = $power.default }
        # Back into the plan they were read from: the batch may have switched plans since.
        $scheme = if ($previous -and $previous.scheme) { $previous.scheme } else { 'SCHEME_CURRENT' }
        powercfg /setacvalueindex $scheme $power.subgroup $power.setting $old
    }
    if ($tweak.power) { powercfg /setactive SCHEME_CURRENT }
    if ($tweak.plan) {
        $plan = if ($previous -and $previous.plan) { $previous.plan } else { $BalancedPlan }
        powercfg /setactive $plan
    }
}

# Set-Reg only warns and Set-Service is quiet when Windows refuses: read everything back.
function Test-Restored($tweak, $previous) {
    $i = 0
    foreach ($entry in $tweak.registry) {
        $old = if ($previous) { @($previous.registry)[$i] }; $i++
        $now = Get-RegEntry $entry
        if ($old -and $old.exists) { if (-not $now.exists -or "$($now.value)" -ne "$($old.value)") { return $false } }
        elseif ($now.exists) { return $false }
    }
    $i = 0
    foreach ($service in $tweak.services) {
        $start = if ($previous) { @($previous.services)[$i] }; $i++
        if (-not $start) { $start = $service.default }
        $now = Get-Service $service.name -ErrorAction SilentlyContinue
        if ($now -and "$($now.StartType)" -ne $start) { return $false }
    }
    $i = 0
    foreach ($variable in $tweak.env) {
        $old = if ($previous) { @($previous.env)[$i].value }; $i++
        if ([Environment]::GetEnvironmentVariable($variable.name, 'User') -ne $old) { return $false }
    }
    $i = 0
    foreach ($power in $tweak.power) {
        $old = if ($previous) { @($previous.power)[$i] }; $i++
        if ($null -eq $old) { $old = $power.default }
        $scheme = if ($previous -and $previous.scheme) { $previous.scheme } else { 'SCHEME_CURRENT' }
        $now = Get-PowerIndex $scheme $power.subgroup $power.setting
        if ($null -ne $now -and $now -ne $old) { return $false }
    }
    if ($tweak.plan) {
        $plan = if ($previous -and $previous.plan) { $previous.plan } else { $BalancedPlan }
        if ((Get-ActivePlan) -ne $plan) { return $false }
    }
    $true
}

function Read-TweakBackup($path) {
    $saved = @{}
    if (Test-Path $path) {
        $json = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($item in $json.PSObject.Properties) { $saved[$item.Name] = $item.Value }
    }
    $saved
}
function Write-TweakBackup($path, $saved) {
    New-Item -ItemType Directory -Force (Split-Path $path) -ErrorAction Stop | Out-Null
    Set-Content $path ($saved | ConvertTo-Json -Depth 6) -Encoding UTF8 -ErrorAction Stop
}

# Returns 'ok', 'ja' (already applied), 'bloqueado' (Windows refused), 'sem-desfazer' or 'nada'.
function Invoke-Tweak($tweak, $action, $backup = $DefaultBackup) {
    if ($action -eq 'apply') {
        if ((Test-Tweak $tweak) -eq $true) { return 'ja' }
        # Saved first: a change that fails half way can still be undone. Only the first time: a
        # second apply would save the half-changed state over the original.
        $saved = Read-TweakBackup $backup
        if (-not $saved.ContainsKey($tweak.id)) {
            $saved[$tweak.id] = Get-TweakPrevious $tweak
            Write-TweakBackup $backup $saved
        }
        Set-Tweak $tweak
        if ((Test-Tweak $tweak) -eq $false) { return 'bloqueado' }
        return 'ok'
    }
    if ($tweak.appx) { return 'sem-desfazer' }   # reinstall from the Store
    $saved = Read-TweakBackup $backup
    # Neither saved nor applied: the Windows default could overwrite a choice of the user.
    if (-not $saved.ContainsKey($tweak.id) -and (Test-Tweak $tweak) -ne $true) { return 'nada' }
    Reset-Tweak $tweak $saved[$tweak.id]
    if (-not (Test-Restored $tweak $saved[$tweak.id])) { return 'bloqueado' }   # the backup stays for another try
    if ($saved.ContainsKey($tweak.id)) { $saved.Remove($tweak.id); Write-TweakBackup $backup $saved }
    return 'ok'
}

# Used by debloat.ps1 and windows.ps1: apply every tweak that lists the script.
function Invoke-TweakSet($script) {
    $marks = @{ ok = '+'; ja = '='; bloqueado = '!'; falhou = 'x' }
    foreach ($tweak in Get-Tweak | Where-Object { $_.scripts -contains $script }) {
        $result = try { Invoke-Tweak $tweak 'apply' } catch { Write-Warning "$($tweak.id): $_"; 'falhou' }
        Write-Host "  $($marks[$result]) $($tweak.title)"
    }
}
