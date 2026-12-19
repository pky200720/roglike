param(
    [string]$Godot = (Join-Path $PSScriptRoot '..\..\Godot_4.8\Godot_v4.8-stable_win64_console.exe'),
    [switch]$Graphics,
    [switch]$Export
)

$ErrorActionPreference = 'Stop'
$engine = (Resolve-Path -LiteralPath $Godot).Path

function Invoke-GodotCheck {
    param([string[]]$Arguments, [string]$Expected)
    $lines = & $engine @Arguments 2>&1
    $code = $LASTEXITCODE
    $lines | ForEach-Object { Write-Output "$_" }
    $combined = $lines -join "`n"
    if ($code -ne 0 -or $combined -match 'ERROR:|SCRIPT ERROR|^FAIL |instances were leaked' -or ($Expected -and $combined -notmatch $Expected)) {
        throw "Godot check failed: $Arguments"
    }
}

Push-Location (Join-Path $PSScriptRoot '..')
try {
    Invoke-GodotCheck -Arguments @('--headless','--import')
    $base = @('--headless','--fixed-fps','60','--quit-after','5000','--script')
    Invoke-GodotCheck -Arguments ($base + @('res://tests/check.gd','--','--check')) -Expected 'RESULT 37/37'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/flow.gd','--','--check')) -Expected 'FLOW 18/18'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/restart.gd','--','--check','--write')) -Expected 'WRITE true'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/restart.gd','--','--check')) -Expected 'RESTART true'
    if ($Graphics) {
        Invoke-GodotCheck -Arguments @('--max-fps','60','--quit-after','1000','--script','res://tests/visual.gd','--','--check') -Expected 'BACK Main paused=false'
    }
    if ($Export) {
        New-Item -ItemType Directory -Path build -Force | Out-Null
        Invoke-GodotCheck -Arguments @('--headless','--export-release','Windows','build/ShuaiShouZhangGui.exe')
        Invoke-GodotCheck -Arguments @('--headless','--script','res://tests/notices.gd')
    }
} finally {
    Pop-Location
}
