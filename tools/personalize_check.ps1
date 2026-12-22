# Sandbox only: applies choices of the Personalizacao tab through engine.ps1 and takes screenshots
# to C:\out, to see which ones this Windows really honours.
if ($env:USERNAME -ne 'WDAGUtilityAccount') { Write-Host 'x So roda no Windows Sandbox.'; exit 1 }
$root = Split-Path $PSScriptRoot
. "$root\personalize.ps1"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

function Save-Screen($name) {
    Start-Sleep -Seconds 8
    $area = [Windows.Forms.Screen]::PrimaryScreen.Bounds
    $image = New-Object Drawing.Bitmap $area.Width, $area.Height
    $graphics = [Drawing.Graphics]::FromImage($image)
    $graphics.CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
    $image.Save("C:\out\$name.png")
    $graphics.Dispose(); $image.Dispose()
    Initialize-AppBar
    Write-Host "tela $name borda=$([PcConfig.AppBar]::Edge()) ocultar=$([PcConfig.AppBar]::GetAutoHide())"
}
function Set-Choice($id, $value) {
    $answer = (@{ id = $id; value = $value } | ConvertTo-Json -Compress) |
        powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$root\engine.ps1" -Action personalize-set
    Write-Host "  $id=$value $answer"
}

Restart-Explorer
Save-Screen 'antes'

Set-Choice 'barra-alinhamento' 0
Set-Choice 'barra-busca' 0
Set-Choice 'barra-segundos' 1
Set-Choice 'area-computador' 0
Restart-Explorer
Save-Screen 'escolhas'

Set-Choice 'barra-posicao' 1
Restart-Explorer
Save-Screen 'topo'

Set-Choice 'barra-posicao' 3
Set-Choice 'barra-ocultar' 1
Restart-Explorer
Save-Screen 'oculta'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$root\engine.ps1" -Action personalize | Out-Host
