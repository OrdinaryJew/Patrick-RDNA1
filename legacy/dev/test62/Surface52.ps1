# Diagnostic comparisons only. These reports never authorize a visible draw.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=@{}
if ($null -ne $Validated51) {
    $Validated51.Remove('Surface52')
    $Validated51.Remove('Raster52')
}
foreach ($n in 'surface','surface-models','queue','raster') {
    $dest[$n]=Join-Path $Output "test62-$n.csv"
    Assert-PlainPath $dest[$n]
    [IO.File]::Delete($dest[$n])
}
if (!$Validated51.Device.Count -or !$Validated51.Windows.Count -or $Validated51.Mode -cnotin 'Diagnostic','Clean') { return }

function Read-PatrickEvidence52([string]$Name,[string]$Header,[string]$Pattern) {
    $file=Join-Path $Output "patrick-$Name.txt"
    Assert-PlainPath $file
    if (![IO.File]::Exists($file)) { return }
    $lines=[Collections.Generic.List[object]]::new()
    $r=[IO.File]::OpenText($file)
    try {
        if (!$r.BaseStream.Length -or $r.BaseStream.Length -gt 4MB) { return }
        [void]$r.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
        if ($r.BaseStream.ReadByte() -ne 10) { return }
        [void]$r.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($r.ReadLine() -cne $Header) { return }
        while ($null -ne ($line=$r.ReadLine())) {
            if ($line.Length -gt 240 -or $line -cnotmatch $Pattern -or $lines.Count -ge 16384) { return }
            $lines.Add($line.Split(','))
        }
    } finally { $r.Dispose() }
    return ,$lines
}

