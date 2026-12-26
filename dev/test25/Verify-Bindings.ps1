param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$out=Join-Path $Root 'bindings25'
$segment='Manual01-111'
[void][IO.Directory]::CreateDirectory("$out\$segment")
$run="$PSScriptRoot\Bindings.ps1"
$dest="$out\test25-bindings.csv"
$mesh='123456789abcdef0'; $pixel='23456789abcdef01'; $other='9876543210abcdef'
@('Generation=25','ProfileGpu=True','CoarseGpu=False','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,Status,BenchmarkEligible,ManualComplete',"$segment,Diagnostic,Complete,True,True") | Set-Content "$out\test25-capture.csv"
@('TimingStatus,LostMarks,Frames,Windows,CoveragePct','OK,0,1000,18,98') | Set-Content "$out\$segment\gpu-summary.csv"
@('Program,TimingStatus,Frames,Windows,MeanMs',
    """mesh compute: [mesh $mesh, pixel $pixel]"",OK,1000,18,0.25",
    """mesh compute: [mesh $mesh, pixel $other]"",OK,1000,18,0.1",
    """mesh raster: [mesh $mesh, pixel $pixel]"",OK,1000,17,1.8") | Set-Content "$out\$segment\mesh-sensitivity.csv"
@('Segment,Mesh,Pixel,VerifiedLiveFirstGroups,Indirect,IndexMismatches',
    "Session,$mesh,$pixel,400,400,0","$segment,$mesh,$pixel,28,26,0") | Set-Content "$out\test25-pages.csv"
@('Segment,Mesh,Program,Reader',"$segment,$mesh,$other,DispatchX","Manual02-222,$mesh,$pixel,DispatchX") |
    Set-Content "$out\test25-writers.csv"
@('DriveSegment,Mesh,Pixel,Source,Slot,TableDword,Indirect,DriveSeen,DriveFull,DrivePartial,DriveUnavailable,DriveSameFull,DriveChanged,DriveStableWithBindingChange,DriveUnknownArguments,DriveChangedArguments,RejectedRows,DroppedSamples,HistoryResets,AtRowLimit',
    "$segment,$mesh,$pixel,Root,3,0,True,5,3,2,0,2,1,1,5,0,0,0,0,False",
    "$segment,$mesh,$pixel,Root,3,0,False,1,1,0,0,0,0,0,0,0,0,0,0,False",
    "$segment,$mesh,$pixel,Table,1,24,True,4,1,0,3,0,1,0,4,0,0,0,0,False",
    "$segment,$mesh,$pixel,Dispatch,0,0,True,5,0,0,5,0,0,0,5,0,0,0,0,False",
    "Manual02-222,$mesh,$pixel,Root,3,0,True,99,0,0,99,0,0,0,99,0,0,0,0,False") | Set-Content "$out\test25-sources.csv"
& $run -Output $out
$results=@(Import-Csv -LiteralPath $dest)
$r=$results[0]
if ($results.Count -ne 2 -or $r.Pixel -ne $pixel -or $r.LiveFirstGroups -ne '28' -or $r.AuthorizesReplay -ne 'False' -or
    $r.InputWarning -ne 'False' -or $r.InputSamples -ne '10' -or $r.UnknownArgumentInputs -ne '9' -or $r.DispatchXUnknown -ne '5' -or
    $r.RepeatedSites -ne 'I/Root/3/0' -or $r.UnavailableSites -ne 'I/Table/1/24' -or $r.WholePairRasterMs -or
    [double]$r.WholePairComputeMs -ne 0.25 -or $r.MeshShaderDispatchXWriters -ne $other -or $r.FollowUp -notlike 'Trace candidate*' -or
    $results[1].InputSamples -ne '0' -or $results[1].LiveFirstGroups) { throw "Invalid Test 25 binding report $r" }
(Get-Content "$out\test25-sources.csv")[1] | Add-Content "$out\test25-sources.csv"
& $run -Output $out
if (@(Import-Csv $dest)[0].InputWarning -ne 'True') { throw 'Duplicate input site passed without warning.' }
'Manual02-222,Diagnostic,Complete,True,True' | Add-Content "$out\test25-capture.csv"
& $run -Output $out
if (Test-Path $dest) { throw 'Ambiguous drive retained stale bindings.' }
Write-Host 'Test 25 verified mesh input coverage, shader-only writer hints, missing samples, timing validation and segment boundaries.'
