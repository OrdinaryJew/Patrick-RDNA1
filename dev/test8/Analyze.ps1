# Relate the independent clocks without attributing a GPU window to one present.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[Parameter(Mandatory)][string]$Session)
$ErrorActionPreference='Stop'
function Read-Rows($Path) {
    if (Test-Path -LiteralPath $Path -PathType Leaf) { Import-Csv -LiteralPath $Path }
}
function Get-Percentile($Rows,$Name,[double]$Fraction) {
    [double[]]$v = @(foreach ($r in $Rows) {
        if ($r.$Name -match '^\d+(\.\d+)?$') { [double]$r.$Name }
    })
    if (!$v.Count) { return }
    [array]::Sort($v)
    [math]::Round($v[[int][math]::Ceiling($Fraction*$v.Count)-1],3)
}
function Get-WindowCost($Rows,$Field,$From,$To) {
    $sum=0.0
    $weight=0.0
    foreach ($r in $Rows) {
        $duration=[double]$r.End-[double]$r.Start
        if ($duration -le 0 -or $r.$Field -notmatch '^\d+(\.\d+)?([eE][-+]?\d+)?$') { continue }
        $overlap=[math]::Min([double]$To,[double]$r.End)-[math]::Max([double]$From,[double]$r.Start)
        if ($overlap -le 0) { continue }
        $n=[double]$r.Frames*$overlap/$duration
        $weight+=$n
        $sum+=$n*[double]$r.$Field
    }
    if ($weight -gt 0) { [math]::Round($sum/$weight,3) }
}
$profile=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$native=@(Read-Rows "$Output\native.csv")
$hardware=@(Read-Rows "$Output\hardware.csv")
$issues=[Collections.Generic.List[string]]::new()
if (!$native.Count -or !$native[0].PSObject.Properties['pso_builds_total']) {
    Add-Content "$Output\status.txt" 'INCOMPLETE: Patrick native counters missing'
    return
}
if ($profile.ProfileGpu -eq 'True' -and !($hardware | Where-Object { [int]$_.GpuInstances -gt 0 } | Select-Object -First 1)) {
    $issues.Add('Process GPU memory counters unavailable. Use DXGI budget samples.')
}
$last=$native[-1]
$inventory=[ordered]@{Profile=$profile.Trial; NativeRows=$native.Count; HardwareRows=$hardware.Count; Ring=$last.ring_slots}
foreach ($name in $last.PSObject.Properties.Name) {
    if ($name -match '^(pso_|pressure_|mesh_index_|mesh_tiled_|mesh_scalar_|calls_|groups_|shader_|dispatch_|priority_|queue_|direct_draw_|paired_|reserve_).+_total$') {
        $inventory[$name]=$last.$name
    }
}
[pscustomobject]$inventory | Export-Csv "$Output\session-counters.csv" -NoTypeInformation
$manual=0
foreach ($part in (Get-ChildItem -LiteralPath $Output -Directory | Where-Object Name -match '^(Opening|Manual\d+)-\d+$')) {
    $dir=$part.FullName
    if (!(Test-Path "$dir\capture-clock.txt")) { continue }
    $clock=Get-Content "$dir\capture-clock.txt" -Raw | ConvertFrom-StringData
    $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC).ToUnixTimeMilliseconds()
    $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC).ToUnixTimeMilliseconds()
    $pm=@(Read-Rows "$Session\$($part.Name)\Patrick-Test16-PresentMon.csv" | Where-Object { $_.Application -eq 'vodka.exe' -and $_.TimeInMs -match '^\d+(\.\d+)?$' })
    $primary=$pm | Group-Object SwapChainAddress | Sort-Object Count -Descending | Select-Object -First 1
    $pm=@($primary.Group | Where-Object { $_ })
    $gpu=@(Read-Rows "$dir\gpu-windows.csv")
    $frames=@(Read-Rows "$dir\frame-windows.csv")
    if (!$pm.Count) { $issues.Add("$($part.Name) no PresentMon frame samples") }
    if (!$gpu.Count -and $profile.ProfileGpu -eq 'True') { $issues.Add("$($part.Name) no GPU timings") }
    if ($part.Name -like 'Manual*') { $manual++ }
    $offset=0.0
    if ($frames.Count) { $offset=[double]$frames[0].FirstPresentMs }
    $base=$start+$offset
    $byBin=@{}
    foreach ($set in 'native','hardware','pm') {
        $rows=Get-Variable -Name $set -ValueOnly
        foreach ($row in $rows) {
            $ts=switch ($set) {
                native { [double]$row.utc_ms }
                hardware { [double]$row.UTCms }
                pm { $start+[double]$row.TimeInMs }
            }
            if ($ts -lt $base -or $ts -ge $end) { continue }
            $bin=[int][math]::Floor(($ts-$base)/10000)
            if (!$byBin.ContainsKey($bin)) {
                $byBin[$bin]=@{}
                foreach ($k in 'native','hardware','pm') { $byBin[$bin][$k]=[Collections.Generic.List[object]]::new() }
            }
            $byBin[$bin][$set].Add($row)
        }
    }
    $previous=$null
    $timeline=foreach ($bin in ($byBin.Keys | Sort-Object)) {
        $from=$base+$bin*10000
        $to=[math]::Min([double]$end,($from+10000.0))
        $b=$byBin[$bin]
        $n=$b.native
        $f=$frames | Where-Object { [int]$_.StartSecond -eq $bin*10 } | Select-Object -First 1
        $g=@($gpu | Where-Object { [double]$_.Start -lt $to -and [double]$_.End -gt $from })
        $row=[ordered]@{StartSecond=$bin*10; UTCms=$from; Complete=$f.Complete; FPS=$f.FPS; P99ms=$f.P99ms
            GpuBusyPct=$f.GpuBusyPct; NativeSamples=$n.Count; PresentSamples=$b.pm.Count; GpuWindows=$g.Count; OsSamples=$b.hardware.Count}
        foreach ($key in 'MsBetweenPresents','MsCPUBusy','MsCPUWait','MsGPULatency','MsGPUTime','MsGPUBusy','MsGPUWait','MsRenderPresentLatency','MsUntilDisplayed','MsInPresentAPI') {
            $row["${key}P50"]=Get-Percentile $b.pm $key 0.50
            $row["${key}P95"]=Get-Percentile $b.pm $key 0.95
        }
        foreach ($key in 'Main','Async','MeshCS','Raster','Compact','Prepare','Compute','Pass39','Pass22','Ambient','Gaps','Draws') {
            $row["Gpu${key}Ms"]=Get-WindowCost $g $key $from $to
        }
        foreach ($key in 'DedicatedBytes','SharedBytes','CommittedBytes','FaultsPerSec','SystemPagesInPerSec','ReadBytesPerSec','ProcessCPUPercentAllCores') {
            $row["Peak$key"]=Get-Percentile $b.hardware $key 1
        }
        foreach ($key in 'submission_prepare_us','submission_wait_us','residency_us','pso_wait_us','present_call_us','heapfeed_us','shared_used_bytes','pressure_level','reserve_bytes') {
            $row["${key}_p95"]=Get-Percentile $n $key 0.95
        }
        $margins=@(foreach ($r in $n) { if ([long]$r.local_budget_bytes -gt 0) { ([long]$r.local_budget_bytes-[long]$r.local_used_bytes)/1MB } })
        $row.MinHeadroomMiB=if ($margins.Count) { [math]::Round(($margins | Measure-Object -Minimum).Minimum,1) }
        $a=$null
        $z=$null
        if ($n.Count) {
            $a=$n[0]
            if ($previous -and [long]$a.utc_ms-[long]$previous.utc_ms -in 0..1000) { $a=$previous }
            $z=$n[-1]
            $previous=$z
        }
        $valid=$a -and [long]$z.native_present_ok_total -gt [long]$a.native_present_ok_total
        foreach ($key in $last.PSObject.Properties.Name) {
            if ($key -notlike '*_total') { continue }
            $row[$key.Replace('_total','_delta')]=if ($valid -and [long]$z.$key -ge [long]$a.$key) { [long]$z.$key-[long]$a.$key }
        }
        $row.Pass39UsPerCall=if ($null -ne $row.GpuPass39Ms -and $row.calls_39f0_delta -gt 0) {
            [math]::Round($row.GpuPass39Ms*1000*$row.native_present_ok_delta/$row.calls_39f0_delta,2)
        }
        [pscustomobject]$row
    }
    if ($timeline) { $timeline | Export-Csv "$dir\bottleneck-windows.csv" -NoTypeInformation }
}
if (!$manual) { $issues.Add('No manual segment. Opening data is diagnostic only.') }
if ($issues.Count) { $issues | Add-Content "$Output\status.txt" }
