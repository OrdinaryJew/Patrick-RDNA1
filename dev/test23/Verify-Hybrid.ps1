[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test23 *') {
    throw 'Expected an isolated Test 23 fixture.'
}
$folder=Join-Path $Root 'hybrid23'
[void][IO.Directory]::CreateDirectory("$folder\Manual01-100")
$reader=Join-Path $PSScriptRoot 'Hybrid.ps1'
$out="$folder\test23-candidates.csv"
$summary="$folder\test23-hybrid.csv"
$catalog="$folder\patrick-catalog23.csv"
$tiles="$folder\patrick-tiles23.txt"
$commands="$folder\patrick-pairs23.txt"
$profile="$folder\active-profile.txt"
@('hybrid23_compiled_total,hybrid23_fallback_total','3,0') | Set-Content "$folder\probe-totals.csv"
$normal='1111223344556677,8899aabbccddeeff'
$single='1111223344556677,9999aabbccddeeff'
$outside='2222223344556677,9999aabbccddeeff'
$unknown='3333223344556677,8899aabbccddeeff'
$timed='4444223344556677,8899aabbccddeeff'
$learned='5555223344556677,8899aabbccddeeff'
@('Generation=23','ProfileGpu=True','CaptureMode=Diagnostic','LocalReuseRequested=True') | Set-Content -LiteralPath $profile -Encoding ASCII
@('Mesh,Pixel,Variants,Ready,Compact,Indexed,OriginalBytes,PackedBytes,Status,VariantMask,ReadyMask,CompactMask,IndexedMask,StoresMask,Reason,Original0,Packed0,Original1,Packed1',
    "$normal,2,2,1,2,8192,7168,Ready,3,3,1,3,2,Both,4096,3072,4096,4096",
    "$single,1,1,0,0,4096,4096,Partial,1,1,0,0,0,Single,4096,4096,,",
    "$unknown,0,0,0,0,0,0,Blocked,0,0,0,0,0,NoAudit,,,,"
) | Set-Content -LiteralPath $catalog -Encoding ASCII
@('mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard',
    "$normal,,runtime,compact_accepted,,,,,,,,,,,",
    "$normal,,runtime,indexed_accepted,,,,,,,,,,,",
    "$learned,,runtime,unknown_pair,,,,,,,,,,,",
    "$learned,,runtime,unknown_pair,,,,,,,,,,,"
) | Set-Content -LiteralPath "$folder\native.assets.csv" -Encoding ASCII
@('Mesh,Pixel,Direct,Indirect,Ordered,Shared',
    "$normal,2,0,2,0","$normal,1,3,1,1","$outside,0,8,4,0","$outside,1,0,2,1",'invalid'
) | Set-Content -LiteralPath $commands -Encoding ASCII
@('UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local',
    "10000,7,$normal,1,2,3072,64,1,16,123456789abcdef0,aaaaaaaaaaaaaaaa,3,0,1",
    "11000,7,$normal,1,2,3072,64,1,16,123456789abcdef0,aaaaaaaaaaaaaaaa,1,0,1",
    "14000,8,$normal,0,1,3072,64,1,16,123456789abcdef0,aaaaaaaaaaaaaaaa,2147483648,0,1",
    "15000,9,$normal,0,1,3072,64,1,16,123456789abcdef0,-,0,0,0",
    "16000,10,$normal,0,1,3072,64,1,16,123456789abcdef0,aaaaaaaaaaaaaaaa,7,2,1",
    "17000,11,$normal,0,0,3072,64,1,0,-,-,0,0,1",
    "18000,11,$normal,0,1,3072,64,1,0,-,-,0,0,1",
    "20000,12,$single,1,1,4096,64,1,8,123456789abcdef0,aaaaaaaaaaaaaaaa,1,0,1",
    "20000,12,$single,1,1,4096,64,1,8,123456789abcdef0,aaaaaaaaaaaaaaaa,1,0,1",
    "21000,13,$single,1,1,4096,64,0,8,123456789abcdef0,aaaaaaaaaaaaaaaa,1,0,1",
    "21000,13,$single,1,1,4096,64,1,8,123456789abcdef0,aaaaaaaaaaaaaaaa,4294967296,0,1",
    "21000,13,$single,1,0,4096,64,1,8,123456789abcdef0,aaaaaaaaaaaaaaaa,1,0,1",
    "21000,13,$single,1,1,4096,64,1,8,-,-,0,0,1",
    "21000,13,$single,1,1,40960,64,1,8,123456789abcdef0,aaaaaaaaaaaaaaaa,1,0,1",
    "21000,13,$single,1,1,4096,64,1,8,123456789abcdef0,aaaaaaaaaaaaaaaa,1,0,0",
    "21000,13,$single,1,1,4096,64,1,8,123456789abcdef0,aaaaaaaaaaaaaaaa,7,0,1",
    'truncated'
) | Set-Content -LiteralPath $tiles -Encoding ASCII
@('Event,QPC,UTC','Road,1,1970-01-01T00:00:10.000Z','Guardrail,2,1970-01-01T00:00:14.000Z',
    'Reference,3,1970-01-01T00:00:16.000Z','Reference,4,1970-01-01T00:00:20.000Z',
    'Other,5,1970-01-01T00:00:10.000Z','Road,6,invalidZ'
) | Set-Content -LiteralPath "$folder\events.csv" -Encoding ASCII
@('Segment,WindowsUsed,WindowsSeen','Manual01-100,8,8') | Set-Content -LiteralPath "$folder\test23-draws.csv" -Encoding ASCII
@('Segment,BenchmarkEligible','Manual01-100,True') | Set-Content -LiteralPath "$folder\test23-capture.csv" -Encoding ASCII
@('Stage,TimingStatus,MsPerFrame',
    '"mesh compute: [mesh 1111223344556677, pixel 8899aabbccddeeff]",OK,1.25',
    '"mesh raster: [mesh 1111223344556677, pixel 8899aabbccddeeff]",OK,0.375',
    '"mesh raster: [mesh 2222223344556677, pixel 9999aabbccddeeff]",OK,5',
    '"mesh raster: [mesh 2222223344556677, pixel 9999aabbccddeeff]",OK,4',
    '"mesh compute: [mesh 4444223344556677, pixel 8899aabbccddeeff]",OK,0.9',
    '"mesh raster: [mesh 4444223344556677, pixel 8899aabbccddeeff]",invalid,4'
) | Set-Content -LiteralPath "$folder\Manual01-100\mesh-pipelines.csv" -Encoding ASCII

