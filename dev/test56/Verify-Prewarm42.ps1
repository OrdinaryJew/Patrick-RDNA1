param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test56 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'pipeline evidence 42'
$script42=Join-Path $PSScriptRoot 'Prewarm42.ps1'
$target='e5392adb22c6aabd8ab70f8a298aace5'
$other='63dc520d256f7ea82102891117c6f1c8'
$first='Manual01-4582403962260'
$next='Manual02-4582403962261'
$a="$out\$first"
$b="$out\$next"
foreach ($dir in $a,$b) { [void][IO.Directory]::CreateDirectory($dir) }
$report="$out\test56-prewarm.csv"
$source="$out\test56-capture.csv"
$log="$out\larp-20261228-234707.log"
@('Segment,Mode',"$first,Clean","$next,Diagnostic") | Set-Content -LiteralPath $source
@('CaptureStartUTC=2026-12-29T04:52:15.5368520+00:00','CaptureEndUTC=2026-12-29T04:55:15.5368520+00:00',
    'Marked=True','Scene=Manual01') | Set-Content -LiteralPath "$a\capture-clock.txt"
@('CaptureStartUTC=2026-12-29T04:56:00.0000000+00:00','CaptureEndUTC=2026-12-29T04:59:00.0000000+00:00',
    'Marked=True','Scene=Manual02') | Set-Content -LiteralPath "$b\capture-clock.txt"
$header='Pipeline,PreloadUs,BeginUs,CompleteUs,ReadyAtUseUs,FailedUs'
@($header,"$target,1798519988322857,1798519988323138,1798519989647215,1798519989647259,",
    "$other,,1798519988323138,1798519988385802,,") | Set-Content -LiteralPath "$a\pipeline-lifecycle.csv"
@($header,"$target,,,,1798520161000000,") | Set-Content -LiteralPath "$b\pipeline-lifecycle.csv"
@('Segment,PresentOrdinal,FrameMs',"$first,7581,1255.6022") | Set-Content -LiteralPath "$out\test56-stall-events.csv"
# Reproduce the two wrapped, ANSI-colored T41 notices for a single frame.
$esc=[char]27
$body=foreach ($wait in 1220,1223) {
    "${esc}[2m2026-12-29T04:53:09.647228Z${esc}[0m INFO larp_gpu::pipeline::make: pipeline: stall on"
    "draw/dispatch ms=$wait kind=`"graphics_depth`" rts=1"
    'made_here=false frame=7581 being_made=1 shaders=[mesh'
    "177fdca597643074, pixel 1782423bcce01588] key=$target"
    'prior_draw=true tier=1 warmed=false'
}
$body+="2026-12-29T04:53:10.000001Z INFO larp_gpu::pipeline::make: pipeline: stall on draw/dispatch ms=60 kind=`"graphics_depth`" rts=1 made_here=false frame=7582 being_made=1 shaders=[] key=$other prior_draw=false tier=0 warmed=true"
$body+=$body[-1].Replace('04:53:10','04:56:10')
$body+=$body[-1].Replace('04:56:10','04:59:00').Replace('000001Z','000000Z').Replace('ms=60','ms=999')
$body | Set-Content -LiteralPath $log -Encoding Unicode
& $script42 -Output $out
$r=@(Import-Csv -LiteralPath $report)
$f=@($r | Where-Object { $_.Segment -eq $first -and $_.Pipeline -eq $target })
$s=@($r | Where-Object { $_.Segment -eq $next -and $_.Pipeline -eq $target })
$alt=@($r | Where-Object Pipeline -eq $other)
if ($r.Count -ne 4 -or $f.Count -ne 1 -or $s.Count -ne 1 -or $alt.Count -ne 2 -or
    $f[0].Test41HitchKey -ne 'True' -or $f[0].Lifecycle -ne 'Built during capture' -or
    [double]$f[0].WorkerBuildMs -ne 1324.077 -or $f[0].LongestDrawWaitMs -ne '1223' -or
    $f[0].WaitMessages -ne '2' -or $f[0].UniqueWaitFrames -ne '1' -or $f[0].WaitFrame -ne '7581' -or
    $f[0].SameOrdinalPresentMs -ne '1255.6022' -or $f[0].WarmedAtWait -ne 'false' -or
    $s[0].Lifecycle -ne 'Ready at use, no build observed' -or $s[0].LongestDrawWaitMs -or
    $alt[0].WaitMessages -ne '1' -or $alt[1].LongestDrawWaitMs -ne '60' -or $alt[1].WaitMessages -ne '1') {
    throw 'Worker time, repeated waits, capture boundaries or the known PSO were misclassified.'
}
[IO.File]::Delete($log)
@($header,"$other,,,,1798520161000000,") | Set-Content -LiteralPath "$b\pipeline-lifecycle.csv"
& $script42 -Output $out
$r=@(Import-Csv -LiteralPath $report | Where-Object Segment -eq $next)
if ($r.Count -ne 1 -or $r[0].Lifecycle -ne 'Not observed' -or $r[0].RuntimeLogChecked -ne 'False' -or
    $r[0].LongestDrawWaitMs -or $r[0].WaitMessages) { throw 'Missing data reported as a warm PSO.' }
@('Segment,Mode',"$first,Clean","$first,Clean") | Set-Content -LiteralPath $source
& $script42 -Output $out
if ([IO.File]::Exists($report)) { throw 'Stale PSO evidence after ambiguous capture.' }
Write-Host 'Test 56 verified the hitch key, concurrent and repeated waits, ready-at-use and absent evidence.'
