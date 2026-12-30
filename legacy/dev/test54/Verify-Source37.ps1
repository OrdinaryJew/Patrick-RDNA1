param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test54 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'source evidence'
$id='Manual01-112233'
[void][IO.Directory]::CreateDirectory("$out\$id")
$run="$PSScriptRoot\Source37.ps1"
$summary="$out\test54-source-context.csv"
$sets="$out\test54-source-sets.csv"
$lanes="$out\test54-source-blocks.csv"
@('Generation=54','CaptureMode=Diagnostic','ProfileGpu=True','LocalReuseRequested=True') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Diagnostic,True,True,Complete") | Set-Content "$out\test54-capture.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$zero='0000000000000000'
$pair='45f081396c2c59ba,59b1ba494f18c894'
$prefix="1767225600000,1,$pair,0"
$orders=@('UtcMs,Epoch,Mesh,Pixel,Direct,Groups,Cap,RawX,Check,Path,Row,Writer,Shape,LiveBody,InputId')
$cpu=@('InputId,Kind,Slot,Dword,Bytes,Status,RecordId,Piece,Dropped')
$gpu=@('InputId,Slot,Dword,Bytes,ContentId,Status,RecordId,Repeat')
$raw=@('InputId,Slot,Dword,Bytes,ContentId,Repeat')
$src=@('InputId,Kind,Bytes,Identity,Details')
$proof=@('UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes',
    "$prefix,0000000000000001,0,152,32,64,8704,PositionChanged,8704")
foreach ($n in 1..6) {
    $key=('{0:x16}' -f $n)
    $body=if ($n -eq 1) { '1122334455667788' } else { '1122334455667799' }
    $offset=if ($n -eq 6) { 180000 } else { $n-1 }
    $time=1767225600000L+$offset
    $orders+="$time,$n,$pair,0,1,420,1,Exact,Local,1,$zero,123456789abcdef0,$body,$key"
    $cpu+=@("$key,Table,1,8,68,Repeat,8888888888888888,0,0","$key,Table,1,16,128,Repeat,9999999999999999,0,0",
        "$key,Table,1,24,288,Repeat,aaaaaaaaaaaaaaaa,0,0","$key,Table,1,32,288,Guarded,$zero,0,0",
        "$key,Table,1,40,32760,Guarded,$zero,0,0")
    $version=if ($n -eq 1) { 1 } else { 2 }
    $repeat=[int]($n -gt 2)
    $state=if ($repeat) { 'Repeat' } else { 'Stored' }
    $gpu+="$key,1,32,288,$version,$state,bbbbbbbbbbbbbbb$version,$repeat"
    $raw+="$key,1,32,288,$version,$repeat"
    $src+="$key,Context,0,1,5:1:0:0:0:1:0"
    $parts=(('1:'*17)+$version)
    $src+="$key,Blocks,288,0,$parts"
    if ($n -ne 4) { $src+="$key,Wide,32760,1,0" }
}
# A reused submission ID is ambiguous even if the other row is outside
# the manual range. The upper bound is exclusive.
$orders+="1767225780001,7,$pair,0,1,420,1,Exact,Local,1,$zero,123456789abcdef0,1122334455667799,0000000000000005"
$cpu | Set-Content "$out\patrick-input27.txt" -Encoding ASCII
$gpu | Set-Content "$out\patrick-gpu32.txt" -Encoding ASCII
$raw | Set-Content "$out\patrick-gpu31.txt" -Encoding ASCII
$orders | Set-Content "$out\patrick-indirect27.txt" -Encoding ASCII
$proof | Set-Content "$out\patrick-proof36.txt" -Encoding ASCII
$src | Set-Content "$out\patrick-source37.txt" -Encoding ASCII
& $run -Output $out
$s=Import-Csv $summary
$r=@(Import-Csv $sets)
$t=@(Import-Csv $lanes)
if ($s.ExactSingleVisible -ne '5' -or $s.AmbiguousId -ne '1' -or $s.WithContext -ne '4' -or
    $s.FiveViews -ne '3' -or $s.FiveWithWide40 -ne '3' -or $s.PriorPositionOnly -ne '1' -or
    $s.Changed32StableShapeChangedBody -ne '2' -or $s.ChangedRootConstants -ne '0' -or
    $s.AuthorizesReplay -ne 'False' -or $r.Count -ne 4 -or $r[1].CrossEpochSamples -ne '3' -or
    $r[1].StableShapeSets -ne '1' -or $r[1].StableShapeAndBodySets -ne '0' -or
    $r[2].DistinctSets -ne '2' -or $r[3].StableShapeAndBodySets -ne '1' -or
    $t.Count -ne 18 -or $t[0].SameBlockChangedBody -ne '2' -or $t[17].ChangedBlock -ne '2' -or
    (Select-String -LiteralPath $summary,$sets,$lanes -Pattern '1122334455667788|8888888888888888|0000000000000001')) {
    throw 'Incorrect source evidence, comparison or privacy boundary.'
}
@($src + '0000000000000001,Wide,32760,1,0') | Set-Content "$out\patrick-source37.txt" -Encoding ASCII
& $run -Output $out
if ((Import-Csv $summary).FiveViews -ne '2') { throw 'Duplicate source accepted.' }
$src | Set-Content "$out\patrick-source37.txt" -Encoding ASCII
[IO.File]::AppendAllText("$out\patrick-source37.txt",'0000000000000001,Wide,32760,1,0')
& $run -Output $out
if ((Test-Path $summary) -or (Test-Path $sets) -or (Test-Path $lanes)) { throw 'Incomplete source evidence accepted.' }
$src | Set-Content "$out\patrick-source37.txt" -Encoding ASCII
@('Generation=54','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& $run -Output $out
if (Test-Path $summary) { throw 'Clean run recorded as a diagnostic.' }