@('Program,TimingStatus,MeanMs',
    '"mesh compute: [mesh 1111223344556677, pixel 8899aabbccddeeff]",OK,1.25',
    '"mesh raster: [mesh 1111223344556677, pixel 9999aabbccddeeff]",OK,9E-05',
    '"mesh raster: [mesh 1111223344556677]",OK,7.812'
) | Set-Content -LiteralPath "$folder\Manual01-100\mesh-sensitivity.csv" -Encoding ASCII
& $reader -Output $folder
$rows=@(Import-Csv -LiteralPath $out)
$sum=Import-Csv -LiteralPath $summary
$top=$rows[0]
if ($rows.Count -ne 6 -or "$($top.Mesh),$($top.Pixel)" -ne $normal -or $top.ManualPairTotalMs -ne '1.625' -or
    $top.Layout -ne 'Ready' -or $top.ReadyMask -ne '3' -or $top.Direct -ne '3' -or $top.Indirect -ne '3' -or
    $top.Ordered -ne '3' -or $top.Shared -ne '1' -or $top.CommandRows -ne '2' -or $top.KnownStride -ne '4' -or
    $top.Visible -ne '4' -or $top.Local -ne '3' -or $top.HitBlocks -ne '4' -or $top.HitMaskUnion -ne '2147483651' -or
    $top.LiveFaces -ne '64' -or $top.MatchedFaces -ne '16' -or $sum.LiveFaces -ne '88' -or $sum.MatchedFaces -ne '28' -or
    $top.Culled -ne '1' -or $top.Empty -ne '1' -or $top.MismatchFaces -ne '2' -or $top.MismatchSamples -ne '1' -or
    $top.TopShapeEpochs -ne '3' -or $top.TopBodyEpochs -ne '2' -or $top.CompleteBodies -ne '3' -or
    $top.RepeatedBodies -ne '1' -or $top.RepeatedShapes -ne '1' -or $top.NearRoad -ne '2' -or $top.NearGuardrail -ne '1' -or
    $top.NearReference -ne '0' -or $top.ConflictingWindows -ne '1') { throw 'Invalid hybrid join, timing or sampled recurrence.' }
