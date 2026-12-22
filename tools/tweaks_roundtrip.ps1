<#
.SYNOPSIS
  Applies every tweak, undoes what can be undone and compares with the state before.
  Changes the whole machine, so it only runs inside Windows Sandbox:
  .\sandbox.ps1 -Passos tweaks
#>
if ($env:USERNAME -ne 'WDAGUtilityAccount') { Write-Host 'x so roda no Windows Sandbox.' -ForegroundColor Red; exit 1 }
$ErrorActionPreference = 'Continue'
$engine = "$PSScriptRoot\..\engine.ps1"
. "$PSScriptRoot\..\tweaks.ps1"

# What undo must give back. An empty key left behind changes nothing, so "key" is ignored.
function Get-Snapshot($tweak) {
    $state = Get-TweakPrevious $tweak
    foreach ($entry in $state.registry) { $entry.Remove('key') }
    $state | ConvertTo-Json -Compress -Depth 6
}
function Invoke-Engine($action, $ids) {
    powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $engine -Action $action -Items ($ids -join ',') | Out-Host
}
function Get-State { (powershell.exe -NoProfile -ExecutionPolicy Bypass -File $engine -Action tweaks | ConvertFrom-Json).tweaks }

$all = @(Get-Tweak)
$before = @{}
foreach ($t in $all) { $before[$t.id] = Get-Snapshot $t }
# Already on before we touched it: nothing is saved, so undo gives the Windows default instead.
$already = @($all | Where-Object { -not $_.appx -and (Test-Tweak $_) -eq $true } | ForEach-Object id)
Write-Host "ja vinham aplicados: $($already -join ', ')"

Write-Host '==> aplicar tudo'
Invoke-Engine 'apply' $all.id
$applied = @(Get-State)
Write-Host "nao detectados como aplicados: $(($applied | Where-Object { $_.applied -ne $true }).id -join ', ')"

Write-Host '==> desfazer tudo que tem desfazer'
$undoable = @($all | Where-Object { -not $_.appx })
Invoke-Engine 'undo' $undoable.id
$compared = @($undoable | Where-Object { $already -notcontains $_.id })
$different = @(foreach ($t in $compared) {
        $now = Get-Snapshot $t
        if ($now -ne $before[$t.id]) { Write-Host "  DIFERENTE $($t.id)`n    antes: $($before[$t.id])`n    agora: $now"; $t.id }
    })
Write-Host "desfazer: $($compared.Count - $different.Count) de $($compared.Count) iguais ao estado anterior"
exit ([int][bool]$different)