function Write-PatrickQueue52 {
    $attempts=$Validated51.Attempts52
    if (!$attempts.Count -or $Validated51.Mode -cne 'Diagnostic') { return }
    $pattern='\A(?:[0-9a-f]{16},){3}[0-9]{1,3},(?:QueuedList|QueuedReuse|QueuedNew|Ineligible|DrawLimit|Window|ListBusy|ListDisabled|ListFull|Duplicate|Shape|Overflow|RangeOwner|HeapOwner|ViewOwner|Device|PoolLimit|Reserved|CreateFailed|Range|MissingBuffer|ByteLimit|Slab),[0-9]{1,3},[0-4]\z'
    $lines=Read-PatrickEvidence52 'queue52' 'InputId,Mesh,Pixel,Model,Reason,Allocated,Pending' $pattern
    if (!$lines.Count -or $lines.Count -ne $attempts.Count) { return }
    $seen=@{}; $q=@{}
    foreach ($f in $lines) {
        $key=$f[0]; $a=$attempts[$key]
        if (!$a -or $seen.ContainsKey($key) -or $a[1] -cne $f[1] -or $a[2] -cne $f[2] -or
            [int]$f[3] -gt 512 -or [int]$f[5] -gt 192 -or ($f[4] -clike 'Queued*') -ne ($a[5] -ceq '1')) { return }
        $seen[$key]=$true
        # The attempts file has no clock. Only attach a manual window via a
        # timestamped reference. Unpaired attempts remain in the raw file.
        $s=$Validated51.Device[$key]
        if (!$s -or $s[3] -cne $f[1] -or $s[4] -cne $f[2]) { continue }
        foreach ($id in $Validated51.Windows.Keys) {
            $dt=[long]$s[0]-$Validated51.Windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $tag="$id/$($f[1])/$($f[4])"
            if (!$q.ContainsKey($tag)) {
                $q[$tag]=[pscustomobject][ordered]@{Segment=$id;Mesh=$f[1];Pixel=$f[2];Reason=$f[4]
                    Observed=0;BothInputs=0;Stored=0;Packets=0;ReferenceCenter=0;MaxAllocated=0;MaxPending=0}
            }
            $g=$q[$tag]; $g.Observed++
            $g.BothInputs+=[int]($a[4] -ceq '3'); $g.Stored+=[int]([int]$f[3] -gt 0)
            $g.Packets+=[int]$s[11]; $g.ReferenceCenter+=[int]$Validated51.Reference[$key]
            $g.MaxAllocated=[math]::Max($g.MaxAllocated,[int]$f[5])
            $g.MaxPending=[math]::Max($g.MaxPending,[int]$f[6])
        }
    }
    if ($q.Count) { $q.Values | Sort-Object Segment,Mesh,Reason | Export-Csv $dest.queue -NoTypeInformation }
}
Write-PatrickQueue52
if (!$Validated51.Receipts52.Count) { return }
$prefix='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[0-9a-f]{16},){3}(?:48|56|64),(?:[1-9][0-9]{0,2},){3}'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,Moving,Static,ExactMask,NearMask,MaxPpm,Geometry,Hits,Center,Queued,Skipped'
$lines=Read-PatrickEvidence52 'surface52' $header ($prefix+'[01],[01],[0-7],[0-7],[0-9]{1,8},(?:Front|Clipped|Fail),[0-9]{1,3},[01],[01],0\z')
if (!$lines.Count) { return }
$groups=@{}; $models=@{}; $epochs=@{}; $byKey=@{}; $scored=@{}
foreach ($f in $lines) {
    $k=$f[2]; $d=$Validated51.Receipts52[$k]
    if (!$d -or $scored.ContainsKey($k) -or $d[8] -cne 'Scored' -or $d[11] -cne '1') { return }
    for ($i=0;$i -le 7;$i++) { if ($f[$i] -cne $d[$i]) { return } }
    $scored[$k]=$f
    $fixed=[int]$f[10];$exact=[int]$f[11];$near=[int]$f[12];$hits=[int]$f[15];$center=[int]$f[16]
    $queued=[int]$f[17];$moving=[int]$f[9]
    if ($f[8] -cne $d[9] -or $f[9] -cne $d[10] -or ($near -band $exact) -ne $exact -or
        ($fixed -and $exact -eq 7) -ne ($d[14] -ceq '1') -or ($exact -eq 7 -and $f[13] -cne '0') -or
        ($f[5] -cne '64' -and $exact -ne 7) -or $hits -gt 577 -or ($center -and !$hits)) { return }
    $clip=if ($Validated51.Clip52) { $Validated51.Clip52[$k] }
    if ($d[12] -ceq '1' -and $d[18] -ceq '0') {
        if ($f[14] -cne 'Front' -or $f[15] -cne $d[17] -or $f[16] -cne $d[19]) { return }
    } elseif ($clip) {
        if ($f[14] -cne 'Clipped' -or $f[15] -cne $clip[13] -or $f[16] -cne $clip[15]) { return }
    } elseif ($f[14] -cne 'Fail' -or $hits) { return }
    $ok=$f[14] -cne 'Fail'
    # T62 also compares this exact surface pair offscreen when the original
    # geometry check fails or has no coverage. Preserve the strict population.
    $surface49=($f[3] -ceq 'f5267481806849cf' -and $f[4] -ceq '61d47169dce53a3b' -and $f[5] -ceq '64')
    $stress=!$ok
    $expanded=($stress -or (!$hits -and $d[20] -cne '1'))
    if ($queued -and (!$moving -or $Validated51.Mode -cne 'Diagnostic' -or ($expanded -and !$surface49))) { return }
    foreach ($id in $Validated51.Windows.Keys) {
        $dt=[long]$f[0]-$Validated51.Windows[$id].Start
        if ($dt -lt 0 -or $dt -ge 180000) { continue }
        $tag="$id/$($f[3])/$($f[4])"
        if (!$groups.ContainsKey($tag)) {
            $groups[$tag]=[pscustomobject][ordered]@{
                Segment=$id;Mode=$Validated51.Mode;Mesh=$f[3];Pixel=$f[4];Scored=0;Front=0;Clipped=0;Fail=0
                FixedBytes=0;ExactFields=0;NearFields=0;Near44=0;Near48=0;Near52=0;MaxPpm=0
                ExactDraws=0;WithinTolerance=0;WithHits=0;AtProbe=0;Queued=0;RasterPairs=0;NativeCovered=0
                NativeAgreed=0;NativeWithFields=0;NativeProbeWithFields=0;BothViewsWithFields=0
                StressPairs=0;RepeatModels=0;RepeatCropModels=0;Skipped=0;AuthorizesReplay=$false;SavedMs=$null
            }
        }
        $group=$groups[$tag];$state=$f[14];$group.$state++;$group.Scored++;$group.FixedBytes+=$fixed
        $group.MaxPpm=[math]::Max($group.MaxPpm,[int]$f[13])
        $group.ExactFields+=[int]($exact -eq 7);$group.NearFields+=[int]($near -eq 7)
        if ($f[5] -ceq '64') {
            $group.Near44+=($near -band 1);$group.Near48+=(($near -shr 1) -band 1);$group.Near52+=(($near -shr 2) -band 1)
        }
        $model="$tag/$($f[7])"
        if (!$models.ContainsKey($model)) {
            $models[$model]=[pscustomobject][ordered]@{
                Segment=$id;Mesh=$f[3];Pixel=$f[4];Model=$f[7];Scored=0;Moving=0;ExactDraws=0;WithinTolerance=0
                WithHits=0;AtProbe=0;Queued=0;RasterPairs=0;NativeCovered=0;NativeAgreed=0;NativeWithFields=0
                NativeProbeWithFields=0;BothViewsWithFields=0;Contradictions=0;Epochs=0;CropEpochs=0
                StressPairs=0;Repeated=$false;RepeatedCrop=$false;AuthorizesReplay=$false
            }
            $epochs[$model]=@{Pass=@{};Crop=@{}}
        }
        $m=$models[$model];$m.Scored++;$m.Moving+=$moving
        $pass=($ok -and $fixed -and $near -eq 7 -and $moving)
        if ($pass) { $epochs[$model].Pass[$f[1]]=$true }
        elseif ($moving) { $m.Contradictions++ }
        foreach ($o in $group,$m) {
            $o.Queued+=$queued
            if ($pass) {
                $o.WithinTolerance++; $o.AtProbe+=$center
                if ($exact -eq 7) { $o.ExactDraws++ }
                if ($hits) { $o.WithHits++ }
            }
        }
        $byKey["$id/$k"]=@{Group=$group;Model=$m;Epochs=$epochs[$model];Pass=$pass;Stress=$stress}
    }
}