$pipelineOnly=$rows | Where-Object RuntimeUnknownPair -eq 'True'
if ($pipelineOnly.PipelineRows -ne '2' -or $pipelineOnly.Observed -ne 'False' -or $sum.UnknownPairDecisions -ne '1' -or
    $sum.PipelinePairs -ne '2' -or $top.IndexedAccepted -ne 'True' -or $top.ReducedAccepted -ne 'True') {
    throw 'Runtime decisions lost or mistaken for executed draws.'
}
$one=$rows | Where-Object Layout -eq 'Partial'
$dup=$rows | Where-Object TimingCoverage -eq 'Duplicate'
if ($one.MeasuredStageMs -ne '0.00009' -or $one.TopBodyEpochs -ne '1' -or $one.RepeatedShapes -ne '0' -or $one.NearReference -ne '3' -or
    "$($rows[1].Mesh),$($rows[1].Pixel)" -ne $timed -or $rows[1].Layout -ne 'Outside' -or
    $rows[1].ManualPairTotalMs -or $rows[1].Direct -or $rows[1].MeasuredStageMs -ne '0.9' -or
    $dup.Indirect -ne '8' -or $dup.MeasuredStageMs -or $sum.OutsideCatalog -ne '2' -or $sum.ObservedPairs -ne '4' -or
    $sum.SampleRejected -ne '7' -or $sum.CommandRejected -ne '2' -or $sum.Commands -ne '14' -or
    $sum.CommandsWithPreparedReader -ne '6' -or $sum.SamplePairs -ne '2' -or $sum.PairsRepeatingShape -ne '1' -or
    $sum.PairsRepeatingBody -ne '1' -or $sum.RoadMarkers -ne '1' -or $sum.NearReference -ne '3' -or
    @($rows | Where-Object AuthorizesReplay -ne 'False').Count) { throw 'Coverage or mixed timing evidence was misclassified.' }

@('hybrid23_compiled_total,hybrid23_fallback_total','2,1') | Set-Content "$folder\probe-totals.csv"
& $reader -Output $folder
if ((Import-Csv $summary).MatchedFaces -ne '0') { throw 'Stale index hit mask accepted after pipeline fallback' }
@('hybrid23_compiled_total,hybrid23_fallback_total','3,0') | Set-Content "$folder\probe-totals.csv"

# An incomplete benchmark still supplies diagnostic samples. A missing
# index cannot establish which shader pairs were absent at preload.
@('Segment,WindowsUsed,WindowsSeen','Manual01-100,7,8') | Set-Content -LiteralPath "$folder\test23-draws.csv" -Encoding ASCII
Remove-Item -LiteralPath $catalog -Force
& $reader -Output $folder
$sum=Import-Csv -LiteralPath $summary
if ($sum.OutsideCatalog -or $sum.CatalogState -ne 'Missing' -or $sum.TimingSegment -or
    $sum.TimedPairs -ne '0' -or $sum.ObservedPairs -ne '3' -or $sum.Visible -ne '7') { throw 'Incomplete diagnostic was misreported.' }
@('Generation=23','ProfileGpu=False','CaptureMode=Clean') | Set-Content -LiteralPath $profile -Encoding ASCII
& $reader -Output $folder
if ([IO.File]::Exists($out) -or [IO.File]::Exists($summary)) { throw 'Clean run included stale hybrid reports.' }
Write-Host 'Test 23 shader coverage, sample recurrence, markers, timing and corruption fixtures passed.'

# The user-visible receipt must distinguish learning, actual hits, the
# clean control, incomplete capture and a pipeline fallback.
$receipt="$PSScriptRoot\Receipt.ps1"
$proof="$folder\test23-reuse.csv"
@('Generation=23','ProfileGpu=True','CaptureMode=Diagnostic','LocalReuseRequested=True') | Set-Content $profile
@('Requested=true','Loaded=4','Seeds=0','Audit=true') | Set-Content "$folder\patrick-local23.txt"
@('Selected=2','Observed=6','Samples=128') | Set-Content "$folder\patrick-learned23.txt"
@('LiveFaces,MatchedFaces,MismatchFaces,SampleRejected','400,20,0,0') | Set-Content $summary
@('Segment,WindowsUsed,WindowsSeen,hybrid23_shared_direct,hybrid23_shared_indirect,hybrid23_eligible',
    'Manual01-100,8,8,25,5,150') | Set-Content "$folder\test23-draws.csv"
& $receipt -Output $folder
$row=Import-Csv $proof
if ($row.Source -ne 'Learned' -or $row.SampledFacePct -ne '5' -or $row.ManualSharedPct -ne '20' -or
    $row.SelectedForNextRun -ne '2' -or (Import-Csv "$folder\test23-mesh-only.csv").MeanMs -ne '7.812') {
    throw "Missing local or mesh-only evidence $row"
}
@('hybrid23_compiled_total,hybrid23_fallback_total','1,1') | Set-Content "$folder\probe-totals.csv"
& $receipt -Output $folder
if ((Import-Csv $proof).SampledFacePct) { throw 'Reported a hit after compiler fallback' }
@('Generation=23','ProfileGpu=False','CaptureMode=Clean','LocalReuseRequested=False') | Set-Content $profile
@('Requested=false','Loaded=0','Seeds=0','Audit=false') | Set-Content "$folder\patrick-local23.txt"
@('Segment,BenchmarkEligible','Manual01-100,False') | Set-Content "$folder\test23-capture.csv"
& $receipt -Output $folder
$row=Import-Csv $proof
if ($row.Source -ne 'Control' -or $row.ManualSharedPct -or $row.SampledFacePct) { throw 'Scored incomplete control' }
