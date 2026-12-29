param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test42 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'prior stream comparisons'
[void][IO.Directory]::CreateDirectory("$out\Manual01-100")
$summary=Join-Path $out 'test42-proof-details.csv'
$pairs=Join-Path $out 'test42-proof-pairs.csv'
$log=Join-Path $out 'patrick-proof36.txt'
$segment=Join-Path $out 'test42-capture.csv'
$clock=@('Segment,Mode,ManualComplete,BenchmarkEligible,Status','Manual01-100,Diagnostic,True,True,Complete')
$clock | Set-Content $segment
@('Generation=42','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
@('Mesh,Pixel,Stage,TimingStatus,MeanMs','1111111111111111,2222222222222222,raster,OK,1.72',
    '3333333333333333,4444444444444444,raster,Review,2.91') | Set-Content "$out\Manual01-100\asset-pair-costs.csv"
$counters=[ordered]@{
    proof35_captured_total=6;proof35_bytes_total=10000;proof35_loaded_total=10;proof35_match_total=1
    proof35_submitted_total=2;proof35_confirmed_total=2;proof35_ia_vertices_total=18;proof35_ia_triangles_total=6
    proof35_vs_calls_total=10;proof35_invalid_total=0;proof35_limited_total=0;proof35_io_fail_total=0
    proof35_gpu_fail_total=0;proof35_exact_confirmed_total=1;proof35_repeated_total=0;proof35_clip_output_total=4
    proof36_single_total=9;proof36_wide_total=1;proof36_payload_total=1;proof36_unkeyed_total=8;proof36_accepted_total=7
    proof36_topology_total=6;proof36_position_only_total=1;proof36_attributes_only_total=1;proof36_both_changed_total=1
    proof36_static_attribute_bytes_total=48;proof36_empty_attributes_total=1;proof36_compare_limited_total=1
    bank36_device_bytes_total=27262976;bank36_upload_bytes_total=0
}
function Invoke-PatrickProofFixture36 {
    [pscustomobject]$counters | Export-Csv -LiteralPath "$out\probe-totals.csv" -NoTypeInformation
    & "$PSScriptRoot\AssetProof.ps1" -Output $out
    & "$PSScriptRoot\ProofDetails.ps1" -Output $out
}
$prefix='3333333333333333,4444444444444444,0,0000000000000000,0'
$lines=@('UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes',
    '110,1,1111111111111111,2222222222222222,1,0000000000000001,0,32,1,3,48,PositionChanged,48',
    '220,2,1111111111111111,2222222222222222,1,0000000000000002,1,32,1,3,48,Exact,0',
    "330,3,$prefix,32,1,3,48,BothChanged,0","440,4,$prefix,32,1,3,48,AttributesChanged,0",
    "550,5,$prefix,32,1,3,48,MixedPrior,0","660,6,$prefix,32,1,3,48,NewShape,0",
    "770,7,$prefix,260,1,3,732,Wide,0","880,8,$prefix,32,1,3,48,Payload,0",
    "990,9,$prefix,16,1,3,0,EmptyAttributes,0")
$lines | Set-Content $log
Invoke-PatrickProofFixture36
$groups=@(Import-Csv $pairs)
$s=Import-Csv $summary
if ($s.BankPlacement -ne 'Device local' -or $s.DeviceBankBytes -ne '27262976' -or
    $s.PriorByteMatches -ne '1' -or $s.MatchedDepthDraws -ne '1' -or $s.TopologyMatches -ne '6' -or
    $s.PairEvidence -ne 'Complete session' -or $groups.Count -ne 2 -or $groups[0].PositionChanged -ne '1' -or
    $groups[0].Exact -ne '1' -or $groups[0].MatchedAttributeBytes -ne '48' -or $groups[0].ManualPairRasterMs -ne '1.72' -or
    $groups[1].ManualPairRasterMs -or $groups[1].MixedPrior -ne '1' -or $groups[0].AuthorizesBypass -ne 'False') {
    throw 'Geometry comparisons, archive proof or GPU bank evidence lost.'
}
@($lines + $lines[1]) | Set-Content $log
Invoke-PatrickProofFixture36
if ((Import-Csv $summary).PairEvidence -ne 'Matched snapshot prefix' -or
    @(Import-Csv $pairs)[0].MatchedAttributeBytes -ne '48') { throw 'Post-snapshot tail changed reported counts.' }
$lines | Set-Content $log
$counters.bank36_device_bytes_total=0
$counters.bank36_upload_bytes_total=27262976
@($clock[0],'Manual01-100,Diagnostic,False,False,Partial manual') | Set-Content $segment
Invoke-PatrickProofFixture36
$s=Import-Csv $summary
if ((Test-Path $pairs) -or $s.BankPlacement -ne 'Upload' -or $s.PairEvidence -ne 'Incomplete capture') {
    throw 'An interrupted capture produced a pair report or lost its upload evidence.'
}
$clock | Set-Content $segment
$lines[0..8] | Set-Content $log
Invoke-PatrickProofFixture36
if ((Test-Path $pairs) -or (Import-Csv $summary).PairEvidence -ne 'Incomplete log') { throw 'A partial log was scored.' }
($lines -replace 'PositionChanged,48','PositionChanged,4') | Set-Content $log
Invoke-PatrickProofFixture36
if ((Test-Path $pairs) -or (Import-Csv $summary).PairEvidence -ne 'Invalid attribute accounting') { throw 'Invalid matched bytes were credited.' }
($lines -replace 'BothChanged','NewShape') | Set-Content $log
Invoke-PatrickProofFixture36
if ((Test-Path $pairs) -or (Import-Csv $summary).PairEvidence -ne 'Log disagrees with counters') { throw 'Counter disagreement was ignored.' }
[IO.File]::Delete($log)
Invoke-PatrickProofFixture36
if ((Test-Path $pairs) -or (Import-Csv $summary).PairEvidence -ne 'Log unavailable') { throw 'Missing evidence was treated as complete.' }
$counters.proof36_topology_total=5
Invoke-PatrickProofFixture36
if ((Test-Path $pairs) -or (Test-Path $summary)) { throw 'Corrupted scope totals were retained.' }
$counters.proof36_topology_total=6
@('Generation=42','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$out\active-profile.txt"
Invoke-PatrickProofFixture36
if ((Test-Path $pairs) -or (Test-Path $summary)) { throw 'Clean drive presented diagnostic archive evidence.' }
Write-Host 'Test 42 verified prior stream splits, placement, corrupt, incomplete and missing evidence.'
