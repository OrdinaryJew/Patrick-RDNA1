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
$useCache17 = $profile.Generation -in '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62' -and $PatrickReport17 -and $PatrickReport17.Output -eq $Output
if ($useCache17) { $native = $PatrickReport17.Frames }
else { $native=@(Read-Rows "$Output\native.csv") }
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
    if ($name -match '^(pso_|pressure_|mesh_index_|mesh_tiled_|mesh_scalar_|calls_|groups_|shader_|dispatch_|priority_|queue_|direct_|indirect_|compact_|mesh_faces|mesh_other|mesh_short|mesh_long|paired_|reserve_).+_total$') {
        $inventory[$name]=$last.$name
    }
}
[pscustomobject]$inventory | Export-Csv "$Output\session-counters.csv" -NoTypeInformation
$cpuBins=@{}
$processRows=@()
if ($profile.Generation -in '9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
    $processRows=@(Read-Rows "$Output\process-memory.csv")
    if ($useCache17) { $cpuRows = $PatrickReport17.Cpu }
    else { $cpuRows = @(Read-Rows "$Output\native.cpu.csv") }
    foreach ($sample in $cpuRows) {
        if ($sample.phase -notin 'mesh_batch_record','heap_pick_pass','submission','list_recycle','heap_upload_send') { continue }
        $stamp=[string]$sample.elapsed_us
        if (!$cpuBins.ContainsKey($stamp)) { $cpuBins[$stamp]=@{} }
        $cpuBins[$stamp][$sample.phase]=$sample
    }
}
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
    foreach ($set in 'native','hardware','pm','processRows') {
        $rows=Get-Variable -Name $set -ValueOnly
        foreach ($row in $rows) {
            $ts=switch ($set) {
                native { [double]$row.utc_ms }
                hardware { [double]$row.UTCms }
                processRows { [double]$row.utc_ms }
                pm { $start+[double]$row.TimeInMs }
            }
            if ($ts -lt $base -or $ts -ge $end) { continue }
            $bin=[int][math]::Floor(($ts-$base)/10000)
            if (!$byBin.ContainsKey($bin)) {
                $byBin[$bin]=@{}
                foreach ($k in 'native','hardware','pm','processRows') { $byBin[$bin][$k]=[Collections.Generic.List[object]]::new() }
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
        if ($profile.Generation -in '15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
            $avail=@($b.hardware | Where-Object { $_.FreeMiB -match '^\d+$' })
            $row.MinAvailableMiB=if ($avail.Count) { ($avail | Measure-Object FreeMiB -Minimum).Minimum }
            $usage=@(foreach ($sample in $b.hardware) {
                if ($sample.CommitBytes -match '^\d+$' -and [double]$sample.CommitLimit -gt 0) {
                    100.0*[double]$sample.CommitBytes/[double]$sample.CommitLimit
                }
            })
            $row.PeakSystemCommitPct=if ($usage.Count) { [math]::Round(($usage | Measure-Object -Maximum).Maximum,2) }
            foreach ($key in 'BusiestLogicalCpuPct','SystemPageReadsPerSec','SystemPagesOutPerSec') {
                $row["Peak$key"]=Get-Percentile $b.hardware $key 1
            }
        }
        foreach ($key in 'submission_prepare_us','submission_wait_us','residency_us','pso_wait_us','present_call_us','heapfeed_us','shared_used_bytes','pressure_level','reserve_bytes') {
            $row["${key}_p95"]=Get-Percentile $n $key 0.95
        }
        if ($profile.Generation -in '9','10','11','12','13','14','15','16','17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') {
            $samples=@(foreach ($point in $n) {
                if ($cpuBins.ContainsKey([string]$point.elapsed_us)) { $point }
            })
            $row.CpuSamples=$samples.Count
            $row.PeakPrivateBytes=Get-Percentile $b.processRows 'private_bytes' 1
            $row.PeakWorkingSetBytes=Get-Percentile $b.processRows 'working_set_bytes' 1
            $row.ObsOpen=Get-Percentile $b.processRows 'obs_open' 1
            $span=0L
            if ($samples.Count -ge 2) {
                $span=[long]$samples[-1].native_present_ok_total-[long]$samples[0].native_present_ok_total
            }
            foreach ($phase in 'mesh_batch_record','heap_pick_pass','submission','list_recycle','heap_upload_send') {
                $row["Cpu_${phase}_ms"]=$null
                $row["Cpu_${phase}_calls"]=$null
                if ($span -le 0) { continue }
                $firstCost=$cpuBins[[string]$samples[0].elapsed_us][$phase]
                $lastCost=$cpuBins[[string]$samples[-1].elapsed_us][$phase]
                if (!$firstCost -or !$lastCost) { continue }
                $ns=[long]$lastCost.total_ns-[long]$firstCost.total_ns
                $num=[long]$lastCost.total_calls-[long]$firstCost.total_calls
                if ($ns -lt 0 -or $num -lt 0) { continue }
                $row["Cpu_${phase}_ms"]=[math]::Round($ns/1e6/$span,4)
                $row["Cpu_${phase}_calls"]=[math]::Round($num/$span,4)
            }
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
