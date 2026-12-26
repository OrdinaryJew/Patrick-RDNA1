# One CPU recording list per dependency chain. The latest sampled writer
# is a candidate only. Never divide GPU time among the sampled dispatches.
# Content matches refer to small CPU-readable buffers and root constants,
# never to complete scene state or the data the GPU actually consumed.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test28-compute.csv'
$summary=Join-Path $Output 'test28-compute-summary.csv'
$slotReport=Join-Path $Output 'test28-compute-inputs.csv'
$writerReport=Join-Path $Output 'test28-writers.csv'
foreach ($file in $dest,$summary,$slotReport,$writerReport) {
    if ([IO.File]::Exists($file)) { Remove-Item -LiteralPath $file -Force }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '28' -or $meta.ProfileGpu -ne 'True' -or $meta.CoarseGpu -eq 'True' -or
    $meta.CaptureMode -ne 'Diagnostic') { return }
$path=Join-Path $Output 'patrick-compute24.txt'
$receipt=Join-Path $Output 'test28-capture.csv'
if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 32MB -or ![IO.File]::Exists($receipt)) { return }
# Bind to each independently validated 180 s segment. A Start marker can remain
# current after End, so enforce the wall-clock bounds as well as the ID.
$valid=@(Import-Csv -LiteralPath $receipt | Where-Object { $_.BenchmarkEligible -eq 'True' -and
    $_.ManualComplete -eq 'True' -and $_.Mode -eq $meta.CaptureMode })
$header='Segment,Epoch,UtcMs,Program,Indirect,X,Y,Z,Tx,Ty,Tz,Maximum,ReadBuffers,MaxReadBytes,ReadImages,ScreenReads,WriteBuffers,MaxWriteBytes,WriteImages,ScreenWrites,Width,Height,Unknown,Special,ComputeLink,MeshLink,PixelLink,ArgsLink,BufferOverlapBytes,ImageMatches,PriorWrites,LaterWrite,RangeLimit,BindingRepeat,UnknownSize,UnknownTable,ArgumentState,HintX,HintY,HintZ,Omitted,Dropped,Hot,InputEvidence'
$syntax='^[0-9]{1,20},[0-9]{1,20},[0-9]{13},[0-9a-f]{16},[01],(?:[0-9]{1,18},){18}[01],(?:[0-9a-f]{16},){4}[0-9]{1,20},(?:[0-9]{1,9},){2}[01],[01],[012],[0-9]{1,6},[0-9]{1,6},[0-3],(?:[0-9]{1,5},){3}[0-9]{1,4},[0-9]{1,18},[01],[0-5]$'
if (!$valid.Count -or $valid.Count -gt 512) { return }
# Partition in one pass. The same QPC may never score twice. Each of the
# first three recording windows has an independent native sampling budget.
$byQpc=@{}
foreach ($entry in $valid) {
    if ($entry.Segment -cnotmatch '^(Manual[0-9]+)-([0-9]{1,20})$') { return }
    $key=$Matches[2]
    if ($byQpc.ContainsKey($key)) { return }
    $byQpc[$key]=@{Rows=[Collections.Generic.List[string]]::new(); Details=[Collections.Generic.List[string]]::new()}
}
$totalLines=0
$malformed=0
foreach ($line in [IO.File]::ReadLines($path)) {
    $totalLines++
    if ($totalLines -eq 1) { if ($line -cne $header) { return }; continue }
    if ($totalLines -gt 60481) { return }
    if ($line.Length -gt 512 -or $line -cnotmatch $syntax) { $malformed++; continue }
    $key=$line.Substring(0,$line.IndexOf(','))
    if ($byQpc.ContainsKey($key)) {
        if ($byQpc[$key].Rows.Count -ge 20160) { return }
        $byQpc[$key].Rows.Add($line)
    }
}
$slotHeader='Segment,Epoch,UtcMs,Program,Indirect,Kind,Slot,Dword,Resource,Bytes,Width,Height,FirstMip,Binding,Probe,Content,Neighbor,Links,OverlapBytes'
$slotFile=Join-Path $Output 'patrick-inputs25.txt'
$watched='39f0e9aeb156a61c','8bbcbda6008eaa37','df11dcd012cd7382','2dc364df5d3278b8','776d835da5ffa646'
$blockedReads='HeapFeed','ShadowOwned','UnmappedPiece','RegionOwned','ReadFailed'
$slotSyntax='^[0-9]{1,20},[0-9]{1,20},[0-9]{13},(' + ($watched -join '|') +
    '),[01],(Special|Arguments|Constants|RootCBV|RootSRV|RootUAV|CBV|SRV|UAV),[0-9]{1,4},[0-9]{1,10},(Root|Memory|Structures|Indexed|Buffer|Image|BaseImage|RootMissing|UnknownSize|HeapMissing|Unsupported|OtherDimension|NoCopy|NoView),[0-9]{1,20},[0-9]{1,5},[0-9]{1,5},([0-9]|[12][0-9]|3[01]|99),[012],(Unknown|Constants|Output|InPlace|Texture|NoShadow|Blocked|Outside|Pending|Deferred|InFlight|Whole|Windows|' +
    ($blockedReads -join '|') + '),[012],[0-9a-f]{16},[0-9]{1,9},[0-9]{1,20}$'
