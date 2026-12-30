param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$cache=Join-Path $Root 'surface cache'
$report=Join-Path $Root 'surface results'
[void][IO.Directory]::CreateDirectory("$cache\PatrickGeometry24")
[void][IO.Directory]::CreateDirectory($report)
$archive="$cache\PatrickGeometry24\pc-proof37.local"
$store="$cache\PatrickGeometry24\pc-surface38.local"
$detail="$report\test61-road-build.csv"
$summary="$report\test61-road-coverage.csv"
$rails="$report\test61-guardrails.csv"
$railSummary="$report\test61-guardrail-coverage.csv"
$tags="$report\patrick-geometry38.txt"
$scriptPath="$PSScriptRoot\RoadBuild.ps1"
# Nine synthetic three-vertex P35G records (132 bytes each, stride 20).
# 0/1 form a perspective quad. 2/3 have translated clip anchors, 4 changes
# a material attribute, 5 raises one corner, 6/7 are flat, 8 has a seam.
$stream=[IO.MemoryStream]::new([Convert]::FromBase64String('CzA2dW9hYGBgZYAANijNDMQiIAYThM3IgAqKb6xq19+nwwiSASphmDVz5n6ITIM9kHBghIjZI4tB1EkC1TWA1NqDxEFmB5Dphq5y70nfFt2sQHIDNvvske1jobIblkpvVp/E/I0Z5gZbrukY4fBNYw6Gu2y5xKnmBqNPFzavTr9jBnMDNvu+achghAM13RAvMVluQQ1HFCluYKWyG7xyPrGsErFkJMYN0HRB9XBgf/jCcKpqzktEmpSEpgeI2YzwNIkQo3a+mG0Vf5djdeB0JDdgs4+2+cJJOvNSnJMBrrjgJCFNAgA='))
$inflate=[IO.Compression.DeflateStream]::new($stream,[IO.Compression.CompressionMode]::Decompress)
$pages=[IO.MemoryStream]::new()
try { $inflate.CopyTo($pages); $bytes=$pages.ToArray() }
finally { $inflate.Dispose(); $stream.Dispose(); $pages.Dispose() }
if ($bytes.Length -ne 1188) { throw 'Incorrect test data.' }
function New-SurfaceObservation([long]$Start) {
    @('Generation=61','ProfileGpu=True','CaptureMode=Diagnostic','Proof35=True',"ArchiveStart37=$Start") |
        Set-Content -LiteralPath "$report\active-profile.txt" -Encoding ASCII
    'Offset,Epoch,Pass,Mesh,Pixel,Stamp' | Set-Content -LiteralPath $tags -Encoding ASCII
}
function Add-SurfaceObservation([int]$Piece,[int]$Epoch,[int]$Pass=1) {
    $file=[IO.File]::Open($archive,[IO.FileMode]::Append,[IO.FileAccess]::Write)
    try { $offset=$file.Length; $file.Write($bytes,132*$Piece,132) }
    finally { $file.Dispose() }
    if ($Pass -lt 0) { return }
    $stamp=[BitConverter]::ToUInt64($bytes,132*$Piece+56)
    ('{0},{1},{2:x16},{3:x16},{4:x16},{5:x16}' -f $offset,$Epoch,$Pass,5,6,$stamp) |
        Add-Content -LiteralPath $tags -Encoding ASCII
}
function Test-SurfaceRejection {
    'stale' | Set-Content -LiteralPath $rails,$railSummary
    $rejected=$false
    try { & $scriptPath -Output $report -Cache $cache } catch { $rejected=$true }
    if (!$rejected -or (Test-Path $detail) -or (Test-Path $summary) -or (Test-Path $rails) -or (Test-Path $railSummary)) { throw 'Invalid observation was accepted.' }
}

New-SurfaceObservation 0
Add-SurfaceObservation 0 100
Add-SurfaceObservation 1 100
@('Mesh,Pixel,ManualPairComputeMs,ManualPairRasterMs','0000000000000005,0000000000000006,0.31,0.02') |
    Set-Content "$report\test61-hybrid-pairs.csv" -Encoding ASCII
@('Segment,Mesh,Pixel,FullStored,Family,Locator,Extended',
    'Session,0000000000000005,0000000000000006,81,6,2,4',
    'Manual01-100,0000000000000005,0000000000000006,3,5,2,1',
    'Manual01-100,0000000000000005,0000000000000007,33,15,5,2') |
    Set-Content "$report\test61-static-pairs.csv" -Encoding ASCII
