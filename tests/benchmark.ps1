# Run the exported game with a fixed 1080p workload. No administrator privileges needed.
param([switch]$Quick, [switch]$Stress, [switch]$Prototype, [switch]$Paired)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$exe = (Resolve-Path (Join-Path $root 'build\ShuaiShouZhangGui.exe')).Path
$folder = Join-Path $root 'reports'
New-Item -ItemType Directory -Path $folder -Force | Out-Null
$label = if ($Quick) { 'quick' } else { 'baseline' }
if ($Stress) { $label = "m1-$label" }
if ($Prototype) { $label = "m2-$label" }
if ($Paired) { $label = "paired-$label" }
$stats = Join-Path $folder "$label-process.csv"
$logPath = Join-Path $folder "$label.log"
$launch = '--resolution 1920x1080 --audio-driver Dummy --log-file "' + $logPath + '" -- --bench'
if ($Quick) { $launch += ' --quick' }
if ($Stress) { $launch += ' --stress' }
if ($Prototype -or $Paired) { $launch += ' --m2' }
if ($Paired) { $launch += ' --paired' }

$process = Start-Process -FilePath $exe -ArgumentList $launch -WindowStyle Hidden -PassThru
$clock = [Diagnostics.Stopwatch]::StartNew()
'sec,cpu_ms,working_set,private_bytes' | Set-Content -LiteralPath $stats -Encoding ascii
while (-not $process.WaitForExit(1000)) {
    $process.Refresh()
    if ($process.HasExited) { break }
    $sec = $clock.Elapsed.TotalSeconds
    $cpu = $process.TotalProcessorTime.TotalMilliseconds
    $line = [string]::Format([cultureinfo]::InvariantCulture, '{0:F3},{1:F2},{2},{3}', @($sec, $cpu, $process.WorkingSet64, $process.PrivateMemorySize64))
    Add-Content -LiteralPath $stats -Encoding ascii -Value $line
}
if ($process.ExitCode -ne 0) { throw "Game exited with $($process.ExitCode)" }
$lines = Get-Content -LiteralPath $logPath -Encoding UTF8
$expected = if ($Quick) { 4 } else { 12 }
if (@($lines | Where-Object { $_ -match '^ROUND ' }).Count -ne $expected) {
    throw "Missing benchmark round. See $logPath"
}
$lines
