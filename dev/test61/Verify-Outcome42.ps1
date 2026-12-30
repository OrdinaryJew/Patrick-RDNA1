param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'independent render observations'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
@('CaptureStartUTC=2026-01-01T00:00:00Z','CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
@('Segment,StaticArm,Capture','Session,Candidate,Diagnostic',"$id,Candidate,Diagnostic") | Set-Content "$out\test61-gates.csv"
@('Segment,StaticArm,ReceiptsValid,FullStored,Evidence','Session,Candidate,True,0,Indexed only',"$id,Candidate,True,0,Indexed only") |
    Set-Content "$out\test61-static-evidence.csv"
@('Views,AllocatedBytes','2,768') | Set-Content "$out\patrick-pages42.txt" -Encoding ASCII
$vh='UtcMs,Epoch,Pass,Mesh,Pixel,Offer,Result,Stamp,Indices,PassedSamples,DrawTicks,Frequency'
$lh='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Mode,CpuViews,GpuViews,RootViews,OtherTables,MissingViews,OtherRisk,PriorLaunch,EarlierEpoch,SameShape,SameAttributes,SamePositions,Conflicted,Stored'
$pair='ff2afa5e9a460ff0,3084ebdc38f9b9ec'
$stamp='0123456701234567'
$utc=1767225600000L
$at="$utc,22,$stamp,$pair"
$end="$($utc+180000),29,$stamp,$pair"
$draw="$out\patrick-visibility42.txt"
$hist="$out\patrick-lineage42.txt"
@($vh,"$at,1,Stored,$stamp,84,7,1500,1000000","$at,1,Stored,$stamp,84,0,1000,2000000",
    "$at,2,Late,$stamp,72,3,1000,0","$at,3,Empty,0000000000000000,0,0,0,1000000",
    "$end,0,Attributes,$stamp,384,3,1000,1000000") | Set-Content $draw -Encoding ASCII
@($lh,"$at,28,All,1,1,0,0,0,0,1,0,1,1,1,0,1","$at,28,Slot,1,1,0,0,0,0,0,1,1,1,0,0,1",
    "$at,28,Cpu,1,1,0,0,0,1,1,0,1,0,0,1,1","$end,28,Root,1,0,1,0,1,1,0,0,0,0,0,0,0") | Set-Content $hist -Encoding ASCII
$names='page42_attempt','page42_bound','page42_bytes','replay42_promoted','replay42_next_launch','replay42_conflict',
    'replay42_would_offer','replay42_session_offer','replay42_prior_offer','replay42_focus','replay42_page_indexed','replay42_page_indirect'
$windows="$out\$id\bottleneck-windows.csv"
$header='StartSecond,Complete,'+(($names | ForEach-Object { $_+'_delta' }) -join ',')
@($header;foreach ($i in 0..17) { "$($i*10),True,3,1,64,1,2,0,9,4,5,10,1,2" }) | Set-Content $windows -Encoding ASCII
function Get-Outcome42 {
    & "$PSScriptRoot\Outcome42.ps1" -Output $out
    Import-Csv "$out\test61-outcomes.csv" | Where-Object Segment -ceq $id
}
$x=Get-Outcome42
if ($x.SampledFullStoredCommands -cne '0' -or $x.CommandEvidence -cne 'Indexed only' -or
    $x.SessionPageAllocatedBytes -cne '768' -or $x.Queries -cne '4' -or $x.StoredQueries -cne '2' -or
    $x.TimedQueries -cne '2' -or $x.QueriesWithPassedSamples -cne '2' -or $x.StoredTimedWithPassedSamples -cne '1' -or
    $x.page42_bytes -cne '1152' -or $x.replay42_prior_offer -cne '90' -or $x.replay42_session_offer -cne '72') {
    throw 'Visibility, clock window or page counters overrode command evidence'
}
$visible=@(Import-Csv "$out\test61-visibility.csv" | Where-Object Segment -ceq $id)
$stored=$visible | Where-Object Offer -ceq 'PriorLaunch'
$late=$visible | Where-Object Offer -ceq 'SameSession'
if ($visible.Count -ne 3 -or $stored.MeanDrawMs -cne '1' -or $stored.PassedSamples -cne '7' -or
    $late.Result -cne 'Late' -or $late.Timed -cne '0' -or $late.MeanDrawMs) { throw 'Invalid frequency conversion or command attribution' }
$pred=@(Import-Csv "$out\test61-lineage.csv" | Where-Object Segment -ceq $id)
if ($pred.Count -ne 3 -or ($pred | Where-Object Mode -ceq 'All').PriorAllOutputsMatched -cne '1' -or
    ($pred | Where-Object Mode -ceq 'Cpu').Conflicted -cne '1' -or
    ($pred | Where-Object Mode -ceq 'Slot').AttributesMatchPositionsChanged -cne '1') { throw 'Mixed prediction modes' }
# Corruption in one report drops that report only. No stale detailed tables.
Add-Content $hist "$at,28,All,1,1,0,0,0,0,1,0,1,1,1,0,1" -Encoding ASCII
[IO.File]::AppendAllText($draw,"$end,0,Live,0000000000000000,3,1,2,3")
@('Views,AllocatedBytes','2,513') | Set-Content "$out\patrick-pages42.txt" -Encoding ASCII
@($header;foreach ($i in 0..17) { "0,True,3,1,64,1,2,0,9,4,5,10,1,2" }) | Set-Content $windows -Encoding ASCII
$x=Get-Outcome42
if ($x.VisibilityFile -cne 'Invalid' -or $x.LineageFile -cne 'Invalid' -or $x.page42_attempt -or $x.SessionPageViews -or
    [IO.File]::Exists("$out\test61-visibility.csv") -or [IO.File]::Exists("$out\test61-lineage.csv")) { throw 'Invalid report retained' }
Remove-Item -LiteralPath $draw,$hist,"$out\test61-static-evidence.csv"
@('Segment,StaticArm,Capture','Session,Control,Clean',"$id,Control,Clean") | Set-Content "$out\test61-gates.csv"
@($header;foreach ($i in 0..17) { "$($i*10),True,3,1,64,1,2,0,9,0,0,10,1,2" }) | Set-Content $windows -Encoding ASCII
$x=Get-Outcome42
if ($x.VisibilityFile -cne 'Missing' -or $x.LineageFile -cne 'Missing' -or $x.CommandEvidence -cne 'Inconclusive' -or
    $x.SampledFullStoredCommands -or $x.replay42_would_offer -cne '162' -or $x.replay42_prior_offer -cne '0') {
    throw 'Missing diagnostic probes must not invalidate a clean comparison or create an observed bypass'
}
