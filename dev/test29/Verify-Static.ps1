param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$folder=Join-Path $Root 'static24'
$segment='Manual01-912'
$manual=Join-Path $folder $segment
[void][IO.Directory]::CreateDirectory($manual)
$run=Join-Path $PSScriptRoot 'Static.ps1'
$result=Join-Path $folder 'test29-replay.csv'
$details=Join-Path $folder 'test29-pages.csv'
$profile=@('Generation=29','CaptureMode=Diagnostic','ProfileGpu=True','StaticGeometryRequested=True','LocalReuseRequested=True')
$bank=@('Requested=true','Invalid=false','Records=32768','Pages=32768','ResidentKeys=1','UploadBytes=1792')
$profile | Set-Content "$folder\active-profile.txt"
$bank | Set-Content "$folder\patrick-static24.txt"
@('hybrid23_compiled_total,hybrid23_fallback_total','3,0') | Set-Content "$folder\probe-totals.csv"
@('Segment,Mode,Status,BenchmarkEligible,ManualComplete',"$segment,Diagnostic,Complete,True,True") |
    Set-Content "$folder\test29-capture.csv"
$clock=@('Scene=Manual01','Marked=True','RequestedSeconds=180',
    'CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:03:00Z')
$clock | Set-Content "$manual\capture-clock.txt"
$fields='draws','indirect','direct_multi','external','eligible','misses','replay','avoided_bytes',
    'captured','single','keyed','limited','capture_errors','page_matches','page_faces','verified'
$head='StartSecond,Complete,native_present_ok_delta,'+(($fields | ForEach-Object { 'static24_'+$_+'_delta' }) -join ',')
$values='100,50,20,15,15,12,3,5376,10,4,2,1,0,2,8,4'
$windows=@($head)+@(0..17 | ForEach-Object { "$($_*10),True,30,$values" })
$windows | Set-Content "$manual\bottleneck-windows.csv"
@($head,"0,True,30,$values","10,False,30,$values") | Set-Content "$folder\bottleneck-windows.csv"
$mesh='0123456789abcdef'; $pixel='2222222222222222'
@('TimingStatus,Frames,Windows,LostMarks','OK,540,34,0') | Set-Content "$manual\gpu-summary.csv"
@('Program,TimingStatus,Frames,Windows,MeanMs',
    ('"mesh compute: [mesh '+$mesh+', pixel '+$pixel+']",OK,540,34,0.24')) | Set-Content "$manual\mesh-sensitivity.csv"
$tileHead='UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local,FullPage,Source'
$single="$mesh,$pixel,1,1,1024,16,1,4,$mesh,$pixel,1,0,1,1,1"
$multi="$mesh,$pixel,1,14,1024,16,1,8,$mesh,$pixel,1,0,1,0,0"
$indirect="$mesh,$pixel,0,1,1024,16,1,4,$mesh,$pixel,1,0,1,1,0"
$tiles=@($tileHead,"1767225600000,10,$single","1767225610000,11,$multi","1767225780000,12,$indirect")
$tiles | Set-Content "$folder\patrick-tiles23.txt"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
$p=@(Import-Csv -LiteralPath $details)
$m=@($p | Where-Object { $_.Segment -eq $segment })
if ($r.Count -ne 2 -or $r[0].CompleteWindows -ne '1' -or $r[0].ReplayedDispatches -ne '3' -or
    $r[1].Segment -ne $segment -or $r[1].ReplayedDispatches -ne '54' -or $r[1].AvoidedOutputBytes -ne '96768' -or
    [double]$r[1].ReplayPctOfEligible -ne 20 -or [double]$r[1].ReplayPctOfOrdered -ne 3 -or
    $r[1].FullPageMatches -ne '36' -or [double]$r[1].FullPagePct -ne 50 -or $r[1].SourceKeyCaptures -ne '36' -or
    $p.Count -ne 2 -or $m.Count -ne 1 -or $m[0].SampleRows -ne '2' -or $m[0].VerifiedFaces -ne '12' -or
    $m[0].FullPageFaces -ne '4' -or $m[0].KeyedPageMatches -ne '1' -or $m[0].DirectMulti -ne '1' -or
    [double]$m[0].WholePairComputeMs -ne 0.24 -or $m[0].WholePairRasterMs) {
    throw 'Static dispatch replay, page, timing context or manual clock filter mismatch.'
}
# Simulate the ordinary run without a dedicated root timeline. The
# cumulative session snapshot must never be counted as a manual drive.
[IO.File]::Delete("$folder\bottleneck-windows.csv")
$sessionHead='native_present_ok_total,hybrid23_compiled_total,hybrid23_fallback_total,'+
    (($fields | ForEach-Object { 'static24_'+$_+'_total' }) -join ',')
