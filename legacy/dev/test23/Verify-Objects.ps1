param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$folder=Join-Path $Root 'objects23'
[void][IO.Directory]::CreateDirectory($folder)
$path="$folder\patrick-objects23.txt"
$out="$folder\test23-objects.csv"
$script="$PSScriptRoot\Objects.ps1"
$prefix='45f081396c2c59ba,59b1ba494f18c894'
@('Generation=23','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$folder\active-profile.txt"
@('Mesh,Pixel,TimingSegment,ManualPairComputeMs',"$prefix,Manual01-100,0.40247") | Set-Content "$folder\test23-static.csv"
@('Mesh,Pixel,Variants,Ready,Compact,Indexed,OriginalBytes,PackedBytes,Status,VariantMask',"$prefix,2,2,2,2,4096,3584,Ready,3") |
    Set-Content "$folder\patrick-catalog23.csv"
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
@('Generation=23','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$folder\active-profile.txt"
& $script -Output $folder
if (Test-Path $out) { throw 'Clean drive retained previous object evidence' }
Write-Host 'Test 23 mesh content, changed and partial observations, invalid records and timing joins verified.'
