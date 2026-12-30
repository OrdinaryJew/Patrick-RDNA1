# Compare emitted and input X counts on the exact same sampled command.
# CPU DispatchX probes and independent writer surveys have separate clocks.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test28-indirect.csv'
if ([IO.File]::Exists($dest)) { [IO.File]::Delete($dest) }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '28' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic') { return }
$receipt=Join-Path $Output 'test28-capture.csv'
$raw=Join-Path $Output 'patrick-indirect27.txt'
if (![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB -or
    ![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 12MB) { return }
$drives=@(Import-Csv -LiteralPath $receipt)
if ($drives.Count -gt 16) { return }
foreach ($d in $drives) {
    $id=$d.Segment
    if ($id -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or $d.Mode -ne 'Diagnostic' -or
        $d.Status -ne 'Complete' -or $d.ManualComplete -ne 'True' -or $d.BenchmarkEligible -ne 'True' -or
        @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
    $file=Join-Path $Output "$id\capture-clock.txt"
    if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 64KB) { continue }
    $clock=Get-Content -LiteralPath $file -Raw | ConvertFrom-StringData
    if ($clock.Marked -ne 'True' -or $clock.Scene -cne $id.Split('-')[0] -or $clock.RequestedSeconds -ne '180') { continue }
    try {
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,[Globalization.CultureInfo]::InvariantCulture)
    } catch { continue }
    if (($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
    if (!('Patrick.Test28.Indirect' -as [type])) { Add-Type -Path "$PSScriptRoot\Indirect.cs" -ErrorAction Stop }
    $tmp=Join-Path $Output ([guid]::NewGuid().ToString('N'))
    try {
        $note=[Patrick.Test28.Indirect]::Run($raw,$tmp,$id,$start.ToUnixTimeMilliseconds())
        if (!$note -or ![IO.File]::Exists($tmp)) {
            Write-Warning "No valid indirect argument sample set for $id."
            continue
        }
        if ([IO.File]::Exists($dest)) {
            [IO.File]::AppendAllLines($dest,([string[]]([IO.File]::ReadAllLines($tmp) | Select-Object -Skip 1)))
        } else { [IO.File]::Move($tmp,$dest) }
        Write-Host "Patrick Mesh    $id    $note"
    } finally { [IO.File]::Delete($tmp) }
}