@('Mesh,Pixel,Epoch,Result,Reason,Slot,Dword,Bytes,Locator,Tables,RootViews',
    '0000000000000005,0000000000000006,1,Guarded,TableOwnership,1,0,128,0,1,1') |
    Set-Content "$report\patrick-source41.txt" -Encoding ASCII
& $scriptPath -Output $report -Cache $cache
$rows=@(Import-Csv $detail)
$stats=Import-Csv $summary
if ($rows.Count -ne 1 -or $rows[0].JoinedCharts -ne 1 -or $rows[0].BroadCandidates -ne 1 -or
    [int]$rows[0].CandidateCenterX1080p -ne 960 -or [int]$rows[0].CandidateCenterY1080p -ne 821 -or
    [int]$rows[0].PeakLowerCenterPixels -ne 315187 -or $rows[0].ConfirmedRoad -ne 'False' -or
    $rows[0].ManualPairFullStored -ne '3' -or $rows[0].ManualPairLiveIndexed -ne '8' -or
    $rows[0].SessionInputChecks -cne 'TableOwnership/s1/d0' -or
    $rows[0].ManualWholePairComputeMs -ne '0.31' -or $rows[0].ManualWholePairRasterMs -ne '0.02' -or
    $stats.PriorCharts -ne 0 -or $stats.RepeatedShape -ne 0 -or $stats.StoredCharts -ne 1 -or
    $stats.AuthorizesReplay -ne 'False') { throw 'Incorrect first-drive surface assembly.' }
$data=[IO.File]::ReadAllBytes($store)
if ((Test-Path $rails) -or (Import-Csv -LiteralPath $railSummary).GuardrailCandidates -ne 0) {
    throw 'Broad road-like quad became a guardrail lead.'
}
if ($data.Length -ne 184 -or [Text.Encoding]::ASCII.GetString($data,0,4) -ne 'P38C' -or
    [BitConverter]::ToInt32($data,56) -ne 4 -or [BitConverter]::ToInt32($data,60) -ne 6 -or
    ($data[116..127] -join ',') -ne '0,0,1,0,2,0,1,0,3,0,2,0' -or
    [BitConverter]::ToSingle($data,152) -ne 0.5 -or [BitConverter]::ToSingle($data,156) -ne 1 -or
    [BitConverter]::ToUInt32($data,172) -ne 4) { throw 'Unexpected indices, affine coordinates or attributes.' }
New-SurfaceObservation 264
# The second drive also reverses the submission order.
Add-SurfaceObservation 3 10
Add-SurfaceObservation 2 10
Add-SurfaceObservation 2 11
Add-SurfaceObservation 4 11
Add-SurfaceObservation 2 12
Add-SurfaceObservation 5 12
Add-SurfaceObservation 6 13
Add-SurfaceObservation 7 13
Add-SurfaceObservation 2 14
Add-SurfaceObservation 8 14
Add-SurfaceObservation 2 15
Add-SurfaceObservation 3 15 2
Add-SurfaceObservation 2 16
Add-SurfaceObservation 3 17
Add-SurfaceObservation 2 18
Add-SurfaceObservation 3 18 -1
& $scriptPath -Output $report -Cache $cache
$rows=@(Import-Csv $detail)
$stats=Import-Csv $summary
if ($rows.Count -ne 1 -or $rows[0].SingleTriangleComponents -ne 8 -or $rows[0].UnstableOrNonPlanar -ne 1 -or
    $rows[0].Reordered -ne 1 -or $stats.ArchiveRows -ne 18 -or
    $stats.NewRecords -ne 16 -or $stats.TaggedRecords -ne 15 -or $stats.MissingMetadata -ne 1 -or
    $stats.JoinedComponents -ne 4 -or $stats.JoinedCharts -ne 3 -or $stats.CandidateCharts -ne 2 -or
    $stats.RepeatedShape -ne 2 -or $stats.RepeatedAttributes -ne 1 -or $stats.VerifiedFreshAnchors -ne 1 -or
    $stats.AttributeLookups -lt 1 -or $stats.MovingPerspectiveMatches -ne 1 -or $stats.RepeatedPerspectiveCandidates -ne 1 -or $stats.PreviousState -ne 'Validated') {
    throw "Surface comparison failed. $($stats | ConvertTo-Json -Compress)"
}
# Recovering the same observations must never count as another drive.
$saved=[Convert]::ToBase64String([IO.File]::ReadAllBytes($store))
& $scriptPath -Output $report -Cache $cache
$recovery=Import-Csv $summary
if ($recovery.Publication -ne 'Recovered without cross-drive comparison' -or !(Test-Path $detail) -or
    $recovery.NewRecords -ne 16 -or $recovery.RepeatedShape -ne 0 -or $recovery.VerifiedFreshAnchors -ne 0 -or
    [Convert]::ToBase64String([IO.File]::ReadAllBytes($store)) -cne $saved) {
    throw 'Repeated recovery created false independent evidence.'
}
New-SurfaceObservation ([IO.FileInfo]::new($archive).Length)
Add-SurfaceObservation 2 9
Add-SurfaceObservation 3 9
$valid=[IO.File]::ReadAllText($tags)
[IO.File]::WriteAllText($tags,$valid.Replace('0000000000000005','0000000000000007'))
Test-SurfaceRejection
[IO.File]::WriteAllText($tags,$valid)
$bad=[IO.File]::ReadAllBytes($archive)
$bad[-1]=17
[IO.File]::WriteAllBytes($archive,$bad)
Test-SurfaceRejection
'Generation=61','CaptureMode=Clean','ProfileGpu=False' | Set-Content "$report\active-profile.txt"
& $scriptPath -Output $report -Cache $cache
if ($saved -cne [Convert]::ToBase64String([IO.File]::ReadAllBytes($store)) -or
    (Get-ChildItem -LiteralPath $report -Recurse -Filter '*.local')) { throw 'Unsafe private chart publication.' }