@($sessionHead,"1234,3,0,$values") | Set-Content "$folder\probe-totals.csv"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
if ($r[0].CounterSource -ne 'Last native snapshot' -or $r[0].Presents -ne '1234' -or
    $r[0].ReplayedDispatches -ne '3' -or $r[1].ReplayedDispatches -ne '54' -or
    $r[1].CounterSource -ne 'Complete windows') { throw 'Session versus manual counter attribution changed.' }
@($head,"0,True,30,$values") | Set-Content "$folder\bottleneck-windows.csv"
# Index specialization fallback invalidates page hits without erasing
# independent resident replay events.
@('hybrid23_compiled_total,hybrid23_fallback_total','2,1') | Set-Content "$folder\probe-totals.csv"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
if ($r[1].FullPageMatches -or $r[1].ReplayedDispatches -ne '54' -or [IO.File]::Exists($details)) {
    throw 'Unverified topology matches credited after specialization failure.'
}
@('hybrid23_compiled_total,hybrid23_fallback_total','3,0') | Set-Content "$folder\probe-totals.csv"
$tiles+@("1767225610001,11,$($single.Replace(',1,0,1,1,1',',0,0,1,1,1'))") |
    Set-Content "$folder\patrick-tiles23.txt"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
if ([IO.File]::Exists($details) -or $r[1].TileFileRejectedRows -ne '1') { throw 'Full page attributed without a live hit mask.' }
$tiles | Set-Content "$folder\patrick-tiles23.txt"
# A missing delta or duplicated manual window cannot silently lower a denominator.
$windows[6]=$windows[6].Replace(',5376,',',,')
$windows | Set-Content "$manual\bottleneck-windows.csv"
@($head,"0,True,30,$values","0,True,30,$values") | Set-Content "$folder\bottleneck-windows.csv"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
if ($r[0].ReplayedDispatches -or $r[1].ReplayedDispatches -or $r[1].FullPageMatches -or [IO.File]::Exists($details)) {
    throw 'Incomplete or duplicate counters produced replay credit.'
}
$windows[6]="50,True,30,$values"
$windows | Set-Content "$manual\bottleneck-windows.csv"
@($head,"0,True,30,$values") | Set-Content "$folder\bottleneck-windows.csv"
$bank[1]='Invalid=true'
$bank | Set-Content "$folder\patrick-static24.txt"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
if ($r[1].ReplayedDispatches -or $r[1].FullPagePct -or [IO.File]::Exists($details)) {
    throw 'Invalid native bank produced replay credit.'
}
# Clean has no GPU evidence. Local Off must reject stale activity.
$profile[1]='CaptureMode=Clean'; $profile[2]='ProfileGpu=False'
$profile | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,Status,BenchmarkEligible,ManualComplete',"$segment,Clean,Complete,True,True") |
    Set-Content "$folder\test29-capture.csv"
$bank[1]='Invalid=false'; $bank | Set-Content "$folder\patrick-static24.txt"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
if ($r[1].ReplayedDispatches -ne '54' -or $r[1].FullPagePct -or [IO.File]::Exists($details)) {
    throw 'Clean run lost replay counts or claimed GPU topology evidence.'
}
$profile[3]='StaticGeometryRequested=False'; $profile[4]='LocalReuseRequested=False'
$profile | Set-Content "$folder\active-profile.txt"
@('Requested=false','Invalid=false','Records=0','Pages=0','ResidentKeys=0','UploadBytes=0') |
    Set-Content "$folder\patrick-static24.txt"
@($head,'0,True,30,100,50,20,30,0,0,0,0,0,0,0,0,0,0,0,0') |
    Set-Content "$folder\bottleneck-windows.csv"
& $run -Output $folder
$r=@(Import-Csv -LiteralPath $result)
if ($r[0].ReplayStatus -ne 'Control' -or $r[1].ReplayStatus -notlike 'Unexpected*' -or
    $r[1].ReplayedDispatches -or $r[1].FullPageMatches -or [IO.File]::Exists($details)) {
    throw 'Control received stale replay or page attribution.'
}
$clock[2]='RequestedSeconds=120'; $clock | Set-Content "$manual\capture-clock.txt"
& $run -Output $folder
if (@(Import-Csv -LiteralPath $result).Count -ne 1) { throw 'Nonstandard clock accepted as a 180 s manual capture.' }
Write-Host 'Test 29 resident replay, GPU page evidence, control and receipt checks verified.'