# A queue acceptance cannot become a raster result until both views arrive.
# Invalid or partial raster data cannot clear a valid vertex comparison.
function Get-PatrickRasterPairs52 {
    $head='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Triangles,View,Reference,Generated,Lost,Added,FaceMismatch,DepthMismatch,Center,Skipped'
    $entries=Read-PatrickEvidence52 'raster52' $head ($prefix+'(?:Overview|NativeCrop),(?:[0-9]{1,5},){6}[01],0\z')
    if (!$entries.Count -or $entries.Count -gt 2560) { return }
    $seen=@{}
    foreach ($f in $entries) {
        $key=$f[2]; $r=$scored[$key]
        if (!$r -or $r[17] -cne '1') { return }
        for ($i=0;$i -le 8;$i++){ if ($f[$i] -cne $r[$i]) { return } }
        if (!$seen.ContainsKey($key)) { $seen[$key]=@{} }
        $pair=$seen[$key]
        if ($pair.ContainsKey($f[9])) { return }
        $refPixels=[int]$f[10];$genPixels=[int]$f[11];$lost=[int]$f[12];$added=[int]$f[13]
        $common=$refPixels-$lost
        if ($common -lt 0 -or $common -ne $genPixels-$added -or $refPixels+$added -gt 57600 -or
            [int]$f[14] -gt $common -or [int]$f[15] -gt $common -or
            ($f[16] -ceq '1' -and ($common -le [int]$f[14] -or $common -le [int]$f[15]))) { return }
        $pair[$f[9]]=$f
    }
    return $seen
}
$pairs=Get-PatrickRasterPairs52
$Validated51.Surface52=$scored
$views=@{}
if ($pairs) {
    # Downstream reports must require both views for each draw independently.
    $Validated51.Raster52=$pairs
    foreach ($k in $pairs.Keys) {
        $pair=$pairs[$k]
        if ($pair.Count -ne 2) { continue }
        foreach ($id in $Validated51.Windows.Keys) {
            $info=$byKey["$id/$k"]
            if (!$info) { continue }
            $m=$info.Model; $group=$info.Group
            $m.RasterPairs++; $group.RasterPairs++
            if ($info.Stress) { $m.StressPairs++; $group.StressPairs++ }
            $both=$true; $any=$false
            foreach ($name in 'Overview','NativeCrop') {
                $f=$pair[$name];$tag="$id/$($f[3])/$($f[4])/$name"
                if (!$views.ContainsKey($tag)) {
                    $views[$tag]=[pscustomobject][ordered]@{
                        Segment=$id;Mesh=$f[3];Pixel=$f[4];View=$name;Pairs=0;Empty=0;Covered=0;Agreed=0
                        StressPairs=0;StressCovered=0;StressAgreed=0;FieldAndRasterMatches=0
                        ReferencePixels=0L;GeneratedPixels=0L;Lost=0L;Added=0L
                        FaceMismatch=0L;DepthMismatch=0L;CenterAgreements=0;Skipped=0;AuthorizesReplay=$false
                        Scope='Private targets. NativeCrop uses the 1080p reference grid. Primitive masks and maximum depth before scene occlusion. No time savings.'
                    }
                }
                $v=$views[$tag]; $v.Pairs++
                $v.ReferencePixels+=[long]$f[10];$v.GeneratedPixels+=[long]$f[11]
                $v.Lost+=[long]$f[12];$v.Added+=[long]$f[13];$v.FaceMismatch+=[long]$f[14];$v.DepthMismatch+=[long]$f[15]
                $fail=([int]$f[12]+[int]$f[13]+[int]$f[14]+[int]$f[15] -gt 0)
                if ($info.Stress) {
                    $v.StressPairs++
                    if ($f[10] -cne '0' -or $f[11] -cne '0') {
                        $v.StressCovered++
                        if (!$fail) { $v.StressAgreed++ }
                    }
                    continue
                }
                $v.CenterAgreements+=[int]$f[16]
                if ($fail) { $both=$false }
                if ($f[10] -ceq '0' -and $f[11] -ceq '0') { $v.Empty++; continue }
                $v.Covered++; $any=$true
                if (!$fail) { $v.Agreed++; if ($info.Pass) { $v.FieldAndRasterMatches++ } }
                if ($name -cne 'NativeCrop') { continue }
                foreach ($o in $group,$m) {
                    $o.NativeCovered++
                    if (!$fail) {
                        $o.NativeAgreed++
                        if ($info.Pass) { $o.NativeWithFields++; $o.NativeProbeWithFields+=[int]$f[16] }
                    }
                }
                if (!$fail -and $info.Pass) { $info.Epochs.Crop[$f[1]]=$true }
            }
            if (!$both -and $info.Pass) { $m.Contradictions++ }
            if ($both -and $info.Pass -and $any -and $pair.NativeCrop[10] -ne '0' -and $pair.Overview[10] -ne '0') {
                $group.BothViewsWithFields++; $m.BothViewsWithFields++
            }
        }
    }
}
foreach ($tag in $models.Keys) {
    $m=$models[$tag]; $group=$groups[$tag.Substring(0,$tag.LastIndexOf('/'))]
    $m.Epochs=$epochs[$tag].Pass.Count;$m.CropEpochs=$epochs[$tag].Crop.Count
    $m.Repeated=($m.Epochs -ge 2 -and !$m.Contradictions)
    $m.RepeatedCrop=($m.Repeated -and $m.CropEpochs -ge 2 -and $m.Queued -eq $m.RasterPairs)
    if ($m.Repeated) { $group.RepeatModels++ }
    if ($m.RepeatedCrop) { $group.RepeatCropModels++ }
}
if ($views.Count) { $views.Values | Sort-Object Segment,Mesh,View | Export-Csv $dest.raster -NoTypeInformation }
if ($models.Count) { $models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath ($dest['surface-models']) -NoTypeInformation }
if ($groups.Count) {
    foreach ($g in $groups.Values) {
        $g | Add-Member -NotePropertyName MissingPairs -NotePropertyValue ($g.Queued-$g.RasterPairs)
        $g | Add-Member -NotePropertyName UnscoredFields -NotePropertyValue (@($Validated51.Receipts52.Values | Where-Object {
            $_[3] -ceq $g.Mesh -and !$scored.ContainsKey($_[2]) -and
                [long]$_[0] -ge $Validated51.Windows[$g.Segment].Start -and
                [long]$_[0] -lt ($Validated51.Windows[$g.Segment].Start+180000)
        }).Count)
        Write-Host "  Static mesh $($g.Mesh.Substring(0,4))    Within tolerance $($g.WithinTolerance)/$($g.Scored)    Exact attributes with geometry $($g.ExactDraws)"
        if ($g.Mode -eq 'Diagnostic') {
            Write-Host "    Private draws $($g.RasterPairs)/$($g.Queued)    Matched 1080p reference crops with fields $($g.NativeWithFields)    Matched at probe $($g.NativeProbeWithFields)"
        }
    }
    $groups.Values | Sort-Object Segment,Mesh | Export-Csv $dest.surface -NoTypeInformation
    Write-Host '  These are offscreen checks. The original geometry is still displayed.'
}
