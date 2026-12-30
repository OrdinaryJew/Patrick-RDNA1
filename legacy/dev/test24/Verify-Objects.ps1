param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$folder=Join-Path $Root 'objects24'
[void][IO.Directory]::CreateDirectory($folder)
$path="$folder\patrick-objects23.txt"
$out="$folder\test24-objects.csv"
$script="$PSScriptRoot\Objects.ps1"
$prefix='45f081396c2c59ba,59b1ba494f18c894'
@('Generation=24','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$folder\active-profile.txt"
@('Mesh,Pixel,TimingSegment,ManualPairComputeMs',"$prefix,Manual01-100,0.40247") | Set-Content "$folder\test24-static.csv"
@('Mesh,Pixel,Variants,Ready,Compact,Indexed,OriginalBytes,PackedBytes,Status,VariantMask',"$prefix,2,2,2,2,4096,3584,Ready,3") |
    Set-Content "$folder\patrick-catalog24.csv"
@('Mesh,Pixel,Slot,Indirect,First,Last,Seen,Sized,Full,Sampled,Blocked,Piece,Arguments,ZeroGroups,Descriptors,Compared,SameFull,SameSample,Changed,ChangedArguments,ChangedDescriptors,ChangedConstants,ObservedTogether,Token,Bytes,Dropped',
    "$prefix,1,1,1,120,5,5,4,0,1,3,5,0,5,2,2,0,0,1,0,0,1,0123456789abcdef,512,0",
    "$prefix,1,1,121,240,2,2,2,0,0,2,2,0,2,1,0,0,1,0,0,0,0,0000000000000000,0,2",
    "$prefix,2,0,121,240,6,0,0,6,0,1,6,0,5,4,0,4,0,0,0,0,0,0123456789abcded,0,2",
    "$prefix,3,1,121,240,1,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,0,0000000000000000,0,2",
    "$prefix,3,1,121,240,1,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,1,0000000000000000,0,2",
    'torn') | Set-Content $path -Encoding Ascii
& $script -Output $folder
$rows=@(Import-Csv $out | Sort-Object Slot)
if ($rows.Count -ne 3 -or $rows[0].Status -ne 'Observed content changes' -or $rows[0].Seen -ne '7' -or
    $rows[0].Changed -ne '1' -or $rows[0].ObservedTogether -ne '1' -or $rows[0].RejectedRows -ne '2' -or
    $rows[0].DroppedSamples -ne '2' -or $rows[0].Layout -ne 'Ready' -or [double]$rows[0].ManualPairComputeMs -ne 0.40247 -or
    $rows[0].RepresentativeToken -ne '0123456789abcdef' -or $rows[1].DeclaredBytes -or
    $rows[1].Status -ne 'Partial match only' -or $rows[2].Status -ne 'CPU content unavailable' -or
    @($rows | Where-Object AuthorizesReplay -ne 'False').Count) { throw 'Mesh input sampling or coverage accounting failed' }
$source="$folder\patrick-sources24.txt"
$joined="$folder\test24-sources.csv"
@('Event,QPC,UTC','Road,1,1970-01-01T00:00:10.200Z','Guardrail,2,1970-01-01T00:00:14.200Z',
    'Reference,3,1970-01-01T00:00:14.900Z','Reference,4,1970-01-01T00:00:18.000Z',
    'Road,6,invalidZ') | Set-Content "$folder\events.csv" -Encoding Ascii
@('Mesh,Pixel,Source,Slot,TableDword,Indirect,Second,Segment,Seen,Full,Partial,Unavailable,Compared,SameFull,SamePartial,Changed,RelocatedFull,StableWithBindingChange,SameArguments,ChangedArguments,UnknownArguments,DynamicOrWindowed,Version,BestOwner,BestBytes,Dropped,Resets',
    "$prefix,Table,2,8,1,10,1,4,3,0,1,2,2,0,0,1,1,2,0,1,4,2,0123456789abcdef,4096,0,0",
    "$prefix,Table,2,8,1,14,1,3,3,0,0,2,2,0,0,0,0,0,1,1,0,1,0123456789abcde1,4096,1,0",
    "$prefix,Table,2,8,1,17,1,2,2,0,0,1,1,0,0,0,0,0,0,1,1,1,0123456789abcde1,4096,1,1",
    "$prefix,Dispatch,0,0,1,10,1,4,3,0,1,2,2,0,0,0,0,2,0,1,0,1,0123456789abcde2,4,2,1",
    "$prefix,Root,1,0,0,10,1,2,0,2,0,1,0,1,0,0,0,1,0,0,2,1,0123456789abcde3,0,2,1",
    "$prefix,Table,2,8,1,10,1,4,3,0,1,2,2,0,0,1,9,2,0,1,0,1,0123456789abcde4,4096,2,1",
    "$prefix,Root,1,0,0,10,1,2,0,2,0,1,0,1,0,0,0,1,0,0,2,1,0123456789abcde3,99999999999999999999,2,1",
    'torn') | Set-Content $source -Encoding Ascii
# 10.2s cuts the first bucket. A different segment and an expired
# marker must not supply manual evidence even when they share the pair.
[void][IO.Directory]::CreateDirectory("$folder\Manual01-1")
@('Segment,ManualComplete,BenchmarkEligible,Status','Manual01-1,True,True,Complete') | Set-Content "$folder\test24-capture.csv"
@('Scene=Manual01','Marked=True','RequestedSeconds=180','CaptureStartUTC=1970-01-01T00:00:10.200Z',
    'CaptureEndUTC=1970-01-01T00:03:10.200Z') | Set-Content "$folder\Manual01-1\capture-clock.txt"
Remove-Item -LiteralPath $path
& $script -Output $folder
$rows=@(Import-Csv -LiteralPath $joined)
$top=$rows[0]
if ((Test-Path $out) -or $rows.Count -ne 3 -or $top.DriveSeen -ne '5' -or $top.DriveBuckets -ne '2' -or
    $top.DriveSameFull -ne '3' -or $top.DriveSegment -ne 'Manual01-1' -or $rows[2].DriveSeen -ne '0' -or
    $top.Source -ne 'Table' -or $top.Layout -ne 'Ready' -or
    [double]$top.ManualPairComputeMs -ne 0.40247 -or $top.SameFull -ne '5' -or $top.StableWithBindingChange -ne '1' -or
    $top.RoadSeen -ne '4' -or $top.RoadSameFull -ne '2' -or $top.GuardrailSeen -ne '0' -or $top.ConflictingViews -ne '3' -or
    $top.ReferenceSameFull -ne '1' -or $top.DeclaredBytes -ne '4096' -or $top.RepresentativeToken -ne '0123456789abcdef' -or
    $top.ObservedVersion -ne '2' -or $top.HistoryResets -ne '1' -or $top.RejectedRows -ne '3' -or $top.DroppedSamples -ne '2' -or
    $rows[1].Status -ne 'Partial match only' -or $rows[2].Status -ne 'Dispatch X only' -or
    @($rows | Where-Object AuthorizesReplay -ne 'False').Count) { throw 'Invalid source version, control, marker window or timing join' }
@("$prefix,Root,1,0,0,12,2,2,0,2,0,1,0,1,0,0,0,1,0,0,2,1,0123456789abcde3,0,2,1",
  "$prefix,Root,1,0,0,190,1,2,0,2,0,1,0,1,0,0,0,1,0,0,2,1,0123456789abcde3,0,2,1") |
    Set-Content $source -Encoding Ascii
# Restore native header for this independent test.
$h='Mesh,Pixel,Source,Slot,TableDword,Indirect,Second,Segment,Seen,Full,Partial,Unavailable,Compared,SameFull,SamePartial,Changed,RelocatedFull,StableWithBindingChange,SameArguments,ChangedArguments,UnknownArguments,DynamicOrWindowed,Version,BestOwner,BestBytes,Dropped,Resets'
$lines=@($h)+@(Get-Content $source)
$lines | Set-Content $source -Encoding Ascii
& $script -Output $folder
$expired=Import-Csv -LiteralPath $joined
if ($expired.Seen -ne '4' -or $expired.DriveSeen -ne '0') { throw 'Expired marker was treated as live.' }
@('Generation=24','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$folder\active-profile.txt"
& $script -Output $folder
if ((Test-Path $out) -or (Test-Path $joined)) { throw 'Clean drive retained previous object evidence' }
Write-Host 'Test 24 mesh source versions, indirect dispatch, marker windows, malformed data and timing joins verified.'
