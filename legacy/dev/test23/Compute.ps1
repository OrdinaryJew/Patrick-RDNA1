# Dispatch sampling sees bindings, not reads, writes, static content or
# causality. Keep the independent GPU timer denominators intact. In
# particular, never divide program time among the sampled dispatches.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test23-compute.csv'
$summary=Join-Path $Output 'test23-compute-summary.csv'
foreach ($file in $dest,$summary) {
    if ([IO.File]::Exists($file)) { Remove-Item -LiteralPath $file -Force }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '23' -or $meta.ProfileGpu -ne 'True' -or $meta.CoarseGpu -eq 'True' -or
    $meta.CaptureMode -notin 'Diagnostic','AMD Profile') { return }
$path=Join-Path $Output 'patrick-compute23.txt'
$receipt=Join-Path $Output 'test23-capture.csv'
if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 12MB -or ![IO.File]::Exists($receipt)) { return }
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

function New-ComputeGroup23 {
    @{Epochs=@{};MeshEpochs=@{};Shapes=@{};Readers=@{};Max=[long[]]::new(24)
        Samples=0;Direct=0;Unknown=0;Special=0;Mesh=0;Args=0;Pixel=0;Compute=0;Screen=0;InputScreen=0
        LargestPixels=0L;Groups='';Threads='';Image='';Mean=$null}
}
$groups=@{}; $totalMs=0.0
foreach ($r in (Import-Csv -LiteralPath "$dir\compute-sensitivity.csv")) {
    if ($r.Program -cnotmatch '^[0-9a-f]{16}$' -or $groups.ContainsKey($r.Program) -or $groups.Count -ge 4096 -or
        $r.TimingStatus -ne 'OK' -or $r.Frames -ne $gpu.Frames -or $r.Windows -ne $gpu.Windows -or
        $r.MeanMs -notmatch $number) { return }
    $g=New-ComputeGroup23
    $g.Mean=[double]$r.MeanMs
    $totalMs+=$g.Mean; $groups[$r.Program]=$g
}
# compute-sensitivity uses rounded means. Reject a broken timing join
# instead of comparing a small partial total to the full compute budget.
if (!$groups.Count -or [math]::Abs($totalMs-[double]$gpu.ComputeMs) -gt (0.0001+0.000005*$groups.Count)) { return }
$header='Segment,Epoch,UtcMs,Program,Indirect,X,Y,Z,Tx,Ty,Tz,Maximum,ReadBuffers,MaxReadBytes,ReadImages,ScreenReads,WriteBuffers,MaxWriteBytes,WriteImages,ScreenWrites,Width,Height,Unknown,Special,ComputeLink,MeshLink,PixelLink,ArgsLink'
$syntax='^[0-9]{1,20},[0-9]{1,20},[0-9]{13},[0-9a-f]{16},[01],(?:[0-9]{1,18},){18}[01],(?:[0-9a-f]{16},){3}[0-9a-f]{16}$'
$zero='0000000000000000'; $kinds='Compute','Mesh','Pixel','Args'
$lines=0; $bad=0; $used=0; $epochs=@{}
foreach ($line in [IO.File]::ReadLines($path)) {
    $lines++
    if ($lines -eq 1) { if ($line -cne $header) { return }; continue }
    if ($lines -gt 32769) { return }
    if ($line.Length -gt 384 -or $line -cnotmatch $syntax) { $bad++; continue }
    $f=$line.Split(',')
    if ($f[0] -cne $qpc -or [long]$f[2] -lt $start -or [long]$f[2] -ge $end) { continue }
    $id=$f[3]; $epoch=$f[1]; $indirect=$f[4] -eq '1'
    if (($indirect -and ($f[5] -ne '0' -or $f[6] -ne '0' -or $f[7] -ne '0')) -or
        (!$indirect -and $f[11] -ne '0') -or [long]$f[15] -gt [long]$f[14] -or [long]$f[19] -gt [long]$f[18] -or
        [long]$f[20] -gt 16384 -or [long]$f[21] -gt 16384 -or
        ($f[16] -eq '0' -and $f[18] -eq '0' -and ($f[24..27] -ne $zero).Count) -or $f[24..27] -contains $id) {
        $bad++; continue
    }
    if (!$groups.ContainsKey($id)) {
        if ($groups.Count -ge 4096) { return }
        $groups[$id]=New-ComputeGroup23
    }
    $g=$groups[$id]; $used++; $g.Samples++; $epochs[$epoch]=$true; $g.Epochs[$epoch]=$true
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
    }
}
$result | Sort-Object WholeProgramMs,Samples -Descending | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
[pscustomobject][ordered]@{
    Segment=$segment; Mode=$meta.CaptureMode; Frames=$gpu.Frames; TimingCoveragePct=$gpu.CoveragePct
    ComputeMs=$gpu.ComputeMs; SampledProgramsMs=[math]::Round($covered,6)
    MeshAliasProgramsMs=[math]::Round($mesh,6); MultiEpochMeshAliasProgramsMs=[math]::Round($repeated,6)
    ScreenOutputProgramsMs=[math]::Round($screen,6); Samples=$used; Epochs=$epochs.Count; UntimedPrograms=$unmatched
    RejectedRows=$bad; AtRowLimit=($lines -ge 32769)
    Interpretation='Whole-program times overlap across categories. Sampled aliases do not establish use, static ownership or recoverable time.'
} | Export-Csv -LiteralPath $summary -NoTypeInformation -Encoding UTF8
