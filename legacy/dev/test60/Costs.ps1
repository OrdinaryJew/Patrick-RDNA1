[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
foreach ($name in 'costs','dispatch','opportunity') {
    $path=Join-Path $Output "test60-$name.csv"
    if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
}
if (![IO.File]::Exists("$Output\active-profile.txt") -or ![IO.File]::Exists("$Output\test60-capture.csv")) { return }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '60' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.Rendering60 -ne 'Candidate' -or $meta.FullRate -ne 'True' -or $meta.ShadowCuts -ne 'False') { return }
$segments=@{}
foreach ($rec in (Import-Csv -LiteralPath "$Output\test60-capture.csv")) {
    if ($rec.Segment -cmatch '^Manual[0-9]{1,6}-([1-9][0-9]{0,19})$' -and $rec.Mode -ceq 'Diagnostic' -and
        $rec.Status -ceq 'Complete' -and $rec.ManualComplete -eq 'True' -and $rec.BenchmarkEligible -eq 'True') {
        if ($segments.ContainsKey($Matches[1])) { return }
        $segments[$Matches[1]]=$rec.Segment
    }
}
if (!$segments.Count) { return }
$targets=@{}; $observed=@{}; $sampled=@{}
foreach ($r in (Import-Csv -LiteralPath "$PSScriptRoot\targets.csv")) {
    if ($r.Selected -eq 'True') { $targets[$r.Stage+'/'+$r.Program]=$true }
}
if ([IO.File]::Exists("$Output\test60-kernel-details.csv")) {
    foreach ($r in (Import-Csv -LiteralPath "$Output\test60-kernel-details.csv")) {
        if ($r.Selected -eq 'True') { $observed[$r.Stage+'/'+$r.Program]=$true }
    }
}
# CS invocations are sparse direct-queue observations. Empty indirect samples can
# include zero-count commands. No projection into unsampled dispatches or GPU ms.
$source="$Output\patrick-dispatch36.txt"
if ([IO.File]::Exists($source) -and [IO.FileInfo]::new($source).Length -lt 2MB) {
    $stats=@{}; $read=0
    foreach ($r in (Import-Csv -LiteralPath $source)) {
        $read++; if ($read -gt 6144) { $stats.Clear(); break }
        if (!$segments.ContainsKey([string]$r.Segment) -or $r.Epoch -notmatch '^\d{1,20}$' -or
            $r.Program -cnotmatch '^[a-f0-9]{16}$' -or $r.Program -eq '0000000000000000' -or
            $r.Indirect -notin '0','1' -or $r.CountGated -notin '0','1' -or
            $r.GroupThreads -notmatch '^\d{1,4}$' -or [int]$r.GroupThreads -gt 1024 -or
            $r.Invocations -notmatch '^\d{1,20}$' -or [decimal]$r.Invocations -gt [uint64]::MaxValue) { continue }
        $seg=$segments[$r.Segment]
        $k="$seg/$($r.Program)/$($r.Indirect)/$($r.CountGated)/$($r.GroupThreads)"
        if (!$stats.ContainsKey($k)) {
            $stats[$k]=[pscustomobject][ordered]@{
                Segment=$seg; Program=$r.Program; Indirect=$r.Indirect; CountGated=$r.CountGated
                GroupThreads=[int]$r.GroupThreads; Samples=0; Zero=0; UnknownOrUneven=0
                TotalInvocations=[decimal]0; MeanInvocations=0; MaxInvocations=[decimal]0
            }
        }
        $s=$stats[$k]; $calls=[decimal]$r.Invocations
        $s.Samples++; $s.TotalInvocations+=$calls
        if (!$calls) { $s.Zero++ }
        if (!$s.GroupThreads -or $calls%$s.GroupThreads) { $s.UnknownOrUneven++ }
        if ($calls -gt $s.MaxInvocations) { $s.MaxInvocations=$calls }
        $s.MeanInvocations=[math]::Round(($s.TotalInvocations/$s.Samples),2)
        $key="$seg/$($r.Program)"
        $sampled[$key]=1+[int]$sampled[$key]
    }
    if ($stats.Count) {
        $stats.Values | Sort-Object TotalInvocations -Descending | Export-Csv "$Output\test60-dispatch.csv" -NoTypeInformation
    }
}
if (![IO.File]::Exists("$Output\native.csv") -or ![IO.File]::Exists("$Output\native.phases.csv")) { return }
$first=Get-Content -LiteralPath "$Output\native.csv" -TotalCount 2 | ConvertFrom-Csv
if ($first.utc_ms -notmatch '^\d{1,15}$' -or $first.elapsed_us -notmatch '^\d{1,15}$') { return }
$origin=[double]$first.utc_ms - [double]$first.elapsed_us/1000
if (!('Patrick.Test60.Costs' -as [type])) { Add-Type -Path "$PSScriptRoot\Costs.cs" }
$budget=[Collections.Generic.List[object]]::new()
$rows=foreach ($seg in $segments.Values) {
    $dir=Join-Path $Output $seg
    if (![IO.File]::Exists("$dir\gpu-windows.csv") -or ![IO.File]::Exists("$dir\gpu-summary.csv")) { continue }
    $gpu=@(Import-Csv -LiteralPath "$dir\gpu-summary.csv")
    $win=@(Import-Csv -LiteralPath "$dir\gpu-windows.csv")
    if ($gpu.Count -ne 1 -or $gpu[0].TimingStatus -ne 'OK' -or $gpu[0].LostMarks -ne '0' -or
        [double]$gpu[0].CoveragePct -lt 90 -or !$win.Count -or $win.Count -ne [int]$gpu[0].Windows -or
        ($win | Measure-Object Frames -Sum).Sum -ne [int]$gpu[0].Frames) { continue }
    $ranked=[Patrick.Test60.Costs]::Rank("$Output\native.phases.csv",$origin,[double[]]$win.End,[int[]]$win.Frames)
    if (!$ranked.Count) { continue }
    $sum=0.0; $rank=0; $unseen=0.0; $byGroup=@{}
    foreach ($r in $ranked) {
        $rank++; $sum+=$r.Ms
        $stage=switch ($r.Category) { 'Compute' {'Compute'} 'Draw' {'Pixel'} 'MeshRaster' {'Pixel'} default {'Other'} }
        $key="$stage/$($r.Program)"
        if (!$targets.ContainsKey($key)) { $unseen+=$r.Ms }
        $byGroup[$r.Category]=[double]$byGroup[$r.Category]+$r.Ms
        if ($rank -gt 500) { continue }
        [pscustomobject][ordered]@{
            Segment=$seg; Rank=$rank; Category=$r.Category; Program=$r.Program; Mesh=$r.Mesh
            MeanMs=[math]::Round($r.Ms,5); CumulativeMs=[math]::Round($sum,4)
            ActiveWindows=$r.Active; Windows=$win.Count; Frames=$gpu[0].Frames
            PeakWindowMs=[math]::Round($r.Peak,5); LongestSpanMs=$r.Longest
            SpansPerFrame=[math]::Round($r.Calls,5); CompilerTarget=$targets.ContainsKey($key)
            SelectionObserved=$observed.ContainsKey($key)
            DispatchSamples=if ($stage -eq 'Compute') { [int]$sampled["$seg/$($r.Program)"] } else { $null }
        }
    }
    $byGroup['AllRanked']=$sum
    $byGroup['OutsideCompilerTargets']=$unseen
    foreach ($key in $byGroup.Keys) {
        $ms=$byGroup[$key]
        if ($ms -le 0) { continue }
        $budget.Add([pscustomobject][ordered]@{
            Segment=$seg; Scope=$key; MeasuredSpanMs=[math]::Round($ms,5)
            If25PctCheaperMs=[math]::Round(($ms*0.25),4)
            PercentNeededFor10Ms=[math]::Round((1000.0/$ms),2)
            ScopeNote='What-if only. Includes all work in each span. Aggregates overlap categories.'
        })
    }
}
if ($rows) { $rows | Export-Csv "$Output\test60-costs.csv" -NoTypeInformation }
if ($budget.Count) { $budget | Export-Csv "$Output\test60-opportunity.csv" -NoTypeInformation }
