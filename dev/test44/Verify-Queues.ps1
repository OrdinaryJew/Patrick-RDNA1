param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test44 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'queue alignment'
[void][IO.Directory]::CreateDirectory($out)
@('Generation=44','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content "$out\active-profile.txt"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
  'Start,Manual01,100000,10000,180,2026-01-01T00:00:00Z',
  'End,Manual01,100000,10000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('Segment,PresentStatus,PresentIntervals','Manual01-100000,Valid,2') | Set-Content "$out\test44-timeline-health.csv"
$timeline=@('Segment,Ordinal,PreviousQPC,PresentQPC','Manual01-100000,1,199800,200000','Manual01-100000,2,200000,200200')
$timeline | Set-Content "$out\test44-timeline.csv"
# Two 20 ms Presents straddling the ten-second boundary. Main intervals
# [0,8), [12,18), [22,32), [38,40) overlap async [6,26) on a different
# clock. The copy wait applies only before the first list in submission 2.
$rows=@('Queue,Submission,WaitBits,SentGpu,Frequency,BeforeQpc,AfterQpc,FirstGpu,LastGpu,RetiredEpoch,Sequence,Dropped',
    '0,1,0,1000,1000,199795,199805,1000,1008,0,1,0',
    '0,2,1,1000,1000,199795,199805,1012,1018,0,2,0',
    '1,3,0,3000,2000,199795,199805,3012,3052,1,3,0',
    '0,2,1,1000,1000,199795,199805,1022,1032,1,4,0',
    '0,4,4,1000,1000,199795,199805,1038,1040,2,5,0')
$rows | Set-Content "$out\patrick-queues38.txt"
& "$PSScriptRoot\Queues.ps1" -Output $out
$health=Import-Csv "$out\test44-queue-health.csv"
$f=@(Import-Csv "$out\test44-queue-frames.csv")
$w=@(Import-Csv "$out\test44-queue-windows.csv")
if ($health.Status -ne 'Observed' -or $health.BlockingProof -ne 'Unavailable' -or $health.MaxBracketMs -ne 1 -or
    $health.MainListRows -ne 4 -or $health.AsyncListRows -ne 1) { throw "Queue coverage $health" }
if ($f.Count -ne 2 -or $f[0].MainListMs -ne 14 -or $f[0].AsyncListMs -ne 14 -or $f[0].BothMs -ne 8 -or
    $f[0].MainFirstSubmission -ne 1 -or $f[0].MainLastSubmission -ne 2 -or $f[0].MainCopyGapMs -ne 4 -or
    $f[1].MainCopyGapMs -ne 0 -or $f[1].MainIntraGapMs -ne 2 -or $f[1].MainRelayGapMs -ne 6 -or
    $f[1].OutsideListsMs -ne 6) { throw 'Wrong list interval, wait or overlap' }
if ($w.Count -ne 23 -or $w[0].ElapsedMs -ne 180000 -or $w[1].ElapsedMs -ne 40 -or $w[1].MainListMs -ne 26 -or
    $w[1].InsideAnyInnerMs -ne 32 -or $w[1].InsideAnyOuterMs -ne 35 -or $w[1].BothMs -ne 12 -or
    $w[5].MainListMs -ne 14 -or $w[6].AsyncListMs -ne 6) { throw 'Incorrect bracket or ten-second partition' }

# The driver's clock moves the first list by 0.4 ms and the second by
# 1 ms. A pre-submission interval must remain separate from a copy wait.
@(($rows[0]+',DriverQpc'),($rows[1]+',199804'),
    '0,2,1,1010,1000,199895,199905,1012,1018,0,2,0,199910',
    ($rows[3]+',0')) | Set-Content "$out\patrick-queues38.txt"
& "$PSScriptRoot\Queues.ps1" -Output $out
$health=Import-Csv "$out\test44-queue-health.csv"
$f=@(Import-Csv "$out\test44-queue-frames.csv")
if ($health.FileDriverInBracket -ne 1 -or $health.FileDriverOutsideBracket -ne 1 -or
    $health.FileBracketFallback -ne 1 -or $health.FileMaxOutsideMs -ne '0.5' -or
    $f[0].MainBeforeSendMs -ne '2.6' -or $f[0].MainCopyGapMs -ne 2) { throw 'Driver clock or submission alignment failed' }

# Duplicate messages must not inflate lists. Reject backwards and uncalibrated
# entries. Do not assign a wait to a gap crossing a missing message.
@($rows[0],$rows[1],$rows[1],
    '0,7,1,1000,1000,199795,199805,1012,1018,11,3,1',
    '0,8,0,1000,1000,199795,199805,1012,1009,11,4,1',
    '0,9,0,1000,0,199795,199805,1012,1020,11,5,1',
    '0,9,0,1000,1000,199795,199805,1022,1022,0,6,1',
    '0,10,2,1000,1000,200100,200110,1030,1035,11,7,1',
    'bad,row') | Set-Content "$out\patrick-queues38.txt"
& "$PSScriptRoot\Queues.ps1" -Output $out
$health=Import-Csv "$out\test44-queue-health.csv"
$f=@(Import-Csv "$out\test44-queue-frames.csv")
if ($health.Status -ne 'Partial' -or $health.FileDuplicateOrUnordered -ne 1 -or $health.FileDropped -ne 1 -or
    $health.FileSequenceGaps -ne 1 -or $health.FileBackwards -ne 1 -or $health.FileUncalibrated -ne 1 -or
    $health.FileMalformed -ne 1 -or $health.ZeroDurationRows -ne 1 -or $health.ClockJumpCandidates -ne 1 -or
    $f[0].MainCopyGapMs -ne 0 -or $f[0].MainListMs -ne 14) { throw 'Incorrect loss or uncertainty handling' }
$timeline -replace ',2,200000,',',2,200001,' | Set-Content "$out\test44-timeline.csv"
& "$PSScriptRoot\Queues.ps1" -Output $out
if (Test-Path "$out\test44-queue-frames.csv") { throw 'Discontinuous timing accepted' }
$timeline | Set-Content "$out\test44-timeline.csv"
@('Generation=44','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Queues.ps1" -Output $out
if (Test-Path "$out\test44-queue-health.csv") { throw 'Diagnostic list accounting enabled in clean mode' }
Write-Host 'Verified Test 44 clock alignment, concurrent lists, wait categories, lost messages and timing uncertainty.'
