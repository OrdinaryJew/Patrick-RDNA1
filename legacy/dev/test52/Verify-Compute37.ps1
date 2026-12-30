param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'compute specialization receipts'
[void][IO.Directory]::CreateDirectory($out)
$raw="$out\patrick-kernel37.txt"
$compile="$out\patrick-compute37.txt"
$meta="$out\active-profile.txt"
$details="$out\test52-compute-selection.csv"
$compiler="$out\test52-compute-ir.csv"
$health="$out\test52-compute-health.csv"
$build='a'*40
@('Generation=52',"Native=$build") | Set-Content $meta
$x='39f0e9aeb156a61c'
$y='8bbcbda6008eaa37'
$header='Program,Variant,Selected,Bytes,Body'
$gpu=@($header,"$x,0,true,1099,0000000000000001","$x,0,false,1099,0000000000000002","$y,1,true,2048,deadbeefdeadbeef")
$ir="Patrick compute37 shader=$x wave=32 reads=30 metadata=10 tagged=16 untagged=4 invalid=1 unique=2 changed=3 fenced=4 distant=3 exact=2 components=1 cross=2 texture=1 descriptor=2 constants=9 address=5 guard=1 phi=8 barriers=2"
$gpu | Set-Content $raw
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test1\Preload.ps1"
$record=@{ Cache=$out; Build=$build; File='patrick-compute37.txt'; Pattern='^Patrick compute37 shader=(?:39f0e9aeb156a61c|8bbcbda6008eaa37) wave=32 [0-9a-z_= ]+$' }
@(('Build='+('b'*40)),$ir) | Set-Content $compile
Save-PatrickCompilerRows37 @record -Rows @($ir,'Patrick body36 shader=39f0e9aeb156a61c')
Save-PatrickCompilerRows37 @record -Rows @($ir.Replace($x,$y))
$saved=[IO.File]::ReadAllLines($compile)
if ($saved.Count -ne 3 -or $saved[0] -cne "Build=$build" -or $saved[1] -cne $ir -or $saved[2] -cne $ir.Replace($x,$y)) {
    throw 'Incremental receipt failed to replace a stale build or preserve both targets.'
}
& "$PSScriptRoot\Compute37.ps1" -Output $out
$r=@(Import-Csv $details)
$report=Import-Csv $health
$sites=@(Import-Csv $compiler)
if ($report.SelectedPrograms -ne '2' -or $report.FallbackRows -ne '1' -or $report.IRRows -ne '2' -or
    $r[0].BothOutcomes -ne 'True' -or $r[1].Selected -ne 'False' -or $r[2].BothOutcomes -ne 'False' -or
    $sites[0].Forwarded -ne '3' -or $sites[1].Program -ne $y -or $sites[0].fenced -ne '4') {
    throw 'Compute selection, overlapping counters or rejection reasons lost.'
}
foreach ($bad in @($ir.Replace('reads=30','reads=31'),$ir.Replace('cross=2','cross=4'),
        $ir.Replace($x,'0000000000000000'),$ir.Replace('fenced=4','fenced=3'),$ir.Replace('wave=32','wave=64'))) {
    @("Build=$build",$ir,$bad) | Set-Content $compile
    & "$PSScriptRoot\Compute37.ps1" -Output $out
    $r=Import-Csv $health
    if ($r.PreloadStatus -ne 'Rejected' -or $r.SelectedPrograms -ne '2' -or [IO.File]::Exists($compiler)) {
        throw 'Bad compiler data retained or independent runtime evidence discarded.'
    }
}
@(('Build='+('b'*40)),$ir) | Set-Content $compile
& "$PSScriptRoot\Compute37.ps1" -Output $out
if ((Import-Csv $health).PreloadStatus -ne 'Rejected') { throw 'Wrong compiler build accepted.' }
[IO.File]::Delete($compile)
& "$PSScriptRoot\Compute37.ps1" -Output $out
$r=Import-Csv $health
if ($r.PreloadStatus -ne 'Unavailable' -or $r.SelectedPrograms -ne '2') { throw 'Warm cache selection lost.' }
$gpu+$gpu[1] | Set-Content $raw
@("Build=$build",$ir) | Set-Content $compile
& "$PSScriptRoot\Compute37.ps1" -Output $out
$r=Import-Csv $health
if ($r.RuntimeStatus -ne 'Rejected' -or $r.SelectedPrograms -ne '0' -or $r.IRRows -ne '1' -or [IO.File]::Exists($details)) {
    throw 'Bad runtime evidence retained or independent compiler evidence lost.'
}
'Generation=36' | Set-Content $meta
& "$PSScriptRoot\Compute37.ps1" -Output $out
if ([IO.File]::Exists($health) -or [IO.File]::Exists($compiler)) { throw 'Mixed generation compute evidence.' }