$slotLines=0; $slotInvalid=0
if ([IO.File]::Exists($slotFile) -and [IO.FileInfo]::new($slotFile).Length -le 16MB) {
    foreach ($line in [IO.File]::ReadLines($slotFile)) {
        $slotLines++
        if ($slotLines -eq 1) { if ($line -cne $slotHeader) { $slotInvalid++; break }; continue }
        if ($slotLines -gt 48001) {
            foreach ($part in $byQpc.Values) { $part.Details.Clear() }
            $slotInvalid++; break
        }
        if ($line.Length -gt 320 -or $line -cnotmatch $slotSyntax) { $slotInvalid++; continue }
        $key=$line.Substring(0,$line.IndexOf(','))
        if ($byQpc.ContainsKey($key)) { $byQpc[$key].Details.Add($line) }
    }
}

function Write-PatrickCompute25([string]$segment) {
    $scene,$qpc=$segment -split '-',2
    $part=$byQpc[$qpc]
    if (!$part.Rows.Count) { return }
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

    function New-ComputeGroup25 {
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
        $g=New-ComputeGroup25
        $g.Mean=[double]$r.MeanMs
        $totalMs+=$g.Mean; $groups[$r.Program]=$g
    }
    # compute-sensitivity uses rounded means. Reject a broken timing join
    # instead of comparing a small partial total to the full compute budget.
    if (!$groups.Count -or [math]::Abs($totalMs-[double]$gpu.ComputeMs) -gt (0.0001+0.000005*$groups.Count)) { return }
    $zero='0000000000000000'; $kinds='Compute','Mesh','Pixel','Args'
    $used=0; $epochs=@{}; $periods=@{}; $first=180000L; $last=0L; $dropped=0L; $trimmed=0L
    $hotRows=0; $hints=0; $rangeLimit=0; $repeats=0; $changes=0
    $bad=$malformed; $observed=@{}; $writers=@{}
    foreach ($line in $part.Rows) {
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
        if ($id -cin $watched) {
            $observed[($f[1..4] -join ',')]=$true
        }
        if (!$groups.ContainsKey($id)) {
            if ($groups.Count -ge 4096) { return }
            $groups[$id]=New-ComputeGroup25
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
            # Retain every mesh example from accepted rows, including less
            # frequent consumers beyond the first one in the program summary.
            if ($name -in 'Args','Mesh') {
                $key=$id+'/'+$name+'/'+$link
                if (!$writers.ContainsKey($key)) {
                    $writers[$key]=@{Program=$id;Mesh=$link;Kind=$name;Epochs=@{};Periods=@{}
                        Samples=0;Changed=0;Unresolved=0;Limited=0;Replaced=0}
                }
                $w=$writers[$key]
                $w.Samples++; $w.Epochs[$epoch]=$true; $w.Periods[$period]=$true
                if ($f[33] -eq '2') { $w.Changed++ }
                if ($f[22] -ne '0' -or $f[23] -ne '0') { $w.Unresolved++ }
                if ($f[32] -eq '1') { $w.Limited++ }
                if ($f[31] -eq '1') { $w.Replaced++ }
            }
        }
    }
    if (!$used) { return }
    if ($writers.Count) {
        $edges=foreach ($w in $writers.Values) {
            [pscustomobject]@{
                Segment=$segment; Program=$w.Program; Mesh=$w.Mesh
                Reader=$(if ($w.Kind -eq 'Args') { 'DispatchX' } else { 'MeshInput' })
                WholeProgramMs=$groups[$w.Program].Mean
                Samples=$w.Samples; Epochs=$w.Epochs.Count; Sampled30sPeriods=$w.Periods.Count
                WriterBindingChanges=$w.Changed; UnresolvedOrSpecial=$w.Unresolved
                LaterWrites=$w.Replaced; RangeLimits=$w.Limited
                Scope='Sampled same-list overlap by mesh shader only'; AuthorizesReplay=$false
            }
        }
        $edges | Sort-Object Mesh,Reader,Program |
            Export-Csv -LiteralPath $writerReport -NoTypeInformation -Encoding UTF8 -Append
    }
    $details=Get-PatrickComputeSlots25 $part.Details $observed $segment $start $end
    if ($details.Rows.Count) {
        $details.Rows | Sort-Object Program,Slot,Dword,Kind |
            Export-Csv -LiteralPath $slotReport -NoTypeInformation -Encoding UTF8 -Append
    }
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
    $result | Sort-Object WholeProgramMs,Samples -Descending | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8 -Append
    [pscustomobject][ordered]@{
        Segment=$segment; Mode=$meta.CaptureMode; Frames=$gpu.Frames; TimingCoveragePct=$gpu.CoveragePct
        ComputeMs=$gpu.ComputeMs; SampledProgramsMs=[math]::Round($covered,6)
        MeshAliasProgramsMs=[math]::Round($mesh,6); MultiEpochMeshAliasProgramsMs=[math]::Round($repeated,6)
        ScreenOutputProgramsMs=[math]::Round($screen,6); Samples=$used; Epochs=$epochs.Count; UntimedPrograms=$unmatched
        RejectedRows=$bad; AtRowLimit=($part.Rows.Count -ge 20160)
        InputSlots=$details.Rows.Count; RejectedInputs=($slotInvalid+$details.Bad); OutsideWindowInputs=$details.Outside
        VaryingInputs=$details.Varying; StableReadCandidates=$details.Stable
        FirstSampleMs=$first; LastSampleMs=$last; Sampled30sPeriods=$periods.Count
        HotSamples=$hotRows; ThinnedRows=$trimmed; DroppedEventsThroughLastSample=$dropped
        RangeLimitSamples=$rangeLimit; CpuIndirectHints=$hints; SameObservedInputs=$repeats; ChangedObservedInputs=$changes
        Interpretation='Whole-program times overlap. Binding aliases use the latest sampled writer on the same recording list. Image overlap is coarse. CPU hints and input matches cannot prove GPU execution, cache safety or time saved.'
    } | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8 -Append
}

