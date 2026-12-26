# One CPU recording list per dependency chain. The latest sampled writer
# is a candidate only. Never divide GPU time among the sampled dispatches.
# Content matches refer to small CPU-readable buffers and root constants,
# never to complete scene state or the data the GPU actually consumed.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test24-compute.csv'
$summary=Join-Path $Output 'test24-compute-summary.csv'
foreach ($file in $dest,$summary) {
    if ([IO.File]::Exists($file)) { Remove-Item -LiteralPath $file -Force }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '24' -or $meta.ProfileGpu -ne 'True' -or $meta.CoarseGpu -eq 'True' -or
    $meta.CaptureMode -notin 'Diagnostic','AMD Profile') { return }
$path=Join-Path $Output 'patrick-compute24.txt'
$receipt=Join-Path $Output 'test24-capture.csv'
if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 16MB -or ![IO.File]::Exists($receipt)) { return }
# Bind to a single complete 180 s segment. A Start marker can remain
# current after End, so enforce the wall-clock bounds as well as the ID.
$valid=@(Import-Csv -LiteralPath $receipt | Where-Object { $_.BenchmarkEligible -eq 'True' -and
    $_.ManualComplete -eq 'True' -and $_.Mode -eq $meta.CaptureMode })
if ($valid.Count -ne 1 -or $valid[0].Segment -cnotmatch '^(Manual[0-9]+)-([0-9]{1,20})$') { return }
$scene=$Matches[1]; $qpc=$Matches[2]; $segment=$valid[0].Segment
$dir=Join-Path $Output $segment
foreach ($name in 'capture-clock.txt','gpu-summary.csv','compute-sensitivity.csv') {
    $file=Join-Path $dir $name
    if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 2MB) { return }
}
try {
    $clock=Get-Content -LiteralPath "$dir\capture-clock.txt" -Raw | ConvertFrom-StringData
    $culture=[Globalization.CultureInfo]::InvariantCulture
    $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$culture).ToUnixTimeMilliseconds()
    $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$culture).ToUnixTimeMilliseconds()
} catch { return }
if ($clock.Scene -ne $scene -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180' -or
    ($end-$start) -ne 180000) { return }
$number='^[0-9]{1,6}(\.[0-9]{1,12})?([eE]-[0-9]{1,2})?$'
$gpu=@(Import-Csv -LiteralPath "$dir\gpu-summary.csv")
if ($gpu.Count -ne 1) { return }
$gpu=$gpu[0]
if ($gpu.TimingStatus -ne 'OK' -or $gpu.LostMarks -ne '0' -or $gpu.Windows -notmatch '^[1-9][0-9]{0,5}$' -or
    $gpu.Frames -notmatch '^[1-9][0-9]{0,6}$' -or $gpu.ComputeMs -notmatch $number -or [double]$gpu.ComputeMs -le 0 -or
    $gpu.CoveragePct -notmatch $number -or [double]$gpu.CoveragePct -lt 90 -or [double]$gpu.CoveragePct -gt 100) { return }