# Repair a broken derived store only after the source and tags agree. Past
# untagged single triangles cannot be welded during the archive bootstrap.
$bad[-1]=0
[IO.File]::WriteAllBytes($archive,$bad)
$stale=[IO.File]::ReadAllBytes($store)
$stale[12]=$stale[12] -bxor 1
[IO.File]::WriteAllBytes($store,$stale)
New-SurfaceObservation 2376
[IO.File]::WriteAllText($tags,$valid)
& $scriptPath -Output $report -Cache $cache
$stats=Import-Csv $summary
if ($stats.PreviousState -ne 'Damaged or stale' -or $stats.BootstrapRecords -ne 18 -or
    $stats.StoredCharts -ne 1 -or $stats.RepeatedShape -ne 0 -or $stats.Publication -ne 'Verified local charts') {
    throw 'Damaged chart cache was used as a reference or could not be rebuilt.'
}
Write-Host 'Verified indexed surface generation, projection, evidence boundaries, fresh anchors and private storage.'

# Fourteen 156-byte P35G quads. The clipped left band is planar.
# The right band has a bent fourth corner and cannot yield a planar chart.
# Reject constant W, road-like depth, broad walls, slivers, overhead bands,
# inverted depth, zero area, centre crossing, short and offscreen quads.
# The last two would pass visually but lack a pass ID or any metadata.
$stream=[IO.MemoryStream]::new([Convert]::FromBase64String('CzA2dZ/DwMBgzAABLlCaBYhFQAwmBgY2IMXMgArum6/vZr+bDNTGCFTCCJQHKmSYsL/1m9B+IMOegaHBXhSssmH/wr0sIDEHINtBDCw2Yf/xQhm4OnGoutWrtODqJICMADLdZs64dt7zsLCXqG4LANrFALeTEcgIDTW1R3YbE1h3gL1TNSdcHTNUHchtaWnPQGIOLBS4bcn8aO1njZ0L0dy2H4vb9gHdtg8mBnXbfixu2wd0G1wdJW77OW1NzoN+3lRkt30Xktqvv3DvPiC2019oC3abRBsjWCzv9jb7vNtm4HA7VMQPFrPr3WBn12sAdptT9UmQvn1PLPrsn1jwURRuZ03WLlv55vdkIsJtP5Y43X/LOwM93EBheQCmjhK3id6UONs7PfwluW5bZ8OA4bboDaz7qeG2RImZM7qWffyG7ja1LeK26G4DxS+626DGoLgNqNeeGm6LUPSICRP+xYLmNlCcwOMFT144gBx/1M4L66P/8EtvXpxKbpwiq2PGoo4St5n81PYpmXmpgAi3YSvf9uMq36jhtgtxC/R31zvNI+Q2oFUHiHEbSB213MbBUuhRdv+lFKrbXmBx2x4sbnuBxW17qOY2k2bDT3ubZSaRm96wxOn+oeQ2AA=='))
$inflate=[IO.Compression.DeflateStream]::new($stream,[IO.Compression.CompressionMode]::Decompress)
$pages=[IO.MemoryStream]::new()
try { $inflate.CopyTo($pages); $bands=$pages.ToArray() }
finally { $inflate.Dispose(); $stream.Dispose(); $pages.Dispose() }
if ($bands.Length -ne 2184) { throw 'Incorrect guardrail fixture.' }
function Add-GuardrailFixture61([int]$Count) {
    $start=[IO.FileInfo]::new($archive).Length
    New-SurfaceObservation $start
    $file=[IO.File]::Open($archive,[IO.FileMode]::Append,[IO.FileAccess]::Write)
    try {
        $lines=foreach ($i in 0..($Count-1)) {
            $base=if ($Count -eq 14) { 156*$i } else { 0 }
            $offset=$file.Length
            $file.Write($bands,$base,156)
            if ($base -eq 13*156) { continue }
            $pass=if ($base -eq 12*156) { 0 } else { 1 }
            $stamp=[BitConverter]::ToUInt64($bands,$base+56)
            '{0},{1},{2:x16},{3:x16},{4:x16},{5:x16}' -f $offset,($i+1),$pass,0x33,0x44,$stamp
        }
        $lines | Add-Content -LiteralPath $tags -Encoding ASCII
    } finally { $file.Dispose() }
    & $scriptPath -Output $report -Cache $cache
}
Add-GuardrailFixture61 14
$leads=@(Import-Csv -LiteralPath $rails | Sort-Object Epoch)
$stats=Import-Csv -LiteralPath $railSummary
$probe=@(Import-Csv -LiteralPath "$report\test61-surface-probes.csv" | Where-Object Mesh -eq '0000000000000033')
if ($stats.SearchEligible -ne 'True' -or $stats.TaggedRecords -ne 12 -or $stats.GuardrailExamined -ne 10 -or
    $stats.GuardrailSpans -ne 5 -or $stats.GuardrailBands -ne 5 -or $stats.GuardrailCandidates -ne 2 -or
    $stats.Reported -ne 2 -or $stats.LimitDrops -ne 0 -or $stats.SkippedDraws -ne 0 -or
    $leads.Count -ne 2 -or $leads[0].Epoch -ne 1 -or $leads[0].Side -ne 'Left' -or
    $leads[0].MinX1080p -ne 0 -or $leads[0].MaxX1080p -ne 720 -or $leads[0].MaxY1080p -ne 836 -or
    $leads[0].ProjectedPixels1080p -ne 14400 -or $leads[0].Span1080p -ne 720 -or $leads[0].BandWidth1080p -ne 20 -or
    [int]$leads[0].PublishedRow -lt 1 -or $leads[0].PublishedStoreId -cnotmatch '^[0-9a-f]{16}$' -or
    $leads[1].Epoch -ne 2 -or $leads[1].Side -ne 'Right' -or $leads[1].Span1080p -ne 610 -or
    $leads[1].Chart -ne 0 -or $leads[1].PublishedRow -ne 0 -or $leads[1].OutwardInvWGainPct -ne 120 -or
    $probe.Count -ne 1 -or $probe[0].GuardrailProbe -ne 'True' -or $probe[0].SelectedNextLaunch -ne 'True') {
    throw "Incorrect guardrail search. $($stats | ConvertTo-Json -Compress)"
}
foreach ($row in $leads) {
    if ($row.Mesh -cne '0000000000000033' -or $row.Pixel -cne '0000000000000044' -or
        $row.FirstStamp -cnotmatch '^[0-9a-f]{16}$' -or $row.Pass -cne '0000000000000001' -or
        $row.SupportedTriangles -ne 2 -or $row.OcclusionTested -ne 'False' -or $row.ConfirmedGuardrail -ne 'False' -or
        $row.AuthorizesReplay -ne 'False' -or $row.SkippedDraws -ne 0) { throw 'Unsafe guardrail evidence.' }
}
& $scriptPath -Output $report -Cache $cache
$stats=Import-Csv -LiteralPath $railSummary
if ((Test-Path $rails) -or $stats.SearchEligible -ne 'False' -or $stats.GuardrailExamined -ne 0) {
    throw 'Recovery reported stale guardrail data as fresh.'
}
Add-GuardrailFixture61 513
$stats=Import-Csv -LiteralPath $railSummary
if ($stats.GuardrailCandidates -ne 513 -or $stats.Reported -ne 512 -or $stats.LimitDrops -ne 1 -or
    @(Import-Csv -LiteralPath $rails).Count -ne 512) { throw 'Incorrect guardrail report limit.' }
'Generation=61','CaptureMode=Clean','ProfileGpu=False' | Set-Content "$report\active-profile.txt"
& $scriptPath -Output $report -Cache $cache
if ((Test-Path $rails) -or (Test-Path $railSummary)) { throw 'Clean profile retained guardrail evidence.' }
Write-Host 'Verified independent guardrail search, projection clipping, negative cases, report limits and recovery.'
