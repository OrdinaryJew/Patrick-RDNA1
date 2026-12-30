param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test41 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'kernel receipts'
[void][IO.Directory]::CreateDirectory($out)
$raw="$out\patrick-kernel36.txt"
$compile="$out\patrick-compile36.txt"
$profileFile="$out\active-profile.txt"
$details="$out\test41-kernel-details.csv"
$compiler="$out\test41-compiler.csv"
$health="$out\test41-kernel-health.csv"
@('Generation=41','Rendering41=Candidate') | Set-Content $profileFile
$header='Program,Stage,Variant,Selected,Bytes,Body,RootSrvs,RootUavs,RootCbvs,Samplers'
$cs='39f0e9aeb156a61c'
$ps='59b1ba494f18c894'
$gpu=@($header,
    "$cs,Compute,0,true,1234,1234567890abcdee,4,0,2,7",
    "$cs,Compute,2,false,1333,1234567890abcdef,4,0,2,7",
    "$ps,Pixel,1,true,1900,beefbeefbeefbeef,0,4,1,0")
$stats="Patrick compute36 shader=$cs wave=32 blocks=6 ir=80 dxil_bytes=1234 integer=15 bit_folds=3 guard_folds=4 carry_folds=2 shared=8 shared_cross=3 metadata=3 metadata_hits=1 resource=6 resource_hits=3 texture=7 texture_hits=1 atomics=3 barriers=2 wave_ops=2 branches=6"
$bodies=@("Patrick body36 shader=$ps pixel=true old_bytes=1900 new_bytes=1900 identical=true",
    "Patrick body36 shader=$cs pixel=false old_bytes=1234 new_bytes=1234 identical=false")
$observed=@($bodies[0],$stats,$bodies[1])
$gpu | Set-Content $raw
$observed | Set-Content $compile
function Measure-Test41Receipts {
    & "$PSScriptRoot\KernelDetails.ps1" -Output $out
}
Measure-Test41Receipts
$r=@(Import-Csv $details)
$report=Import-Csv $health
$ir=Import-Csv $compiler | Where-Object Kind -eq 'IR'
if ($r.Count -ne 3 -or $r[0].PreloadAtSameLength -ne 'Changed' -or
    $r[1].PreloadAtSameLength -ne 'Fallback' -or $r[2].PreloadAtSameLength -ne 'Identical' -or
    $r[0].RuntimeChangeVerified -ne 'False' -or $r[0].Body -ne '1234567890abcdee' -or
    $report.SelectedPrograms -ne '2' -or $report.SelectedRows -ne '2' -or $report.FallbackRows -ne '1' -or
    $report.ChangedBodies -ne '1' -or $report.IdenticalBodies -ne '1' -or
    $ir.StaticDecisions -ne '21' -or $ir.Inspect -notlike '*Atomic operations*') {
    throw 'Kernel receipts lost selections, same-sized changes or IR evidence.'
}
$build='a'*40
@('Generation=41','Rendering41=Candidate',"Native=$build") | Set-Content $profileFile
@("Build=$build")+$observed | Set-Content $compile
Measure-Test41Receipts
if ((Import-Csv $health).PreloadStatus -ne 'Observed') { throw 'Valid build receipt rejected.' }
@("Build="+('b'*40))+$observed | Set-Content $compile
Measure-Test41Receipts
if ((Import-Csv $health).PreloadStatus -ne 'Rejected') { throw 'Mismatched build accepted.' }
@('Generation=41','Rendering41=Candidate') | Set-Content $profileFile
# The renderer may report both outcomes for one variant. Interleaved
# compiler bodies of the same size cannot disambiguate this case.
$gpu+"$cs,Compute,0,false,1234,0000000000000001,4,0,2,7" | Set-Content $raw
$observed+"Patrick body36 shader=$cs pixel=false old_bytes=1234 new_bytes=1234 identical=true" | Set-Content $compile
Measure-Test41Receipts
$r=@(Import-Csv $details)
if ($r[0].PreloadAtSameLength -ne 'Mixed' -or $r[0].BothOutcomes -ne 'True' -or
    $r[3].BothOutcomes -ne 'True' -or $r[3].Selected -ne 'False') { throw 'Conflicting receipts were combined.' }
# Keep valid selections when a cold receipt is missing or malformed.
$gpu | Set-Content $raw
[IO.File]::Delete($compile)
Measure-Test41Receipts
if ((Test-Path $compiler) -or (Import-Csv $health).PreloadStatus -ne 'Unavailable' -or
    @(Import-Csv $details)[0].PreloadAtSameLength -ne 'Unknown') { throw 'Warm selection invented a translation.' }
foreach ($bad in @($stats.Substring(0,$stats.Length-2),$stats.Replace('shared_cross=3','shared_cross=9'),
    $bodies[0].Replace('old_bytes=1900','old_bytes=1000'))) {
    @($stats,$bad) | Set-Content $compile
    Measure-Test41Receipts
    if ((Test-Path $compiler) -or (Import-Csv $health).PreloadStatus -ne 'Rejected' -or
        (Import-Csv $health).SelectedRows -ne '2') { throw 'Broken compiler receipt accepted.' }
}
$observed | Set-Content $compile
foreach ($bad in @($gpu[1],"$cs,Compute,1,true,1234",$gpu[1].Replace('Compute','Pixel'),
    $gpu[1].Replace($cs,'0000000000000000'),$gpu[2].Replace('false','bad'))) {
    $gpu+$bad | Set-Content $raw
    Measure-Test41Receipts
    if ((Test-Path $details) -or (Import-Csv $health).RuntimeStatus -ne 'Rejected' -or
        (Import-Csv $health).SelectedPrograms -ne '0') { throw 'Malformed GPU receipt accepted.' }
}
@('Generation=41','Rendering41=Control') | Set-Content $profileFile
[IO.File]::Delete($raw)
Measure-Test41Receipts
if (!(Test-Path $compiler) -or (Test-Path $details) -or (Import-Csv $health).RuntimeStatus -ne 'Unavailable' -or
    (Import-Csv $health).PreloadStatus -ne 'Observed') {
    throw 'Shared preload and independent runtime evidence were conflated.'
}
$gpu | Set-Content $raw
Measure-Test41Receipts
if (!(Test-Path $details) -or (Import-Csv $health).RuntimeStatus -eq 'Rejected') { throw 'Shared compiler selection missing in control.' }
@('Generation=35','Rendering41=Candidate') | Set-Content $profileFile
Measure-Test41Receipts
if (Test-Path $health) { throw 'Stale summary retained after wrong generation.' }
Write-Host 'Test 41 kernel receipts, variant ambiguity, control, fallbacks and truncation checks passed.'
