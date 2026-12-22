# Read and write the choices of the "settings" list of tweaks.json, the taskbar auto-hide and the
# tray icons of installed apps. Dot-source: . "$PSScriptRoot\personalize.ps1"
# Used by engine.ps1. Messages have no accents (5.1 reads this as ANSI).
. "$PSScriptRoot\tweaks.ps1"

$TrayKey = 'HKCU:\Control Panel\NotifyIconSettings'
# Windows 11 ignores the registry policies for its own tray icons, so those go through a
# Windhawk mod: settings live under HKLM and writing them needs admin.
$ModRoot = 'HKLM:\SOFTWARE\Windhawk\Engine\Mods'

function Get-Setting { (Get-TweakCatalog).settings }

# The official way to read and switch auto-hide: immediate, no binary registry blob, no restart.
function Initialize-AppBar {
    if ('PcConfig.AppBar' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace PcConfig {
    public static class AppBar {
        [StructLayout(LayoutKind.Sequential)]
        public struct Data { public int cbSize; public IntPtr hWnd; public uint message; public uint edge; public int left, top, right, bottom; public IntPtr lParam; }
        [DllImport("shell32.dll")] static extern IntPtr SHAppBarMessage(uint message, ref Data data);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string name, string title);
        static Data New() { var d = new Data(); d.cbSize = Marshal.SizeOf(typeof(Data)); d.hWnd = FindWindow("Shell_TrayWnd", null); return d; }
        public static bool GetAutoHide() { var d = New(); return ((long)SHAppBarMessage(4, ref d) & 1) != 0; }
        public static void SetAutoHide(bool on) { var d = New(); d.lParam = (IntPtr)(on ? 1 : 2); SHAppBarMessage(10, ref d); }
        // 0 left, 1 top, 2 right, 3 bottom
        public static int Edge() { var d = New(); SHAppBarMessage(5, ref d); return (int)d.edge; }
    }
}
'@
}

function Get-TaskbarAutoHide { Initialize-AppBar; [PcConfig.AppBar]::GetAutoHide() }
function Set-TaskbarAutoHide($on) { Initialize-AppBar; [PcConfig.AppBar]::SetAutoHide($on) }

function Test-SettingAvailable($setting) { -not $setting.mod -or (Test-Path "$ModRoot\$($setting.mod)") }

function Get-SettingValue($setting) {
    if ($setting.special -eq 'autohide') { return [int](Get-TaskbarAutoHide) }
    $path = if ($setting.mod) { "$ModRoot\$($setting.mod)\Settings" } else { $setting.path }
    $value = Get-RegValue $path $setting.name
    if ($null -eq $value) { $setting.default } else { $value }
}

# $true when the value reads back as asked. No backup: every choice is one of the list, so the
# previous one can be picked again.
function Set-SettingValue($setting, $value) {
    if (@($setting.options | ForEach-Object { $_.value }) -notcontains $value) { throw "valor invalido para $($setting.id)" }
    if ($setting.special -eq 'autohide') {
        Set-TaskbarAutoHide ([bool]$value)
        Start-Sleep -Milliseconds 500
    } elseif ($setting.mod) {
        if (-not (Test-SettingAvailable $setting)) { throw "instale no Windhawk o mod $($setting.mod)" }
        Set-Reg "$ModRoot\$($setting.mod)\Settings" $setting.name $value
        # The engine reloads a mod when this timestamp changes.
        Set-Reg "$ModRoot\$($setting.mod)" 'SettingsChangeTime' ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())
    } else {
        Set-Reg $setting.path $setting.name $value
    }
    (Get-SettingValue $setting) -eq $value
}

# Explorer writes some folders as GUIDs.
$KnownFolders = @{
    '{6D809377-6AF0-444B-8957-A3773F02200E}' = $env:ProgramW6432
    '{7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E}' = ${env:ProgramFiles(x86)}
    '{F38BF404-1D43-42F2-9305-67DE0B28FC23}' = $env:SystemRoot
    '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}' = "$env:SystemRoot\System32"
}
function Resolve-TrayPath($path) {
    if ($path -match '^(\{[0-9A-F-]+\})\\(.*)$' -and $KnownFolders[$Matches[1]]) { return Join-Path $KnownFolders[$Matches[1]] $Matches[2] }
    $path
}

# The name Windows shows for the program, not the file name.
function Get-TrayName($path) {
    $info = [Diagnostics.FileVersionInfo]::GetVersionInfo($path)
    $name = @($info.FileDescription, $info.ProductName, [IO.Path]::GetFileNameWithoutExtension($path)) |
        Where-Object { "$_".Trim() } | Select-Object -First 1
    "$name".Trim() -replace '\.(Root|exe|dll)$', ''
}

# The registry remembers every icon ever shown: old versions and uninstalled programs are left out.
function Get-TrayIcon($key = $TrayKey) {
    $running = @{}
    foreach ($process in Get-Process) { if ($process.Path) { $running[$process.Path] = $true } }
    $icons = foreach ($item in Get-ChildItem -LiteralPath $key -ErrorAction SilentlyContinue) {
        $path = Resolve-TrayPath "$($item.GetValue('ExecutablePath'))"
        # explorer.exe holds icons of Windows itself (safely remove hardware and the like).
        if (-not $path -or -not (Test-Path -LiteralPath $path) -or (Split-Path $path -Leaf) -eq 'explorer.exe') { continue }
        [pscustomobject]@{
            name = Get-TrayName $path; key = $item.PSPath; shown = [int]($item.GetValue('IsPromoted') -eq 1)
            running = $running.ContainsKey($path); image = $item.GetValue('IconSnapshot')
        }
    }
    @($icons | Group-Object name | Sort-Object Name | ForEach-Object {
        # The icon of the copy that is open, when one is.
        $image = @($_.Group | Sort-Object running -Descending | Where-Object { $_.image })[0].image
        [pscustomobject]@{
            name = $_.Name; shown = [int](@($_.Group | Where-Object { $_.shown }).Count -gt 0); keys = @($_.Group.key)
            running = [bool](@($_.Group | Where-Object { $_.running }).Count)
            icon = $(if ($image) { "data:image/png;base64,$([Convert]::ToBase64String([byte[]]$image))" } else { $null })
        }
    })
}

function Set-TrayIcon($name, $shown, $key = $TrayKey) {
    $icon = Get-TrayIcon $key | Where-Object { $_.name -ceq $name }
    if (-not $icon -or $shown -notin 0, 1) { throw "icone invalido: $name" }
    foreach ($path in $icon.keys) { Set-Reg $path 'IsPromoted' $shown }
}

# Some choices are only read when the shell starts. Windows usually starts it again by itself.
function Restart-Explorer {
    # Auto-hide is only saved when the shell closes cleanly, which this is not.
    $hidden = Get-TaskbarAutoHide
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
    foreach ($try in 1..20) {
        Set-TaskbarAutoHide $hidden
        if ((Get-TaskbarAutoHide) -eq $hidden) { break }   # the new taskbar may not exist yet
        Start-Sleep -Milliseconds 500
    }
}
