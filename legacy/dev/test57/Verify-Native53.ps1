param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test57 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'native interpolation 53'
[void][IO.Directory]::CreateDirectory($out)
$check="$PSScriptRoot\Native53.ps1"
$raw="$out\patrick-native53.txt"
$summary="$out\test57-native.csv"
$byModel="$out\test57-native-models.csv"
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Device=@{};Reference=@{}}
$device=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Status,Triangles,Moving,Indices,Positions,ExactPosition,Attributes,MaxMilliPx,MaxDepthPpb,GridHits,GridMismatch,Center,Complete,ExactStream,Skipped')
$clip=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Path,Status,Projected,Faces,Visible,Hits,Mismatch,Center,Attributes,Moving,Skipped')
$surface=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Moving,Static,ExactMask,NearMask,MaxPpm,Geometry,Hits,Center,Queued,Skipped')
$raster=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,View,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Center,Skipped')
$native=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,View,Surface,Compared,Near,Exact,MaxPpm,Overlaps,Skipped')
$modelNumbers=0,12,12,13,13,13,14,14,15,16,17,18,19,12,20
foreach ($i in 1..14) {
    $k=$i.ToString('x16')
    $tick=if ($i -eq 13) { $start+180000 } else { $start+$i }
    $pair=if ($i -eq 9) { '443890ea4e874255,af0cbb33fc5c402f,56' } else { 'f5267481806849cf,61d47169dce53a3b,64' }
    $id="$tick,$i,$k,$pair,9,$($modelNumbers[$i])"
    $valid.Device[$k]="$id,Prior,Scored,4,1,1,1,896,1,1,0,0,0,0,1,9,1,12,10,3,1,3,1,0,4095,4095,896,0,0,0,0,0,0,0,0,0,0".Split(',')
    $valid.Reference[$k]=1
    $gpu='Scored,4,1,1,1,0,1,12,4,3,0,1,1,0,0'
    $fields='1,7,7,0,Front,3,1,1,0'
    if ($i -eq 2) {
        $gpu='Scored,4,1,1,0,0,0,12,4,0,0,0,0,0,0'
        $clip+="$id,Gpu,Match,5,4,2,23,0,1,0,1,0"
        $fields='1,0,7,2,Clipped,23,1,1,0'
    } elseif ($i -eq 10) {
        # Stress: agreeing raster output cannot erase failed geometry.
        $gpu='Scored,4,1,1,0,0,1,12,4,0,0,0,0,0,0'
        $fields='1,7,7,0,Fail,0,0,1,0'
    } elseif ($i -eq 11) {
        # A passing vertex result can have no sparse grid hits.
        $gpu='Scored,4,1,1,1,0,0,12,4,0,0,0,0,0,0'
        $fields='1,0,7,2,Front,0,0,1,0'
    } elseif ($i -eq 12) {
        $gpu='Scored,4,1,1,1,0,0,12,4,3,0,1,0,0,0'
        $fields='0,7,7,0,Front,3,1,1,0'
    }
    $device+="$id,$gpu"; $surface+="$id,4,1,$fields"
    if ($i -eq 14) { continue } # Queued with neither raster nor native output.
    $overview='1,9,9,9,0,0,0'
    $coverage='11,11,0,0,0,0,1,0'
    $crop='1,11,11,11,0,0,0'
    switch ($i) {
        1 { $crop='1,11,11,10,10,0,0' }
        3 { $crop='1,9,9,9,0,2,0' }
        4 { $crop='1,10,10,10,0,1,0' }
        5 { $crop='1,11,10,8,11,0,0' }
        6 { $coverage='0,0,0,0,0,0,0,0'; $crop='1,0,0,0,0,0,0' }
        7 { $crop='1,0,0,0,0,11,0' }
        8 { $coverage='5,6,1,2,1,2,0,0'; $crop='1,2,2,2,0,1,0' }
        9 { $overview='0,0,0,0,0,0,0'; $crop='0,0,0,0,0,2,0' }
    }
    $raster+="$id,4,Overview,9,9,0,0,0,0,0,0"
    $raster+="$id,4,NativeCrop,$coverage"
    $native+="$id,4,Overview,$overview"
    $native+="$id,4,NativeCrop,$crop"
}
$device | Set-Content "$out\patrick-device51.txt" -Encoding ASCII
$clip | Set-Content "$out\patrick-clip51.txt" -Encoding ASCII
$surface | Set-Content "$out\patrick-surface52.txt" -Encoding ASCII
$raster | Set-Content "$out\patrick-raster52.txt" -Encoding ASCII
$native | Set-Content $raw -Encoding ASCII
& "$PSScriptRoot\Device51.ps1" -Output $out -Validated51 $valid
& "$PSScriptRoot\Clipping51.ps1" -Output $out -Validated51 $valid
& "$PSScriptRoot\Surface52.ps1" -Output $out -Validated51 $valid
& $check -Output $out -Validated51 $valid
$rows=@(Import-Csv $summary)
$result=$rows | Where-Object { $_.Surface -eq '1' -and $_.View -eq 'NativeCrop' }
$other=$rows | Where-Object { $_.Surface -eq '0' -and $_.View -eq 'NativeCrop' }
if ($rows.Count -ne 4 -or $result.Pairs -ne '11' -or $result.MissingPairs -ne '1' -or
    $result.StressPairs -ne '1' -or $result.StressGeometryMatches -ne '1' -or $result.Empty -ne '1' -or
    $result.GeometryMatches -ne '8' -or $result.WithVertexFields -ne '7' -or $result.OverlapOnly -ne '1' -or
    $result.CheckedMatches -ne '5' -or $result.PartialMatches -ne '2' -or $result.FullMatches -ne '3' -or
    $result.BothViewsChecked -ne '5' -or $result.FieldMisses -ne '1' -or $result.Overlaps -ne '15' -or
    $result.Compared -ne '87' -or $result.Near -ne '86' -or $result.Exact -ne '83' -or $result.MaxPpm -ne '11' -or
    $result.RepeatCropModels -ne '1' -or $result.RepeatFullCropModels -ne '1' -or
    $result.Skipped -ne '0' -or $result.AuthorizesReplay -ne 'False' -or $result.SavedMs -or
    $other.WithVertexFields -ne '1' -or $other.Overlaps -ne '2' -or $other.CheckedMatches -ne '0' -or $other.Compared -ne '0') {
    throw "Incorrect private native classification $result $other"
}
$models=Import-Csv $byModel
$clean=$models | Where-Object Model -eq '12'
$conflict=$models | Where-Object Model -eq '13'
if ($clean.FullCropEpochs -ne '2' -or $clean.RepeatedFullCrop -ne 'True' -or
    $conflict.CropEpochs -ne '2' -or $conflict.Contradictions -ne '1' -or $conflict.RepeatedCrop -ne 'False') {
    throw 'Repeated crop evidence must survive every scored observation'
}
# A field miss in the other view must invalidate repeatability too.
$changed=$native.Clone()
$changed[1]=$changed[1] -replace ',9,9,9,0,0,0$',',9,8,8,15,0,0'
$changed | Set-Content $raw -Encoding ASCII
& $check -Output $out -Validated51 $valid
$clean=Import-Csv $byModel | Where-Object Model -eq '12'
if ($clean.CropEpochs -ne '2' -or $clean.RepeatedCrop -ne 'False') { throw 'Ignored a contradictory overview' }

