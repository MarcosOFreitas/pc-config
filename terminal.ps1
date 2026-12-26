# Terminal preferences, pwsh profile and Windows Terminal. Dot-source: . "$PSScriptRoot\terminal.ps1"
# Used by shell.ps1, profile.ps1 and engine.ps1. Messages have no accents (5.1 reads this as ANSI).
. "$PSScriptRoot\lib.ps1"

# The user's own file, outside the repo: profile.ps1 reads it.
$TerminalPrefsPath = Join-Path $env:APPDATA 'pc-config\terminal.json'
$ProfileTarget = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\Microsoft.PowerShell_profile.ps1'
$WtSettingsPath = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"

# Starts with a letter, digit or _: "." and ".." would hit the root of the Alias: drive.
$AliasNamePattern = '^[A-Za-z0-9_][A-Za-z0-9_.-]{0,31}\z'
$NerdFonts = 'Meslo', 'CascadiaCode', 'JetBrainsMono', 'FiraCode', 'Hack'   # names of `oh-my-posh font install`
# One regular file of each, from a fixed release, to show a font before installing it. A file
# that does not match its hash is not used: the app's window parses it.
$FontFilesUrl = 'https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.4.0/patched-fonts'
$FontFiles = @{
    Meslo         = 'Meslo/S/Regular/MesloLGSNerdFont-Regular.ttf', '44ae9b687639c1529ecd01e5d0ae8d98f3b30cb20b02bbe4e6d9fb474c8dee36'
    CascadiaCode  = 'CascadiaCode/CaskaydiaCoveNerdFont-Regular.ttf', '701d7ec08f58f07251c1758361c5d1ab57ba0a867dd378cbb0fa52e1d2beccad'
    JetBrainsMono = 'JetBrainsMono/Ligatures/Regular/JetBrainsMonoNerdFont-Regular.ttf', '0ec29a68b539ece7078fc714cebff0c0accb2f4948f8f7963d9f5e86633b12d9'
    FiraCode      = 'FiraCode/Regular/FiraCodeNerdFont-Regular.ttf', '29b619655612cb273e034737408b9508a04beb63c1ddbdfaa9a6846c409c7a2e'
    Hack          = 'Hack/Regular/HackNerdFont-Regular.ttf', '7e6b5d86baee613984b10cef14c8d6aee86c976a3d1cbd87abffd424d6ec4c64'
}
$FontCache = "$env:LOCALAPPDATA\pc-config\fonts"

# The preview file of a font, downloaded once. Throws when it cannot be trusted.
function Get-FontPreview($name, $cache = $FontCache) {
    if ($NerdFonts -cnotcontains $name) { throw "fonte desconhecida: $name" }
    $source, $hash = $FontFiles[$name]
    $file = Join-Path $cache "$name.ttf"
    if (-not (Test-Path $file) -or (Get-FileHash $file).Hash -ne $hash) {
        New-Item -ItemType Directory -Force $cache -ErrorAction Stop | Out-Null
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
        Invoke-WebRequest "$FontFilesUrl/$source" -OutFile "$file.part" -UseBasicParsing -ErrorAction Stop
        if ((Get-FileHash "$file.part").Hash -ne $hash) {
            Remove-Item "$file.part"
            throw 'o arquivo baixado nao confere com o esperado'
        }
        Move-Item "$file.part" $file -Force -ErrorAction Stop
    }
    $file
}
$Delegations = @{
    wt      = '{2EACA947-7F5F-4CFA-BA87-8F7FBEEFBE69}', '{E12CFF52-A866-4C77-9A90-F570A7AA2C6B}'
    auto    = '{00000000-0000-0000-0000-000000000000}', '{00000000-0000-0000-0000-000000000000}'
    conhost = '{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}', '{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}'
}
$ConsoleKey = 'HKCU:\Console\%%Startup'

# Without the file (or with a broken one) these are exactly what profile.ps1 did before.
function Get-TerminalPrefs($path = $TerminalPrefsPath) {
    $prefs = [ordered]@{
        theme = ''; prediction = 'list'; tab = 'MenuComplete'
        historySearch = $true; historySize = 4096; noDuplicates = $true; aliases = @()
    }
    if (Test-Path $path) {
        try {
            $file = Get-Content $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
            foreach ($name in @($prefs.Keys)) { if ($null -ne $file.$name) { $prefs[$name] = $file.$name } }
        } catch { Write-Warning "terminal.json ignorado: $_" }
    }
    $prefs.aliases = @($prefs.aliases | Where-Object { $_.name -match $AliasNamePattern -and $_.command })
    $prefs
}

