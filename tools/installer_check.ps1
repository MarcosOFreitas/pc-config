<#
.SYNOPSIS
  Installs the app with its installer, opens it, updates it and uninstalls it. Changes the
  machine, so it only runs inside Windows Sandbox (build first: cd app; npm run tauri build):
  .\sandbox.ps1 -Passos instalador
#>
if ($env:USERNAME -ne 'WDAGUtilityAccount') { Write-Host 'x so roda no Windows Sandbox.' -ForegroundColor Red; exit 1 }
$ErrorActionPreference = 'Continue'
$setup = Get-ChildItem 'C:\src\app\src-tauri\target\release\bundle\nsis\*-setup.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $setup) { Write-Host 'x instalador nao encontrado: rode npm run tauri build em app.'; exit 1 }

$failed = @()
function Test-That($name, $ok) {
    Write-Host ('  {0} {1}' -f $(if ($ok) { 'ok   ' } else { 'FALHA' }), $name)
    if (-not $ok) { $script:failed += $name }
}
function Save-Screen($name) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $area = [Windows.Forms.Screen]::PrimaryScreen.Bounds
    $image = New-Object Drawing.Bitmap $area.Width, $area.Height
    $graphics = [Drawing.Graphics]::FromImage($image)
    $graphics.CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
    $image.Save("C:\out\$name.png")
    $graphics.Dispose(); $image.Dispose()
}
function Stop-App { Get-Process pc-config -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3 }

# A new machine has no scripts folder: the installed app has to create it.
$root = "$HOME\pc-config"
Set-Location $env:TEMP
Remove-Item $root -Recurse -Force
$dir = "$env:LOCALAPPDATA\PC-Config"
$exe = "$dir\pc-config.exe"
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\PC-Config'
$shortcut = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\PC-Config.lnk"

Write-Host "==> instalar $($setup.Name)"
try { $code = (Start-Process $setup.FullName '/S' -Wait -PassThru -ErrorAction Stop).ExitCode }
catch {
    # Smart App Control refuses unsigned programs outright: nothing below could be tested.
    Write-Host "instalador: NAO TESTADO, o Windows bloqueou o arquivo: $($_.Exception.Message)"
    exit 1
}
Test-That "instalador saiu com 0 ($code)" ($code -eq 0)
Test-That 'executavel instalado' (Test-Path $exe)
Test-That 'atalho no menu Iniciar' (Test-Path $shortcut)
Test-That 'entrada em Aplicativos instalados' (Test-Path $key)

Write-Host '==> abrir'
Start-Process $exe
Start-Sleep 45
Test-That 'app segue aberto' ([bool](Get-Process pc-config -ErrorAction SilentlyContinue))
foreach ($file in 'engine.ps1', 'lib.ps1', 'apps.json', 'tweaks.json', 'themes\schemes.json', 'vscode\extensions.txt', 'windhawk\mods.json') {
    Test-That "copiou $file" (Test-Path "$root\$file")
}
Save-Screen 'instalado'
$tweaks = powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$root\engine.ps1" -Action tweaks | Out-String
Test-That 'motor instalado responde' ($tweaks -match '"tweaks"')

Write-Host '==> versao nova por cima'
Stop-App
Set-Content "$root\engine.ps1" '# velho'
Add-Content "$root\apps.json" ' '
$mine = (Get-FileHash "$root\apps.json").Hash
Start-Process $exe
Start-Sleep 20
Test-That 'script antigo atualizado' ((Get-Content "$root\engine.ps1" -TotalCount 1) -ne '# velho')
Test-That 'copia .bak do script' (Test-Path "$root\engine.ps1.bak")
Test-That 'apps.json do usuario mantido' ((Get-FileHash "$root\apps.json").Hash -eq $mine)

Write-Host '==> desinstalar'
Stop-App
$code = (Start-Process "$dir\uninstall.exe" '/S' -Wait -PassThru).ExitCode
Start-Sleep 10   # the uninstaller copies itself out and returns first
Test-That "desinstalador saiu com 0 ($code)" ($code -eq 0)
Test-That 'executavel removido' (-not (Test-Path $exe))
Test-That 'atalho removido' (-not (Test-Path $shortcut))
Test-That 'entrada removida' (-not (Test-Path $key))
Test-That 'pasta dos scripts mantida' (Test-Path "$root\apps.json")

if ($failed) { Write-Host "instalador: FALHOU ($($failed -join '; '))"; exit 1 }
Write-Host 'instalador: tudo ok'
exit 0
