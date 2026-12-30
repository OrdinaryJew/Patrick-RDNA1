param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test58 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'surface fields'
[void][IO.Directory]::CreateDirectory($out)
$raw="$out\patrick-attrs51.txt"
$report="$out\test58-attrs.csv"
$method="$out\test58-attrs-methods.csv"
$word="$out\test58-attrs-words.csv"
$check="$PSScriptRoot\Attrs51.ps1"
$pair='f5267481806849cf,61d47169dce53a3b,64,9,12'
$a="1767225600001,1,0000000000000001,$pair"
$b="1767225600002,2,0000000000000002,$pair"
$past="1767225780000,3,0000000000000003,$pair"
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Methods,Exact,Near,Best,MaxPpm,Word44,Word48,Word52,Live44,Live48,Live52,AffineMask,ConstantMask,FloatMask,Skipped'
$good='2147483649,2147483648,2147483648,2147483648,0,1,32,8,1,32,8,7,4,7,0'
$other='2147483649,1,1,1,0,1,32,8,1,32,8,7,4,7,0'
$partial='2147483649,0,2147483648,2147483648,5,1,0,8,1,32,8,7,4,7,0'
$validated=@{Mode='Clean'; Windows=@{'Manual01-100'=@{Start=1767225600000L}}; Rows=@{}}
foreach ($identity in $a,$b,$past) {
    $v="$identity,Prior,Scored,4,1,1,1,896,1,1,1,1,0,0,1,9,1,12,10,3,1,3,1,0,4095,4095,896,1,1,4,0,1,1,0,0,0,0".Split(',')
    $validated.Rows[$v[2]]=$v
}
function Read-PatrickAttributeFixture51([string]$Second) {
    @($header,"$b,$Second","$past,$other","$a,$good") | Set-Content $raw -Encoding ASCII
    & $check -Output $out -Validated51 $validated
    if (Test-Path -LiteralPath $report) { Import-Csv -LiteralPath $report }
}
$s=Read-PatrickAttributeFixture51 $good
$top=Import-Csv -LiteralPath $method | Where-Object Method -eq '2147483648'
if ($s.Scored -ne '2' -or $s.ExactWithMotion -ne '2' -or $s.RepeatModels -ne '1' -or
    $s.RepeatCenterModels -ne '1' -or $s.ExactCovered -ne '2' -or $s.Skipped -ne '0' -or
    $s.AuthorizesReplay -ne 'False' -or $top.Trials -ne '2' -or $top.RepeatModels -ne '1' -or
    $validated.Rows.Count -ne 3) { throw 'Rolling method mask, join identity or capture boundary' }
$s=Read-PatrickAttributeFixture51 $other
if ($s.AnyExact -ne '2' -or $s.RepeatModels -ne '0') { throw 'Two different methods accepted as repeated success' }
$s=Read-PatrickAttributeFixture51 $partial
$y=Import-Csv -LiteralPath $word | Where-Object { $_.ByteOffset -eq '48' -and $_.Relation -eq '-Y' }
if ($s.AnyExact -ne '1' -or $s.AnyNear -ne '2' -or $s.RepeatCenterModels -ne '0' -or
    $y.PredictedNear -ne '1' -or $y.NonconstantLiveNear -ne '2' -or $y.Affine -ne '2') {
    throw 'Live reference or near alternative promoted to exact'
}
foreach ($case in '0:4294967296','1:2','2:0','3:3','4:1','5:4194304','14:1','13:5') {
    $bad=$good.Split(',')
    $idx,$value=$case.Split(':')
    $bad[[int]$idx]=$value
    if ((Read-PatrickAttributeFixture51 ($bad -join ',')) -or (Test-Path $method) -or (Test-Path $word)) {
        throw "Accepted invalid field $case or preserved stale output"
    }
}
@($header,"$a,$good","$b,$good") | Set-Content $raw -Encoding ASCII
& $check -Output $out -Validated51 $validated
if (Test-Path $report) { throw 'Ignored missing out-of-window surface row' }
@($header,"$a,$good","$a,$good","$past,$other") | Set-Content $raw -Encoding ASCII
& $check -Output $out -Validated51 $validated
if (Test-Path $report) { throw 'Accepted duplicate surface row' }
Write-Host 'Verified surface method independence, live-only relationships, high mask bit and incomplete captures.'
