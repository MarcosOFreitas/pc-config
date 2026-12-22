<#
.SYNOPSIS
  Quality gate: tests.ps1 in both shells, then the app checks once app\ exists.
#>
$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot
$failed = @()
function Step($name, [scriptblock]$cmd) {
    Write-Host "`n==> $name" -ForegroundColor Cyan
    $global:LASTEXITCODE = 0
    try { & $cmd | Out-Host; if ($LASTEXITCODE) { $script:failed += $name } }
    catch { Write-Host $_ -ForegroundColor Red; $script:failed += $name }
}

Step 'tests.ps1 (5.1)' { powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tests.ps1" }
if (Get-Command pwsh -ErrorAction SilentlyContinue) {
    Step 'tests.ps1 (7)' { pwsh -NoProfile -File "$root\tests.ps1" }
} else { Write-Host '! pwsh ausente: tests.ps1 nao rodou no PowerShell 7' -ForegroundColor Yellow }

if (Test-Path "$root\app\src-tauri\Cargo.toml") {
    $manifest = "$root\app\src-tauri\Cargo.toml"
    if (-not (Test-Path "$root\app\node_modules")) { Step 'npm ci' { npm --prefix "$root\app" ci } }
    # Before cargo: the Tauri macro needs app\dist to exist.
    Step 'npm run build' { npm --prefix "$root\app" run build }
    Step 'cargo fmt' { cargo fmt --manifest-path $manifest --check }
    Step 'cargo clippy' { cargo clippy --manifest-path $manifest --all-targets -- -D warnings }
    Step 'cargo test' { cargo test --manifest-path $manifest }
    Step 'npm run check' { npm --prefix "$root\app" run check }
    Step 'npm test' { npm --prefix "$root\app" run test --if-present }
}

if ($failed) { Write-Host "`nFalhou: $($failed -join ', ')" -ForegroundColor Red; exit 1 }
Write-Host "`nOK: tudo verde." -ForegroundColor Green
exit 0