# Empty = valid. Runs before anything is written.
function Get-PrefsError($prefs) {
    if ($prefs.prediction -notin 'list', 'inline', 'off') { return 'sugestao do historico invalida' }
    if ($prefs.tab -notin 'MenuComplete', 'Complete', 'TabCompleteNext') { return 'comportamento do Tab invalido' }
    $size = $prefs.historySize -as [int]
    if ($null -eq $size -or $size -lt 100 -or $size -gt 100000) { return 'tamanho do historico: de 100 a 100000' }
    $names = @{}
    foreach ($alias in $prefs.aliases) {
        if (-not $alias) { continue }
        if ($alias.name -notmatch $AliasNamePattern) { return "nome de alias invalido: $($alias.name)" }
        if ($names[$alias.name]) { return "alias repetido: $($alias.name)" }
        $names[$alias.name] = $true
        if (-not "$($alias.command)".Trim() -or "$($alias.command)" -match '[\r\n]' -or "$($alias.command)".Length -gt 500) {
            return "comando do alias $($alias.name): uma linha, ate 500 caracteres"
        }
    }
    Get-ThemeError "$($prefs.theme)"
}

# A theme becomes an argument of oh-my-posh: a known name or an existing .omp file.
function Get-ThemeError($theme) {
    if (-not $theme) { return }
    if ($theme -like '*.omp.*') {
        if (-not (Test-Path -LiteralPath $theme)) { return "tema nao encontrado: $theme" }
    } elseif ($theme -notmatch '^[a-z0-9][a-z0-9_.-]*\z') {
        return 'tema: nome do Oh My Posh ou caminho de um arquivo .omp.json'
    } elseif (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
        # A wrong name still exits 0; the prompt itself says it.
        if ((oh-my-posh print primary --config $theme --shell pwsh --plain | Out-String) -match 'CONFIG NOT FOUND') { return "tema desconhecido: $theme" }
    }
}

function Save-TerminalPrefs($prefs, $path = $TerminalPrefsPath) {
    $problem = Get-PrefsError $prefs
    if ($problem) { throw $problem }
    $clean = [ordered]@{
        theme = "$($prefs.theme)"; prediction = $prefs.prediction; tab = $prefs.tab
        historySearch = [bool]$prefs.historySearch; historySize = [int]$prefs.historySize; noDuplicates = [bool]$prefs.noDuplicates
        aliases = @($prefs.aliases | Where-Object { $_ } | ForEach-Object { [ordered]@{ name = $_.name; command = $_.command } })
    }
    New-Item -ItemType Directory -Force (Split-Path $path) -ErrorAction Stop | Out-Null
    if (Test-Path $path) { Copy-Item $path "$path.bak" -Force -ErrorAction Stop }
    Set-Content $path ($clean | ConvertTo-Json -Depth 4) -Encoding UTF8 -ErrorAction Stop
}

function Test-ProfileLinked($root, $target = $ProfileTarget) {
    $script = "$root\profile.ps1" -replace "'", "''"   # as written inside the single quotes
    (Test-Path $target) -and ((Get-Content $target -Raw).Contains($script))
}

# Returns 'ja' or 'ok'. The old profile becomes .bak.
function Connect-Profile($root, $target = $ProfileTarget) {
    if (Test-ProfileLinked $root $target) { return 'ja' }
    New-Item -ItemType Directory -Force (Split-Path $target) -ErrorAction Stop | Out-Null
    if (Test-Path $target) { Copy-Item $target "$target.bak" -Force -ErrorAction Stop }
    # A moved or deleted repo must say what to do, not print an error in every new terminal.
    $script = "$root\profile.ps1" -replace "'", "''"
    Set-Content $target "if (Test-Path -LiteralPath '$script') { . '$script' }`nelse { Write-Warning 'PC-Config: profile.ps1 nao esta mais na pasta do repo. Na pasta nova, rode .\shell.ps1 -SoPerfil.' }" -Encoding utf8 -ErrorAction Stop
    'ok'
}

