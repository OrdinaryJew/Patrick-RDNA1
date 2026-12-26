param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test31 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'indirect27'
$id='Manual01-112233'
[void][IO.Directory]::CreateDirectory("$folder\$id")
$run="$PSScriptRoot\Indirect.ps1"
$src="$folder\patrick-indirect27.txt"
$dest="$folder\test31-indirect.csv"
@('Generation=31','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,BenchmarkEligible,ManualComplete,Status',"$id,Diagnostic,True,True,Complete") | Set-Content "$folder\test31-capture.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$folder\$id\capture-clock.txt"
$zero='0000000000000000'
$programs='1111111111111111,2222222222222222'
$writer='1234abcd1234abcd'
$body='123456789abcdef0,0123456789abcdef'
$token='3333333333333333'
$records=@('UtcMs,Epoch,Mesh,Pixel,Direct,Groups,Cap,RawX,Check,Path,Row,Writer,Shape,LiveBody,InputId',
    "1767225600000,4,$programs,0,1,4,1,Exact,Local,4,$writer,$body,$token",
    "1767225600001,5,$programs,0,4,4,512,Clamped,Multi,,$writer,$body,$token",
    "1767225600002,5,$programs,0,0,4,,Oversize,Empty,,$writer,-,-,$zero",
    "1767225600003,5,$programs,0,0,4,0,Exact,Empty,,$writer,-,-,$zero",
    "1767225600004,6,$programs,0,1,4,,NoWitness,FixedWidth,,$writer,$body,$token",
    "1767225600005,7,$programs,1,1,4,,Direct,Direct,,$zero,$body,$token",
    "1767225779999,8,$programs,0,1,4,1,Exact,Miss,,$zero,$body,$zero",
    "1767225780000,9,$programs,0,1,4,1,Exact,Local,9,$writer,$body,$token")
$records | Set-Content $src -Encoding ASCII
& $run -Output $folder
$rows=@(Import-Csv $dest)
$r=$rows | Where-Object Writer -eq $writer
if ($rows.Count -ne 3 -or $r.Samples -ne '5' -or $r.Epochs -ne '3' -or $r.Nonempty -ne '3' -or
    $r.Groups -ne '6' -or $r.InputIdSamples -ne '3' -or $r.DistinctInputIds -ne '1' -or
    $r.VerifiedX -ne '4' -or $r.VerifiedGroups -ne '5' -or $r.VerifiedNonemptyX -ne '2' -or
    $r.RawGroups -ne '513' -or $r.DistinctRawX -ne '3' -or $r.ExactX -ne '2' -or $r.ClampedX -ne '1' -or
    $r.OversizeX -ne '1' -or $r.MissingX -ne '1' -or $r.FixedWidth -ne '1' -or
    $r.Local -ne '1' -or $r.BeyondTop2 -ne '1' -or $r.DistinctRows -ne '1' -or $r.AuthorizesReplay -ne 'False' -or
    ($rows | Where-Object Kind -eq Direct).VerifiedX -ne '0' -or
    ($rows | Where-Object Miss -eq 1).Writer -ne $zero) { throw 'GPU argument, writer or bank path mismatch.' }
# Test 29 stopped in the writer field of a Direct command. Only the
# unterminated tail can be discarded. Keep the segment's exact start/end.
$cut="1767225780001,9,$programs,1,22,512,,Direct,Direct,,00000000"
[IO.File]::AppendAllText($src,$cut,[Text.Encoding]::ASCII)
$rawBefore=[IO.File]::ReadAllText($src)
& $run -Output $folder
$rows=@(Import-Csv $dest)
$r=$rows | Where-Object Writer -eq $writer
if ($rows.Count -ne 3 -or $r.TruncatedCommandTail -ne 'True' -or $r.SessionCommands -ne '8' -or
    $r.Samples -ne '5' -or $r.VerifiedX -ne '4' -or $r.AuthorizesReplay -ne 'False' -or
    [IO.File]::ReadAllText($src) -cne $rawBefore) { throw 'Interrupted command did not preserve the validated prefix.' }
foreach ($tail in @($cut,($cut + [Environment]::NewLine + $records[1]))) {
    @($records + $tail) | Set-Content $src -Encoding ASCII
    & $run -Output $folder
    if ([IO.File]::Exists($dest)) { throw 'A terminated broken command was silently ignored.' }
}
foreach ($bad in @('0,1,4,5,Exact,Local,4','0,1,4,1,Exact,Local,32768','0,1,4,1,Exact,FixedWidth,',
    '0,1,4,1,Exact,Miss,1','0,0,4,0,Exact,Local,4','0,1,4,1,Conflict,Invalid,')) {
    @($records[0],"1767225600000,8,$programs,$bad,$writer,$body,$token") | Set-Content $src -Encoding ASCII
    if ([Patrick.Test31.Indirect]::Run($src,"$folder\bad.csv",$id,1767225600000L)) {
        throw "Contradictory GPU argument evidence accepted for $bad"
    }
}
@('Generation=31','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$folder\active-profile.txt"
& $run -Output $folder
if (Test-Path -LiteralPath $dest) { throw 'Clean drive reported Diagnostic evidence.' }
Write-Host 'Test 31 verified original GPU X counts, writer candidates, nonempty groups, path separation and invalid records.'