# No identities, arguments, plain input bytes or content hashes are exported.
# Probe outcomes are comparisons within the same program, slot and segment.
# A recording-list overlap only identifies a possible producer or consumer.
function Get-PatrickComputeSlots25($lines,$observed,[string]$segment,[long]$start,[long]$end) {
    $slots=@{}
    $bad=0
    $outside=0
    $varying=0
    $stable=0
    foreach ($line in $lines) {
        $f=$line.Split(',')
        # The end marker may trail the capture clock by several seconds.
        if ([long]$f[2] -lt $start -or [long]$f[2] -ge $end) { $outside++; continue }
        $stamp=$f[1..4] -join ','
        if (!$observed.ContainsKey($stamp)) { $bad++; continue }
        $kind=$f[5]
        $resource=$f[8]
        $probe=$f[14]
        $outputSlot=$kind -in 'RootUAV','UAV'
        $isImage=$resource -in 'Image','BaseImage'
        $isBuffer=$resource -eq 'Buffer'
        $bytes=[decimal]$f[9]
        $width=[int]$f[10]
        $height=[int]$f[11]
        $links=[int]$f[17]
        if (($isBuffer -ne ($bytes -gt 0)) -or
            ($isImage -and ($width -lt 1 -or $height -lt 1 -or $width -gt 16384 -or $height -gt 16384)) -or
            (!$isImage -and ($width -or $height)) -or
            (($resource -eq 'Image') -ne ($f[12] -ne '99')) -or
            (($kind -eq 'Special') -ne ($resource -in 'Memory','Structures','Indexed')) -or
            (($kind -eq 'Constants') -ne ($resource -eq 'Root')) -or
            (($kind -eq 'Constants') -ne ($probe -eq 'Constants')) -or
            ($kind -eq 'Arguments' -and ($f[4] -ne '1' -or $bytes -ne 12)) -or
            (($links -eq 0) -ne ($f[16] -eq '0000000000000000')) -or
            ($f[18] -ne '0' -and (!$links -or !$isBuffer)) -or
            ($links -and !$isBuffer -and !$isImage) -or
            ($probe -eq 'Whole' -and (!$isBuffer -or $bytes -gt 512)) -or
            ($probe -eq 'Windows' -and $bytes -le 512) -or
            ($probe -cin $blockedReads -and !$isBuffer) -or
            ($f[15] -ne '0' -and $probe -notin 'Whole','Windows','Constants') -or
            (($outputSlot -and ($isBuffer -or $isImage)) -ne ($probe -eq 'Output')) -or
            ($probe -eq 'Texture' -and !$isImage) -or
            (!$isImage -and !$isBuffer -and $probe -notin 'Unknown','Constants')) {
            $bad++; continue
        }
        $key=$f[3..7] -join '/'
        if ($kind -eq 'Special') { $key+='/'+$resource }
        if (!$slots.ContainsKey($key)) {
            if ($slots.Count -ge 1024) { $bad++; continue }
            $slots[$key]=@{
                Id=$f[3]; Indirect=$f[4]; Kind=$kind; Slot=[int]$f[6]; Offset=$f[7]
                Samples=0; Epochs=@{}; Seen=@{}; Resource=@{}; ReadMode=@{}; Neighbors=@{}; Sizes=@{}
                Same=0; Changed=0; Rebound=0; Linked=0; Overlap=0D; Writes=0; InPlace=0
                Screen=0; AllBytes=0; Windows=0; Blocked=0; Complete=0; BlockReasons=@{}
            }
        }
        $s=$slots[$key]
        if ($s.Seen.ContainsKey($stamp)) { $bad++; continue }
        $s.Seen[$stamp]=$true
        $s.Samples++
        $s.Epochs[$f[1]]=$true
        $s.ReadMode[$probe]=$true
        $s.Resource[$resource]=$true
        if ($isImage) {
            $extent=if ($resource -eq 'Image') { "$($width)x$($height) mip $($f[12])" } else { "$($width)x$($height) base" }
            $s.Sizes[$extent]=$true
            if ($resource -eq 'Image' -and (($width -eq 1920 -and $height -in 1080,1088) -or
                ($width -eq 960 -and $height -in 540,544))) { $s.Screen++ }
        } elseif ($isBuffer) {
            $s.Sizes["$bytes bytes"]=$true
        }
        if ($links) {
            $s.Linked++
            $s.Neighbors[$f[16]]=$true
            $s.Overlap=[math]::Max([decimal]$s.Overlap,[decimal]$f[18])
        }
        if ($f[13] -eq '2') { $s.Rebound++ }
        if ($f[15] -eq '1') { $s.Same++ } elseif ($f[15] -eq '2') { $s.Changed++ }
        if ($probe -in 'Pending','Deferred','InFlight') { $s.Writes++ }
        if ($probe -eq 'InPlace') { $s.InPlace++ }
        if ($probe -eq 'Whole') { $s.AllBytes++ }
        if ($probe -eq 'Windows') { $s.Windows++ }
        if ($probe -in 'Whole','Constants') { $s.Complete++ }
        if ($probe -in 'Unknown','Blocked','Outside','NoShadow' -or $probe -cin $blockedReads) {
            $s.Blocked++
            $s.BlockReasons[$probe]=1+[int]$s.BlockReasons[$probe]
        }
    }
    $rows=@(foreach ($s in $slots.Values) {
        if ($s.Changed) { $varying++ }
        $write=$s.Kind -in 'RootUAV','UAV'
        $consistent=(!$bad -and !$slotInvalid -and !$s.Linked -and !$s.Changed -and !$s.Rebound -and
            $s.Complete -eq $s.Samples -and $s.Epochs.Count -eq $s.Samples -and
            $s.Samples -ge 3 -and $s.Same -eq ($s.Samples-1) -and $s.Kind -ne 'Arguments')
        if ($consistent) { $stable++ }
        [pscustomobject][ordered]@{
            Segment=$segment; Program=$s.Id; Indirect=($s.Indirect -eq '1')
            Kind=$s.Kind; Slot=$s.Slot; Dword=$s.Offset; Samples=$s.Samples; Epochs=$s.Epochs.Count
            Resources=(($s.Resource.Keys | Sort-Object) -join '|')
            Observations=(($s.ReadMode.Keys | Sort-Object) -join '|')
            ExtentExamples=(($s.Sizes.Keys | Sort-Object | Select-Object -First 4) -join '|')
            DistinctExtents=$s.Sizes.Count; ScreenOrHalfMipSamples=$s.Screen
            BindingChanges=$s.Rebound; WholeBufferReads=$s.AllBytes; PartialReads=$s.Windows
            SameObservedContent=$s.Same; ChangedObservedContent=$s.Changed
            WriteHazards=$s.Writes; InPlaceSamples=$s.InPlace; Unavailable=$s.Blocked
            HeapFeed=[int]$s.BlockReasons.HeapFeed; ShadowOwned=[int]$s.BlockReasons.ShadowOwned
            UnmappedPiece=[int]$s.BlockReasons.UnmappedPiece; RegionOwned=[int]$s.BlockReasons.RegionOwned
            ReadFailed=[int]$s.BlockReasons.ReadFailed
            AliasRole=if (!$s.Linked) { '' } elseif ($write) { 'Later reader' } else { 'Prior writer' }
            LinkedSamples=$s.Linked; MaxSummedByteOverlap=$s.Overlap
            NeighborExamples=(($s.Neighbors.Keys | Sort-Object | Select-Object -First 4) -join '|')
            FollowUp=if ($s.Kind -eq 'Special') { 'Resolve indirect access before evaluating reuse' }
                elseif ($s.InPlace) { 'Keep read and write ordering' }
                elseif ($write) { 'Confirm consumers and output lifetime on GPU' }
                elseif ($s.Changed) { 'Observed input changes. Keep live' }
                elseif ($s.Writes -or $s.Linked) { 'Trace the GPU producer before considering reuse' }
                elseif ($s.Kind -eq 'Arguments') { 'Verify the actual GPU arguments' }
                elseif ($s.Blocked) { 'Resolve unavailable views or GPU ownership' }
                elseif ($s.Screen) { 'Measure screen-space cost and selected mip' }
                elseif ($s.Windows) { 'Partial reads only. Check complete contents' }
                elseif ($consistent) { 'Check this input alone against a CPU reference' }
                else { 'More input evidence required' }
        }
    })
    @{Rows=$rows; Bad=$bad; Outside=$outside; Varying=$varying; Stable=$stable}
}
foreach ($entry in $valid) { Write-PatrickCompute25 $entry.Segment }