function Read-WtJson($path) { Get-Content $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json }

# $null when Windows Terminal never ran, or its file cannot be read (comments, in 5.1).
# "return $null": a bare return reaches the app as {} in 5.1.
function Get-WtState($path = $WtSettingsPath) {
    if (-not (Test-Path $path)) { return $null }
    try { $cfg = Read-WtJson $path } catch { return $null }
    $defaults = $cfg.profiles.defaults
    [ordered]@{
        font = "$($defaults.font.face)"; profile = "$($cfg.defaultProfile)"
        # Newer versions also accept one scheme per system theme; that is left alone.
        scheme = $(if ($defaults.colorScheme -is [string]) { $defaults.colorScheme } else { '' })
        size = $(if ($defaults.font.size) { [int]$defaults.font.size } else { 12 })
        schemes = @($cfg.schemes | Where-Object { $_ })
        profiles = @($cfg.profiles.list | Where-Object { $_ -and -not $_.hidden } | ForEach-Object { [ordered]@{ guid = $_.guid; name = $_.name } })
    }
}

# The ones in settings.json, then the ones of themes\schemes.json that are not there.
function Get-ColorScheme($own) {
    $repo = Get-Content "$PSScriptRoot\themes\schemes.json" -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
    $names = @($own | ForEach-Object { $_.name })
    @($own | Where-Object { $_ }) + @($repo | Where-Object { $names -notcontains $_.name })
}

# Empty values are left as they are.
# TODO: rewriting the file drops any comments the user had in settings.json.
function Set-WtSettings($font, $profileGuid, $path = $WtSettingsPath, $scheme = $null, $size = 0) {
    $cfg = Read-WtJson $path
    if ($profileGuid) { $cfg | Add-Member defaultProfile $profileGuid -Force }
    if (-not $cfg.profiles.defaults) { $cfg.profiles | Add-Member defaults ([pscustomobject]@{}) -Force }
    if ($font -or $size) {
        if (-not $cfg.profiles.defaults.font) { $cfg.profiles.defaults | Add-Member font ([pscustomobject]@{}) -Force }
        # Only these fields: weight and the rest stay.
        if ($font) { $cfg.profiles.defaults.font | Add-Member face $font -Force }
        if ($size) { $cfg.profiles.defaults.font | Add-Member size ([int]$size) -Force }
    }
    if ($scheme) {
        $cfg.profiles.defaults | Add-Member colorScheme $scheme.name -Force
        # Windows Terminal only knows its own names; the others have to be written down.
        if ($scheme.builtin -eq $false -and @($cfg.schemes | ForEach-Object { $_.name }) -notcontains $scheme.name) {
            $cfg | Add-Member schemes (@($cfg.schemes | Where-Object { $_ }) + ($scheme | Select-Object * -ExcludeProperty builtin)) -Force
        }
    }
    Copy-Item $path "$path.bak" -Force -ErrorAction Stop
    [IO.File]::WriteAllText($path, ($cfg | ConvertTo-Json -Depth 20))   # UTF-8 without BOM
}

function Get-DefaultTerminal {
    $now = "$(Get-RegValue $ConsoleKey 'DelegationTerminal')"
    $name = $Delegations.Keys | Where-Object { $Delegations[$_][1] -eq $now }
    if ($name) { $name } elseif (-not $now) { 'auto' } else { 'outro' }
}

function Set-DefaultTerminal($name) {
    Set-Reg $ConsoleKey 'DelegationConsole' $Delegations[$name][0] 'String'
    Set-Reg $ConsoleKey 'DelegationTerminal' $Delegations[$name][1] 'String'
}

# Monospaced Nerd Font families. Long names come shortened: "JetBrainsMono NF" / "NFM" (NFP is proportional).
function Select-NerdFont($families) { @($families | Where-Object { $_ -match '(Nerd Font( Mono)?| NFM?)$' }) }

function Get-InstalledNerdFonts {
    Add-Type -AssemblyName System.Drawing
    Select-NerdFont (New-Object Drawing.Text.InstalledFontCollection).Families.Name
}
