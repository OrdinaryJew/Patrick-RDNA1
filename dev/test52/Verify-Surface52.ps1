param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'native coverage 52'
[void][IO.Directory]::CreateDirectory($out)
$check=Join-Path $PSScriptRoot 'Surface52.ps1'
$start=1767225600000L
$valid=@{Mode='Diagnostic';Windows=@{'Manual01-100'=@{Start=$start}};Device=@{};Reference=@{}}
$pair='f5267481806849cf,61d47169dce53a3b'
$device=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Status,Triangles,Moving,Indices,Positions,ExactPosition,Attributes,MaxMilliPx,MaxDepthPpb,GridHits,GridMismatch,Center,Complete,ExactStream,Skipped')
$attempt=@('InputId,Mesh,Pixel,Located,Sites,Queued')
$queue=@('InputId,Mesh,Pixel,Model,Reason,Allocated,Pending')
$surface=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Moving,Static,ExactMask,NearMask,MaxPpm,Geometry,Hits,Center,Queued,Skipped')
$raster=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,View,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Center,Skipped')
$clip=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Path,Status,Projected,Faces,Visible,Hits,Mismatch,Center,Attributes,Moving,Skipped')
foreach ($i in 1..5) {
    $k=$i.ToString('x16')
    $tick=if ($i -eq 5) { $start+180000 } else { $start+$i }
    $model=if ($i -eq 3) { 13 } else { 12 }
    $id="$tick,$i,$k,$pair,64,9,$model"
    $v="$id,Prior,Scored,4,1,1,1,896,1,1,0,0,0,0,1,9,1,12,10,3,1,3,1,0,4095,4095,896,0,0,0,0,0,0,0,0,0,0".Split(',')
    $valid.Device[$k]=$v;$valid.Reference[$k]=1
    if ($i -eq 4) {
        $v[11]='0';$v[15]='0'
        $queue+="$k,$pair,12,PoolLimit,192,0"
        $attempt+="$k,$pair,1,3,0"
        $device+="$id,NoPacket,4,0,0,0,0,0,0,0,0,0,0,0,0,0"
        continue
    }
    $queue+="$k,$pair,$model,QueuedReuse,19,0"
    $attempt+="$k,$pair,1,3,1"
    if ($i -eq 2) {
        $device+="$id,Scored,4,1,1,0,0,0,12,4,0,0,0,0,0,0"
        $clip+="$id,Gpu,Match,5,4,2,23,0,1,0,1,0"
        $surface+="$id,4,1,1,0,7,2,Clipped,23,1,1,0"
    } else {
        $device+="$id,Scored,4,1,1,1,0,1,12,4,3,0,1,1,0,0"
        $surface+="$id,4,1,1,7,7,0,Front,3,1,1,0"
    }
    $raster+="$id,4,Overview,9,9,0,0,0,0,0,0"
    if ($i -eq 3) { $raster+="$id,4,NativeCrop,5,6,1,2,1,2,0,0" }
    else { $raster+="$id,4,NativeCrop,11,11,0,0,0,0,1,0" }
}
$device | Set-Content "$out\patrick-device51.txt" -Encoding ASCII
$attempt | Set-Content "$out\patrick-path51.txt" -Encoding ASCII
$queue | Set-Content "$out\patrick-queue52.txt" -Encoding ASCII
$clip | Set-Content "$out\patrick-clip51.txt" -Encoding ASCII
$surface | Set-Content "$out\patrick-surface52.txt" -Encoding ASCII
$raster | Set-Content "$out\patrick-raster52.txt" -Encoding ASCII
& "$PSScriptRoot\Device51.ps1" -Output $out -Validated51 $valid
& "$PSScriptRoot\Clipping51.ps1" -Output $out -Validated51 $valid
if ($valid.Receipts52.Count -ne 4 -or $valid.Clip52.Count -ne 1) { throw 'Missing joined test inputs' }
& $check -Output $out -Validated51 $valid
$table=Import-Csv "$out\test52-surface.csv"
$models=Import-Csv "$out\test52-surface-models.csv"
$crop=Import-Csv "$out\test52-raster.csv" | Where-Object View -ceq NativeCrop
$blocked=Import-Csv "$out\test52-queue.csv" | Where-Object Reason -ceq PoolLimit
if ($table.Scored -ne '3' -or $table.Front -ne '2' -or $table.Clipped -ne '1' -or $table.ExactDraws -ne '2' -or
    $table.WithinTolerance -ne '3' -or $table.NativeCovered -ne '3' -or $table.NativeProbeWithFields -ne '2' -or
    $table.BothViewsWithFields -ne '2' -or $table.RepeatCropModels -ne '1' -or $models.Count -ne 2 -or
    $table.UnscoredFields -ne '0' -or $table.MissingPairs -ne '0' -or $table.Skipped -ne '0' -or $table.SavedMs -or
    $table.AuthorizesReplay -ne 'False' -or $crop.Lost -ne '1' -or $crop.Added -ne '2' -or $crop.FaceMismatch -ne '1' -or
    $crop.DepthMismatch -ne '2' -or $blocked.ReferenceCenter -ne '1') { throw "Bad surface or paired raster classification $table $crop $blocked" }
# Missing native pair cannot count even when the Overview drew pixels.
$raster[0..3] | Set-Content "$out\patrick-raster52.txt" -Encoding ASCII
& $check -Output $out -Validated51 $valid
$table=Import-Csv "$out\test52-surface.csv"
if ($table.MissingPairs -ne '2' -or $table.RasterPairs -ne '1' -or $table.RepeatCropModels -ne '0') { throw 'Partial view promoted' }
foreach ($bad in $raster[1],($raster[1] -replace ',9,9,',',5,9,'),($raster[1] -replace ',Overview,',',Other,')) {
    (@($raster[0],$raster[1],$raster[2]) + @($bad)) | Set-Content "$out\patrick-raster52.txt" -Encoding ASCII
    & $check -Output $out -Validated51 $valid
    if ((Test-Path "$out\test52-raster.csv") -or !(Test-Path "$out\test52-surface.csv")) { throw 'Invalid coverage contaminated field report' }
}
foreach ($bad in $surface[1],($surface[2] -replace 'Clipped','Front'),($surface[2] -replace ',0,7,2,',',3,1,2,'),($surface[2] -replace ',1,0$',',1,1')) {
    @($surface[0],$surface[1],$bad) | Set-Content "$out\patrick-surface52.txt" -Encoding ASCII
    & $check -Output $out -Validated51 $valid
    if (Test-Path "$out\test52-surface.csv") { throw 'Inconsistent surface evidence accepted' }
}
Write-Host 'Verified GPU surface tolerance, separate clipped receipts, native crop and overview pairing, queue diagnostics and missing pairs.'
