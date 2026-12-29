[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test47 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'one view readback'
$id='Manual01-100'
[void][IO.Directory]::CreateDirectory("$out\$id")
$raw=Join-Path $out 'patrick-witness45.txt'
$dest=Join-Path $out 'test47-witness.csv'
$check=Join-Path $PSScriptRoot 'Witness.ps1'
@('Generation=47','Rendering47=Candidate','CaptureMode=Diagnostic','ProfileGpu=True') | Set-Content "$out\active-profile.txt"
@('Segment,Mode,ManualEnded,ManualComplete,BenchmarkEligible,Status',"$id,Diagnostic,True,True,True,Complete") |
    Set-Content "$out\test47-capture.csv"
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC','Start,Manual01,100,10000000,180,2026-01-01T00:00:00Z') |
    Set-Content "$out\markers.csv"
@('Marked=True','Scene=Manual01','RequestedSeconds=180','CaptureStartUTC=2026-01-01T00:00:00Z',
    'CaptureEndUTC=2026-01-01T00:03:00Z') | Set-Content "$out\$id\capture-clock.txt"
$head='UtcMs,Epoch,Mesh,Pixel,Slot,Dword,Bytes,Class,Status'
$site='7eefb872d56bb1d8,8c5512c9589ff899,1,8,64'
$first="1767225600000,9,$site,1,First"
$sample=@($head,$first,"1767225600020,12,$site,1,Repeat","1767225600001,9,$site,1,Repeat",
    "1767225600002,10,$site,2,First","1767225600003,0,$site,2,Repeat","1767225600004,11,$site,0,MapFailed",
    "1767225600005,11,$site,0,Limit","1767225779999,16,$site,1,Repeat".Replace(',1,8,64,',',1,16,64,'),
    "1767225780000,17,$site,2,Repeat")
$sample | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out
$rows=@(Import-Csv -LiteralPath $dest)
$a=$rows | Where-Object Dword -ceq '8'
$b=$rows | Where-Object Dword -ceq '16'
if ($rows.Count -ne 2 -or $a.Segment -cne $id -or $a.Observations -ne '7' -or $a.Valid -ne '5' -or
    $a.MapFailed -ne '1' -or $a.Limited -ne '1' -or $a.DistinctContents -ne '2' -or $a.Repeats -ne '3' -or
    $a.FirstEpoch -ne '9' -or $a.FirstRepeatEpoch -ne '9' -or $a.FirstCrossEpoch -ne '12' -or
    $a.CrossEpochSamples -ne '1' -or $a.CrossEpochContents -ne '1' -or $a.PositiveEpochSamples -ne '4' -or
    $a.CrossEpochFraction -cne '0.25' -or $a.AuthorizesReplay -cne 'False' -or $a.SavedMs -or $a.Classes -or
    $b.Repeats -ne '0' -or $b.FirstCrossEpoch -or $b.CrossEpochFraction -ne '0') { throw 'Incorrect GPU view recurrence' }
foreach ($bad in $first,$first.Replace(',1,First',',3,Repeat'),$first.Replace(',1,First',',0,First'),$first.Replace('First','Limit'),$first.Replace(',9,',',09,'),
    $first.Replace(',9,',',18446744073709551616,'),$first.Replace(',8,64,',',8,63,')) {
    $sample+$bad | Set-Content -LiteralPath $raw -Encoding ASCII
    & $check -Output $out
    if (Test-Path -LiteralPath $dest) { throw 'Malformed GPU readback accepted' }
}
[IO.File]::WriteAllText($raw,($sample -join [char]10))
& $check -Output $out
if (Test-Path -LiteralPath $dest) { throw 'Truncated GPU readback accepted' }
$sample | Set-Content -LiteralPath $raw -Encoding ASCII
@('Generation=47','Rendering47=Candidate','CaptureMode=Clean','ProfileGpu=False') | Set-Content "$out\active-profile.txt"
& $check -Output $out
if (Test-Path -LiteralPath $dest) { throw 'Clean result inherited diagnostic observations' }
Write-Host 'Test 47 verified per-site GPU readback recurrence without replay or savings claims.'