function New-ComputeGroup24 {
    @{Epochs=@{};MeshEpochs=@{};Shapes=@{};Readers=@{};Max=[long[]]::new(24)
        Samples=0;Direct=0;Unknown=0;Special=0;Mesh=0;Args=0;Pixel=0;Compute=0;Screen=0;InputScreen=0
        Periods=@{}; PriorWrites=0; LaterWrites=0; ByteHits=0; ImageHits=0; MaxOverlap=0L; RangeLimit=0
        BindingSame=0; BindingChanged=0; NoSize=0; NoTable=0; Hot=0; IndirectStates=[int[]]::new(4)
        Hint=''; Content=[int[]]::new(6); ContentEpochs=@{}
        LargestPixels=0L;Groups='';Threads='';Image='';Mean=$null}
}
$groups=@{}; $totalMs=0.0
foreach ($r in (Import-Csv -LiteralPath "$dir\compute-sensitivity.csv")) {
    if ($r.Program -cnotmatch '^[0-9a-f]{16}$' -or $groups.ContainsKey($r.Program) -or $groups.Count -ge 4096 -or
        $r.TimingStatus -ne 'OK' -or $r.Frames -ne $gpu.Frames -or $r.Windows -ne $gpu.Windows -or
        $r.MeanMs -notmatch $number) { return }
    $g=New-ComputeGroup24
    $g.Mean=[double]$r.MeanMs
    $totalMs+=$g.Mean; $groups[$r.Program]=$g
}
# compute-sensitivity uses rounded means. Reject a broken timing join
# instead of comparing a small partial total to the full compute budget.
if (!$groups.Count -or [math]::Abs($totalMs-[double]$gpu.ComputeMs) -gt (0.0001+0.000005*$groups.Count)) { return }
$header='Segment,Epoch,UtcMs,Program,Indirect,X,Y,Z,Tx,Ty,Tz,Maximum,ReadBuffers,MaxReadBytes,ReadImages,ScreenReads,WriteBuffers,MaxWriteBytes,WriteImages,ScreenWrites,Width,Height,Unknown,Special,ComputeLink,MeshLink,PixelLink,ArgsLink,BufferOverlapBytes,ImageMatches,PriorWrites,LaterWrite,RangeLimit,BindingRepeat,UnknownSize,UnknownTable,ArgumentState,HintX,HintY,HintZ,Omitted,Dropped,Hot,InputEvidence'
$syntax='^[0-9]{1,20},[0-9]{1,20},[0-9]{13},[0-9a-f]{16},[01],(?:[0-9]{1,18},){18}[01],(?:[0-9a-f]{16},){4}[0-9]{1,20},(?:[0-9]{1,9},){2}[01],[01],[012],[0-9]{1,6},[0-9]{1,6},[0-3],(?:[0-9]{1,5},){3}[0-9]{1,4},[0-9]{1,18},[01],[0-5]$'
$zero='0000000000000000'; $kinds='Compute','Mesh','Pixel','Args'
$lines=0; $bad=0; $used=0; $epochs=@{}; $periods=@{}; $first=180000L; $last=0L; $dropped=0L; $trimmed=0L
$hotRows=0; $hints=0; $rangeLimit=0; $repeats=0; $changes=0
foreach ($line in [IO.File]::ReadLines($path)) {
    $lines++
    if ($lines -eq 1) { if ($line -cne $header) { return }; continue }
    if ($lines -gt 32401) { return }
    if ($line.Length -gt 512 -or $line -cnotmatch $syntax) { $bad++; continue }
    $f=$line.Split(',')
    if ($f[0] -cne $qpc -or [long]$f[2] -lt $start -or [long]$f[2] -ge $end) { continue }
    $id=$f[3]; $epoch=$f[1]; $indirect=$f[4] -eq '1'
    $arg=[int]$f[36]; $evidence=[int]$f[43]
    if ($id -eq $zero -or ($indirect -ne ($arg -gt 0)) -or
        ($arg -gt 1 -and $f[11] -ne '1') -or
        ($arg -ne 3 -and ($f[37] -ne '0' -or $f[38] -ne '0' -or $f[39] -ne '0')) -or
        ([int]$f[37] -gt 65535 -or [int]$f[38] -gt 65535 -or [int]$f[39] -gt 65535) -or
        ([long]$f[34]+[long]$f[35] -gt [long]$f[22]) -or
        ($evidence -gt 0 -and ($indirect -or $f[14] -ne '0' -or $f[18] -ne '0' -or
            $f[12] -eq '0' -or $f[16] -eq '0' -or $f[22] -ne '0' -or $f[23] -ne '0' -or
            $f[5..7] -contains '0')) -or
        ($evidence -ge 3 -and ([long]$f[12] -gt 8 -or [long]$f[13] -gt 4096)) -or
        ($f[28] -ne '0' -and $f[16] -eq '0') -or ($f[29] -ne '0' -and $f[18] -eq '0') -or
        ($f[28] -eq '0' -and $f[29] -eq '0' -and ($f[24..27] -ne $zero).Count) -or
        ($indirect -and ($f[5] -ne '0' -or $f[6] -ne '0' -or $f[7] -ne '0')) -or
        (!$indirect -and $f[11] -ne '0') -or [long]$f[15] -gt [long]$f[14] -or [long]$f[19] -gt [long]$f[18] -or
        [long]$f[20] -gt 16384 -or [long]$f[21] -gt 16384 -or
        ($f[16] -eq '0' -and $f[18] -eq '0' -and ($f[24..27] -ne $zero).Count) -or $f[24..27] -contains $id) {
        $bad++; continue
    }
    if (!$groups.ContainsKey($id)) {
        if ($groups.Count -ge 4096) { return }
        $groups[$id]=New-ComputeGroup24
    }
    $g=$groups[$id]; $used++; $g.Samples++; $g.Epochs[$epoch]=$true
    if (!$epochs.ContainsKey($epoch)) { $trimmed+=[long]$f[40]; $epochs[$epoch]=$true }
    $dropped=[Math]::Max($dropped,[long]$f[41])
    $offset=[long]$f[2]-$start
    $first=[Math]::Min($first,$offset); $last=[Math]::Max($last,$offset)
    $period=[int][math]::Floor($offset/30000)
    $periods[$period]=$true; $g.Periods[$period]=$true
    if ($f[28] -ne '0') {
        $g.ByteHits++
        $g.MaxOverlap=[math]::Max([long]$g.MaxOverlap,[long][math]::Min([decimal]$f[28],[decimal][long]::MaxValue))
    }
    if ($f[29] -ne '0') { $g.ImageHits++ }
    if ($f[30] -ne '0') { $g.PriorWrites++ }
    if ($f[31] -ne '0') { $g.LaterWrites++ }
    if ($f[32] -ne '0') { $g.RangeLimit++; $rangeLimit++ }
    if ($f[33] -eq '1') { $g.BindingSame++ } elseif ($f[33] -eq '2') { $g.BindingChanged++ }
    if ($f[34] -ne '0') { $g.NoSize++ }
    if ($f[35] -ne '0') { $g.NoTable++ }
    $g.IndirectStates[$arg]++
    if ($arg -eq 3) {
        $hints++
        if (!$g.Hint) { $g.Hint=$f[37..39] -join 'x' }
    }
    if ($f[42] -ne '0') { $g.Hot++; $hotRows++ }
    $g.Content[$evidence]++
    if ($evidence -ge 3) { $g.ContentEpochs[$epoch]=$true }
    if ($evidence -eq 4) { $repeats++ } elseif ($evidence -eq 5) { $changes++ }
    if (!$indirect) {
        $g.Direct++
        $dims=$f[5..7] -join 'x'
        if (!$g.Groups) { $g.Groups=$dims }
        $g.Shapes[$dims]=$true
    }
    if (!$g.Threads -and $f[8] -ne '0') { $g.Threads=$f[8..10] -join 'x' }
    foreach ($i in 11,12,13,14,16,17,18) { $g.Max[$i]=[Math]::Max($g.Max[$i],[long]$f[$i]) }
    $pixels=[long]$f[20]*[long]$f[21]
    if ($pixels -gt $g.LargestPixels) { $g.LargestPixels=$pixels; $g.Image=$f[20..21] -join 'x' }
    if ($f[15] -ne '0') { $g.InputScreen++ }
    if ($f[19] -ne '0') { $g.Screen++ }
    if ($f[22] -ne '0') { $g.Unknown++ }
    if ($f[23] -ne '0') { $g.Special++ }
    if ($f[25] -ne $zero -or $f[27] -ne $zero) { $g.MeshEpochs[$epoch]=$true }
    for ($i=0;$i -lt 4;$i++) {
        $link=$f[24+$i]
        if ($link -eq $zero) { continue }
        $name=$kinds[$i]
        $g[$name]++
        if (!$g.Readers.ContainsKey($name)) { $g.Readers[$name]=$link }
    }
}
if (!$used) { return }
$covered=0.0; $mesh=0.0; $repeated=0.0; $screen=0.0; $unmatched=0
$result=foreach ($id in $groups.Keys) {
    $g=$groups[$id]
    if ($null -eq $g.Mean) { $unmatched++ }
    elseif ($g.Samples) {
        $covered+=$g.Mean
        if ($g.MeshEpochs.Count) { $mesh+=$g.Mean }
        if ($g.MeshEpochs.Count -gt 1) { $repeated+=$g.Mean }
        if ($g.Screen) { $screen+=$g.Mean }
    }
    [pscustomobject][ordered]@{
        Segment=$segment; Program=$id; WholeProgramMs=$g.Mean
        Observation=if (!$g.Samples) { 'No sample' }
            elseif ($g.Args) { 'Mesh argument alias' } elseif ($g.Mesh) { 'Mesh input alias' }
            elseif ($g.Screen) { 'Full or half screen image UAV' } elseif ($g.Max[18]) { 'Image UAV' }
            elseif ($g.Max[16]) { 'Buffer UAV' } else { 'Unresolved output' }
        Epochs=$g.Epochs.Count; Samples=$g.Samples; Direct=$g.Direct; Indirect=($g.Samples-$g.Direct)
        DirectGroupsExample=$g.Groups; DirectShapes=$g.Shapes.Count; ThreadsExample=$g.Threads
        IndirectMaxLimit=$(if ($g.Samples -gt $g.Direct) { $g.Max[11] })
        MaxReadBuffers=$g.Max[12]; MaxReadBytes=$g.Max[13]; MaxReadImages=$g.Max[14]; ScreenInputs=$g.InputScreen
        MaxWriteBuffers=$g.Max[16]; MaxWriteBytes=$g.Max[17]; MaxWriteImages=$g.Max[18]; ScreenOutputs=$g.Screen
        LargestOutputImage=$g.Image; UnresolvedBindingsSamples=$g.Unknown; SpecialSamples=$g.Special
        MeshRelatedEpochs=$g.MeshEpochs.Count; MeshAliases=$g.Mesh; MeshExample=$g.Readers.Mesh
        MeshArgsAliases=$g.Args; MeshArgsExample=$g.Readers.Args; PixelAliases=$g.Pixel; PixelExample=$g.Readers.Pixel
        ComputeAliases=$g.Compute; ComputeExample=$g.Readers.Compute
        HotSamples=$g.Hot; Sampled30sPeriods=$g.Periods.Count
        UpstreamWriteSamples=$g.PriorWrites; LaterWriteSamples=$g.LaterWrites
        BufferOverlapSamples=$g.ByteHits; MaxSummedBufferOverlapBytes=$g.MaxOverlap
        CoarseImageOverlapSamples=$g.ImageHits; RangeLimitSamples=$g.RangeLimit
        SameBindings=$g.BindingSame; ChangedBindings=$g.BindingChanged
        UnsizedRootSamples=$g.NoSize; UnknownTableSamples=$g.NoTable
        ComplexIndirect=$g.IndirectStates[1]; BlockedIndirectHints=$g.IndirectStates[2]
        CpuIndirectHints=$g.IndirectStates[3]; CpuHintExample=$g.Hint
        InputBudgetExceeded=$g.Content[1]; InputBlocked=$g.Content[2]; InputEpochs=$g.ContentEpochs.Count
        SameObservedInputs=$g.Content[4]; ChangedObservedInputs=$g.Content[5]
        FollowUp=if (!$g.Samples) { 'Await a dispatch sample' }
            elseif ($g.Screen -or $g.InputScreen) { 'Inspect screen-space work on GPU' }
            elseif ($g.Samples -gt $g.Direct) { 'Confirm indirect dimensions on GPU' }
            elseif ($g.Content[5]) { 'Observed inputs vary. Find invariant sub-stages' }
            elseif ($g.Unknown -or $g.Special) { 'Resolve remaining bindings' }
            elseif ($g.PriorWrites -or $g.LaterWrites) { 'Check dependencies and write order' }
            elseif ($g.Max[14] -or $g.Max[18]) { 'Check per-mip texture history' }
            elseif ($g.Content[4] -ge 2 -and $g.ContentEpochs.Count -ge 3 -and
                !$g.Content[1] -and !$g.Content[2] -and !$g.BindingChanged -and $g.Shapes.Count -eq 1) {
                'Candidate for CPU reference comparison only'
            } else { 'Need more guarded input observations' }
    }
}
$result | Sort-Object WholeProgramMs,Samples -Descending | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
[pscustomobject][ordered]@{
    Segment=$segment; Mode=$meta.CaptureMode; Frames=$gpu.Frames; TimingCoveragePct=$gpu.CoveragePct
    ComputeMs=$gpu.ComputeMs; SampledProgramsMs=[math]::Round($covered,6)
    MeshAliasProgramsMs=[math]::Round($mesh,6); MultiEpochMeshAliasProgramsMs=[math]::Round($repeated,6)
    ScreenOutputProgramsMs=[math]::Round($screen,6); Samples=$used; Epochs=$epochs.Count; UntimedPrograms=$unmatched
    RejectedRows=$bad; AtRowLimit=($lines -ge 32401)
    FirstSampleMs=$first; LastSampleMs=$last; Sampled30sPeriods=$periods.Count
    HotSamples=$hotRows; ThinnedRows=$trimmed; DroppedEventsThroughLastSample=$dropped
    RangeLimitSamples=$rangeLimit; CpuIndirectHints=$hints; SameObservedInputs=$repeats; ChangedObservedInputs=$changes
    Interpretation='Whole-program times overlap. Binding aliases use the latest sampled writer on the same recording list. Image overlap is coarse. CPU hints and input matches cannot prove GPU execution, cache safety or time saved.'
} | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
