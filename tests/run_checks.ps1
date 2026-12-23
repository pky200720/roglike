param(
    [string]$Godot = (Join-Path $PSScriptRoot '..\..\Godot_4.8\Godot_v4.8-stable_win64_console.exe'),
    [switch]$Graphics,
    [switch]$StressAudit,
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
    $base = @('--headless','--fixed-fps','60','--quit-after','18000','--script')
    Invoke-GodotCheck -Arguments ($base + @('res://tests/check.gd','--','--check')) -Expected 'RESULT 37/37'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/flow.gd','--','--check')) -Expected 'FLOW 18/18'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m1.gd','--','--check')) -Expected 'M1 50/50'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m1_flow.gd','--','--check')) -Expected 'M1_FLOW 41/41'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/restart.gd','--','--check','--write')) -Expected 'WRITE true'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/restart.gd','--','--check')) -Expected 'RESTART true'
    $checks = [ordered]@{m2_build=24; m2_session=131; m2_shots=42; m2_flow=170; m2_edges=21}
    foreach ($suite in $checks.Keys) {
        $number = $checks[$suite]
        Invoke-GodotCheck -Arguments ($base + @("res://tests/$suite.gd",'--','--check')) -Expected "RESULT $number/$number"
    }
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m2_disk.gd','--','--check','--write')) -Expected 'RESULT 2/2'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m2_disk.gd','--','--check')) -Expected 'RESULT 6/6'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m3_arena.gd','--','--check')) -Expected 'RESULT 38/38'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m3_state.gd','--','--check','--write')) -Expected 'RESULT 102/102'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m3_state.gd','--','--check')) -Expected 'RESULT 13/13'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m3_choices.gd','--','--check')) -Expected 'RESULT 146/146'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m3_motion.gd','--','--check')) -Expected 'RESULT 11/11'
    Invoke-GodotCheck -Arguments @('--headless','--fixed-fps','60','--quit-after','45000','--script','res://tests/m3_flow.gd','--','--check') -Expected 'RESULT 193/193'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_attributes.gd','--','--check')) -Expected 'RESULT 51/51'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_title.gd','--','--check')) -Expected 'RESULT 22/22'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_shop.gd','--','--check')) -Expected 'RESULT 30/30'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_brick.gd','--','--check')) -Expected 'RESULT 76/76'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_pressure.gd','--','--check')) -Expected 'RESULT 44/44'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_chapter.gd','--','--check')) -Expected 'RESULT 414/414'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_tour.gd','--','--check')) -Expected 'RESULT 161/161'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_landing.gd','--','--check')) -Expected 'RESULT 36/36'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_accessories.gd','--','--check')) -Expected 'RESULT 73/73'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_charm_window.gd','--','--check')) -Expected 'RESULT 6/6'
    Invoke-GodotCheck -Arguments ($base + @('res://tests/m4_smith.gd','--','--check')) -Expected 'RESULT 68/68'
    if ($StressAudit) {
        $tour = @('--headless','--fixed-fps','60','--quit-after','110000','--script','res://tests/m4_tour.gd','--','--check','--play','--normal')
        Invoke-GodotCheck -Arguments $tour -Expected 'RESULT 93/93'
        Invoke-GodotCheck -Arguments ($tour + @('--pure-brick','--dodge')) -Expected 'RESULT 93/93'
        Invoke-GodotCheck -Arguments @('--headless','--fixed-fps','60','--quit-after','150000','--script','res://tests/m4_attribute_load.gd','--','--check') -Expected 'RESULT 6/6'
        Invoke-GodotCheck -Arguments ($base + @('res://tests/m1_stress.gd','--','--check','--bench','--stress','--quick')) -Expected 'STRESS_AUDIT true'
    }
    if ($Graphics) {
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--disable-vsync','--quit-after','18000','--script','res://tests/m4_smith.gd','--','--check','--pictures') -Expected 'RESULT 72/72'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','2400','--script','res://tests/m4_title.gd','--','--check','--pictures') -Expected 'RESULT 24/24'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','2200','--script','res://tests/m4_charm_hits.gd','--','--check','--pictures') -Expected 'RESULT 52/52'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','1500','--script','res://tests/m4_feedback.gd','--','--check','--pictures') -Expected 'RESULT 19/19'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--disable-vsync','--quit-after','2600','--script','res://tests/m4_spawn.gd','--','--check') -Expected 'RESULT 6/6'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','5000','--script','res://tests/m4_tour.gd','--','--check','--pictures') -Expected 'RESULT 170/170'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','18000','--script','res://tests/m4_pressure.gd','--','--check','--pictures') -Expected 'RESULT 45/45'
        Invoke-GodotCheck -Arguments @('--max-fps','60','--quit-after','1000','--script','res://tests/visual.gd','--','--check') -Expected 'BACK Main paused=false'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','6000','--script','res://tests/m2_visual.gd','--','--check') -Expected 'RESULT 13/13'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','5000','--script','res://tests/m3_arena.gd','--','--check','--pictures') -Expected 'RESULT 40/40'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','1800','--script','res://tests/m3_choices.gd','--','--check','--pictures') -Expected 'RESULT 146/146'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','1500','--script','res://tests/m3_motion.gd','--','--check','--pictures') -Expected 'RESULT 11/11'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','45000','--script','res://tests/m3_flow.gd','--','--check','--pictures') -Expected 'RESULT 213/213'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','2500','--script','res://tests/m4_shop.gd','--','--check','--pictures') -Expected 'RESULT 35/35'
        Invoke-GodotCheck -Arguments @('--fixed-fps','60','--quit-after','35000','--script','res://tests/m4_brick.gd','--','--check','--pictures') -Expected 'RESULT 84/84'
    }
    if ($Export) {
        $release = 'build/M4-0.5.5-fix2'
        New-Item -ItemType Directory -Path $release -Force | Out-Null
        Invoke-GodotCheck -Arguments @('--headless','--export-release','Windows',"$release/ShuaiShouZhangGui.exe")
        Invoke-GodotCheck -Arguments @('--headless','--script','res://tests/notices.gd','--','--check','--m4')
        $guide = (Get-Content -LiteralPath 'docs/M4-PLAY.txt' -Encoding UTF8 -Raw).Replace("`r`n","`n")
        $destination = [IO.Path]::Combine((Convert-Path -LiteralPath $release),'游玩说明.txt')
        [IO.File]::WriteAllText($destination,$guide,[Text.UTF8Encoding]::new($true))
    }
} finally {
    Pop-Location
}
