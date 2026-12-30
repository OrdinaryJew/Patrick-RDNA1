param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'surface precision'
[void][IO.Directory]::CreateDirectory($out)
$raw=Join-Path $out 'patrick-bias52.txt'
$report=Join-Path $out 'test61-bias.csv'
$methods=Join-Path $out 'test61-bias-methods.csv'
$check=Join-Path $PSScriptRoot 'Bias52.ps1'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Tried,Exact,Near,ResidualExact,ResidualNear,Residual2Ulp,LiveExact,LiveNear,PriorOffset,LiveOffset,PriorJitter,LiveJitter,StableBias,HeapOffset,HeapJitter,Skipped'
$pair='f5267481806849cf,61d47169dce53a3b,64,9,12'
$first="1767225600001,1,0000000000000001,$pair"
$second="1767225600002,2,0000000000000002,$pair"
$past="1767225780000,3,0000000000000003,$pair"
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=1767225600000L}};Rows=@{}}
foreach ($identity in $first,$second,$past) {
    $v="$identity,Prior,Scored,4,1,1,1,896,1,1,1,1,0,0,1,9,1,12,10,3,1,3,1,0,4095,4095,896,1,1,4,0,1,1,0,0,0,0".Split(',')
    $valid.Rows[$v[2]]=$v
}
$good='255,1,3,7,7,7,7,7,3,1,4,4,7,1,4,0'
$live='255,0,0,6,6,6,7,7,3,1,4,4,7,1,4,0'
$other='255,128,129,6,7,6,7,7,3,1,4,4,7,1,4,0'
function Get-PatrickBiasFixture52([string]$Row) {
    @($header,"$first,$good","$past,$live","$second,$Row") | Set-Content -LiteralPath $raw -Encoding ASCII
    & $check -Output $out -Validated51 $valid
    if (Test-Path -LiteralPath $report) { Import-Csv -LiteralPath $report }
}
$axes=@(Get-PatrickBiasFixture52 $good)
$all=@(Import-Csv -LiteralPath $methods)
$base=$all | Where-Object Method -eq '1'
if ($axes.Count -ne 3 -or $all.Count -ne 8 -or $base.Trials -ne '2' -or $base.Exact -ne '2' -or
    $base.ExactWithHits -ne '2' -or $base.ExactAtCenter -ne '2' -or $base.RepeatedExactModels -ne '1' -or
    $base.AuthorizesReplay -ne 'False' -or $base.Skipped -ne '0' -or $valid.Rows.Count -ne 3 -or
    $axes[0].HeapOffset -ne '2' -or $axes[1].LiveNeither -ne '2' -or $axes[2].HeapJitter -ne '2') {
    throw 'Incorrect surface precision, repeated or endpoint score'
}
$axes=@(Get-PatrickBiasFixture52 $live)
$base=Import-Csv -LiteralPath $methods | Where-Object Method -eq '1'
if ($axes[0].ExactOnlyWithLive -ne '1' -or $axes[0].NearOnlyWithLive -ne '1' -or
    $axes[1].Residual2Ulp -ne '2' -or $base.RepeatedExactModels -ne '0' -or $base.Exact -ne '1') {
    throw 'Live-assisted match promoted to independent prediction'
}
$valid.Mode='Clean'
$axes=@(Get-PatrickBiasFixture52 $other)
$all=@(Import-Csv -LiteralPath $methods)
$high=$all | Where-Object Method -eq '128'
if ($high.Exact -ne '1' -or $high.Mode -ne 'Clean' -or ($all | Where-Object RepeatedExactModels -ne '0')) {
    throw 'Combined different hypotheses or lost the highest method bit'
}
foreach ($case in '0:256','0:0','1:2','2:0','3:6','4:6','5:4','6:8','7:0','9:0','11:0','15:1') {
    $f=$good.Split(',')
    $idx,$value=$case.Split(':')
    $f[[int]$idx]=$value
    if ((Get-PatrickBiasFixture52 ($f -join ',')) -or (Test-Path -LiteralPath $methods)) {
        throw "Accepted invalid surface field $case or preserved stale results"
    }
}
foreach ($last in "$first,$good","$second,$good","$past,$good") {
    @($header,"$first,$good","$second,$good",$last) | Set-Content -LiteralPath $raw -Encoding ASCII
    & $check -Output $out -Validated51 $valid
    if (($last -eq "$past,$good") -ne (Test-Path -LiteralPath $report)) { throw 'Incorrect repeated identity check' }
}
[IO.File]::Delete($raw)
& $check -Output $out -Validated51 $valid
if ((Test-Path $report) -or (Test-Path $methods)) { throw 'Missing data retained stale surface scores' }
Write-Host 'Test 61 verified surface offset, W-scaled shift, per-word precision and whole-draw formula isolation.'