function Assert-RejectedNative53 {
    & $check -Output $out -Validated51 $valid
    if ((Test-Path $summary) -or (Test-Path $byModel)) { throw 'Invalid native evidence accepted' }
}
# Reject identity changes, invalid pixel totals, impossible error bounds,
# skipped observations, missing views and false field claims on templates.
foreach ($bad in $native[2],($native[1] -replace ',Overview,',',Other,'),($native[1] -replace ',9,12,4,',',9,13,4,'),
    ($native[1] -replace ',1,9,9,9,',',0,9,9,9,'),($native[1] -replace ',9,9,9,0,0,0$',',9,8,9,15,0,0'),
    ($native[1] -replace ',9,9,9,0,0,0$',',9,8,8,10,0,0'),($native[1] -replace ',9,9,9,0,0,0$',',9,9,8,11,0,0'),
    ($native[1] -replace ',9,9,9,0,0,0$',',9,9,9,0,1,0'),($native[1] -replace ',0$',',1')) {
    $changed=$native.Clone(); $changed[1]=$bad
    $changed | Set-Content $raw -Encoding ASCII
    Assert-RejectedNative53
}
$changed=$native.Clone()
$changed[17]=$changed[17] -replace ',0,0,0,0,0,0,0$',',0,9,9,9,0,0,0'
$changed | Set-Content $raw -Encoding ASCII
Assert-RejectedNative53
$native[0..25] | Set-Content $raw -Encoding ASCII
Assert-RejectedNative53
[IO.File]::WriteAllText($raw,($native -join "`n"))
Assert-RejectedNative53
$native | Set-Content $raw -Encoding ASCII
$raster[0..25] | Set-Content "$out\patrick-raster52.txt" -Encoding ASCII
& "$PSScriptRoot\Surface52.ps1" -Output $out -Validated51 $valid
Assert-RejectedNative53

# Attribute the final incomplete observation to the otherwise repeatable
# model. Each missing stage independently invalidates repeatability.
$raster | Set-Content "$out\patrick-raster52.txt" -Encoding ASCII
$valid.Device['000000000000000e'][7]='12'
$device[14]=$device[14] -replace ',9,20,Scored,',',9,12,Scored,'
$surface[14]=$surface[14] -replace ',9,20,4,',',9,12,4,'
$device | Set-Content "$out\patrick-device51.txt" -Encoding ASCII
foreach ($missing in 'MissingPairs','NotQueued','MissingFields','Unscored') {
    if ($missing -eq 'NotQueued') { $surface[14]=$surface[14] -replace ',1,0$',',0,0' }
    if ($missing -eq 'MissingFields') { $surface=$surface[0..13] }
    if ($missing -eq 'Unscored') {
        $device[14]=$device[14] -replace 'Scored,.*$','NotRun,4,1,0,0,0,0,0,0,0,0,0,0,0,0'
        $device | Set-Content "$out\patrick-device51.txt" -Encoding ASCII
    }
    $surface | Set-Content "$out\patrick-surface52.txt" -Encoding ASCII
    & "$PSScriptRoot\Device51.ps1" -Output $out -Validated51 $valid
    & "$PSScriptRoot\Clipping51.ps1" -Output $out -Validated51 $valid
    & "$PSScriptRoot\Surface52.ps1" -Output $out -Validated51 $valid
    & $check -Output $out -Validated51 $valid
    $clean=Import-Csv $byModel | Where-Object Model -eq '12'
    if ($clean.$missing -ne '1' -or $clean.FullCropEpochs -ne '2' -or
        $clean.RepeatedCrop -ne 'False' -or $clean.RepeatedFullCrop -ne 'False') {
        throw "Repeated incomplete model with $missing"
    }
}
Write-Host 'Verified native geometry and field joins, overlap exclusions, crop repeatability and invalid input rejection.'
