param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test58 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'precision comparison 53'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Precision53.ps1'
$raw=Join-Path $out 'patrick-precision53.txt'
$csv=Join-Path $out 'test58-precision.csv'
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Receipts52=@{};Surface52=@{}}
$rows=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Moving,Static,Tried,ExactPosition,Front,Clipped,Hits,Center,AxisMiss,ProjectionMiss,Numeric,ExactFields,NearFields,LivePacked,LiveMotion,Skipped')
foreach ($i in 1..7) {
    $key=$i.ToString('x16')
    $tick=if ($i -eq 7) { $start+180000 } else { $start+$i-1 }
    $model=if ($i -le 2) { 12 } else { 10+$i }
    $id="$tick,$i,$key,f5267481806849cf,61d47169dce53a3b,64,9,$model"
    $moving=[int]($i -ne 6)
    $fixed=[int]($i -ne 4)
    $prefix="$id,4,$moving,$fixed"
    switch ($i) {
        1 {
            # Only the unrounded motion method passes. Both position and
            # field control failures remain in the GPU denominator.
            $device='0,0,0,10,1,0,0,0,0,0,0'
            $surface='0,6,13,Fail,0,0,0,0'
            $trial='15,0,12,0,12,12,1,2,15,0,8,2,2,0'
        }
        2 {
            $device='0,0,0,12,4,0,0,0,0,0,0'
            $surface='0,7,2,Clipped,23,1,0,0'
            $trial='31,0,0,31,31,31,0,0,31,0,31,2,2,0'
        }
        3 {
            # A loss for both unrounded methods offsets the earlier gain.
            $device='1,0,1,1,1,4,0,1,1,0,0'
            $surface='7,7,0,Front,4,1,0,0'
            $trial='31,0,31,0,31,31,0,0,31,1,7,3,1,0'
        }
        4 {
            # Every field passes. An unrelated opaque byte still differs.
            $device='1,0,0,1,1,4,0,1,0,0,0'
            $surface='7,7,0,Front,4,1,0,0'
            $trial='31,0,31,0,31,31,0,0,31,31,31,3,3,0'
        }
        5 {
            $device='1,0,0,2,1,4,0,1,0,0,0'
            $surface='0,3,50,Front,4,1,0,0'
            $trial='1,0,1,0,1,1,0,0,1,0,0,1,1,0'
        }
        default {
            # One stationary observation, one exactly at the exclusive end.
            $device='1,0,0,1,1,4,0,1,0,0,0'
            $surface='0,7,1,Front,4,1,0,0'
            $trial='31,0,31,0,31,31,0,0,31,0,31,2,2,0'
        }
    }
    $valid.Receipts52[$key]="$id,Scored,4,$moving,1,$device".Split(',')
    $valid.Surface52[$key]="$prefix,$surface".Split(',')
    $rows+="$prefix,$trial"
}
$rows | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
$table=@(Import-Csv -LiteralPath $csv)
if ($table.Count -ne 5) { throw 'Expected five fixed methods' }
foreach ($row in $table) {
    if ($row.Scored -ne '6' -or $row.Moving -ne '5' -or $row.GpuWithinTolerance -ne '2' -or
        $row.FixedBytes -ne '4' -or $row.Skipped -ne '0' -or $row.SavedMs -or
        $row.AuthorizesReplay -ne 'False') { throw 'Invalid precision denominator or replay authority' }
}
$observed=$table[0]; $packed=$table[1]; $anchor=$table[2]; $motion=$table[3]; $affine=$table[4]
if ($observed.Method -ne '1' -or $observed.FieldMiss -ne '2' -or $observed.LiveWouldMatch -ne '1' -or
    $observed.StillMissWithLive -ne '1' -or $observed.AxisMiss -ne '1' -or $observed.ExactDraws -ne '1' -or
    $observed.Gained -ne '0' -or $observed.Lost -ne '0' -or $packed.ProjectionMiss -ne '1' -or
    $anchor.WithinTolerance -ne '2' -or $anchor.RepeatedModels -ne '0' -or $motion.Method -ne '8' -or
    $motion.RepeatedModels -ne '1' -or $motion.WithinTolerance -ne '2' -or $motion.Gained -ne '1' -or
    $motion.Lost -ne '1' -or $motion.Clipped -ne '1' -or $motion.GainedAtProbe -ne '1' -or
    $motion.LostAtProbe -ne '1' -or $motion.StillMissWithLive -ne '1' -or $motion.ExactDraws -ne '0' -or
    $affine.Unavailable -ne '2' -or $affine.WithinTolerance -ne '1') { throw 'Incorrect whole-draw precision comparison' }

# Reject gaps, duplicate keys, impossible masks, invalid GPU controls,
# mismatched anchor geometry and partial writes. Clear stale output too.
$rows[0..6] | Set-Content -LiteralPath $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
if (Test-Path -LiteralPath $csv) { throw 'Partial receipt population accepted' }
foreach ($bad in $rows[2],($rows[1] -replace ',15,0,8,2,2,0$',',15,1,8,2,2,0'),
         ($rows[1] -replace ',15,0,12,0,',',15,0,4,0,'),($rows[1] -replace ',15,0,8,2,2,0$',',15,0,9,2,2,0'),
         ($rows[1] -replace ',15,0,12,0,',',32,0,12,0,'),($rows[1] -replace ',64,9,12,',',64,9,99,'),
         ($rows[1] -replace ',0$',',1')) {
    $copy=$rows.Clone()
    $copy[1]=$bad
    $copy | Set-Content -LiteralPath $raw -Encoding ASCII
    & $check -Output $out -Validated51 $valid
    if (Test-Path -LiteralPath $csv) { throw 'Invalid precision evidence accepted' }
}
[IO.File]::WriteAllText($raw,($rows -join "`n"))
& $check -Output $out -Validated51 $valid
if (Test-Path -LiteralPath $csv) { throw 'Truncated precision evidence accepted' }
Write-Host 'Verified whole-draw precision controls, gains, losses, clipping, opaque bytes, live-only diagnostics and invalid receipts.'
