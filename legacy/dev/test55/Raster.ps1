# Summarize only completed, fence-retired samples. The clocked pair cost
# covers the entire raster PSO. Never scale a sample into full-frame totals.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$dest=Join-Path $Output 'test55-raster.csv'
$health=Join-Path $Output 'test55-raster-health.csv'
foreach ($f in $dest,$health) { if ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '55' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic') { return }
$totals=Join-Path $Output 'probe-totals.csv'
if ([IO.File]::Exists($totals) -and [IO.FileInfo]::new($totals).Length -lt 1MB) {
    $row=@(Import-Csv -LiteralPath $totals)
    $v=[ordered]@{Scope='Session'}
    foreach ($key in 'requested','unidentified','limited','heap_failed','issued','retired','submitted','dropped',
        'ordinary_selected','mesh_selected','trial_selected','empty_primitives','no_pixel_calls','primitives','vertex_calls','pixel_calls') {
        if ($row.Count -ne 1 -or $row[0].("raster34_"+$key+"_total") -cnotmatch '^\d{1,18}$') { break }
        $v[$key]=[long]$row[0].("raster34_"+$key+"_total")
    }
    if ($v.Count -eq 17) {
        $v.CountsBalanced=($v.retired -eq ($v.ordinary_selected+$v.mesh_selected+$v.trial_selected))
        $v.HasRetiredSamples=($v.retired -gt 0)
        $v.DeliveryProblem=($v.dropped -gt 0 -or $v.submitted -ne $v.retired)
        [pscustomobject]$v | Export-Csv -LiteralPath $health -NoTypeInformation -Encoding UTF8
    }
}
$path=Join-Path $Output 'patrick-raster34.txt'
$receipt=Join-Path $Output 'test55-capture.csv'
if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 2MB -or ![IO.File]::Exists($receipt)) { return }
$valid=@{}
$costs=@{}
foreach ($r in (Import-Csv -LiteralPath $receipt)) {
    if ($r.Mode -ne 'Diagnostic' -or $r.ManualComplete -ne 'True' -or $r.BenchmarkEligible -ne 'True' -or
        $r.Status -ne 'Complete' -or $r.Segment -cnotmatch '^Manual\d+-([0-9]{1,20})$') { continue }
    $id=$Matches[1]
    if ($valid.ContainsKey($id)) { return }
    $valid[$id]=$r.Segment
    $file=Join-Path $Output "$($r.Segment)\asset-pair-costs.csv"
    if ([IO.File]::Exists($file) -and [IO.FileInfo]::new($file).Length -lt 4MB) {
        foreach ($item in (Import-Csv -LiteralPath $file)) {
            if ($item.TimingStatus -cne 'OK' -or $item.Stage -cne 'raster' -or
                $item.Mesh -cnotmatch '^[a-f0-9]{16}$' -or $item.Pixel -cnotmatch '^[a-f0-9]{16}$' -or
                $item.MeanMs -cnotmatch '^\d{1,6}(?:\.\d{1,10})?$') { continue }
            $k=$id+':'+$item.Mesh+':'+$item.Pixel
            if ($costs.ContainsKey($k)) { $costs[$k]=$null } else { $costs[$k]=$item.MeanMs }
        }
    }
}
$lines=[IO.File]::ReadAllLines($path)
if (!$valid.Count -or $lines.Count -lt 2 -or $lines.Count -gt 8193 -or
    $lines[0] -cne 'Segment,Epoch,Mesh,Pixel,Route,Indexed,Vertices,Primitives,VS,ClipIn,ClipOut,PS') { return }
$groups=@{}
$names='Ordinary','MeshDirect','MeshIndirect','ConditionalPair'
for ($i=1;$i -lt $lines.Length;$i++) {
    $line=$lines[$i]
    if ($line -cnotmatch '^[0-9]{1,20},[0-9]{1,18},[a-f0-9]{16},[a-f0-9]{16},[0-3],[01](?:,[0-9]{1,14}){6}$') { return }
    $f=$line.Split(',')
    if (!$valid.ContainsKey($f[0])) { continue }
    if (($f[2] -eq '0000000000000000') -ne ($f[4] -eq '0') -or $f[3] -eq '0000000000000000') { return }
    $pair=$f[0]+':'+$f[2]+':'+$f[3]
    $key=$pair+':'+$f[4]+':'+$f[5]
    if (!$groups.ContainsKey($key)) {
        $groups[$key]=[pscustomobject][ordered]@{
            Segment=$valid[$f[0]]; Mesh=$f[2]; Pixel=$f[3]; Route=$names[[int]$f[4]]
            IndexedPath=($f[5] -eq '1'); Samples=0; EmptyInput=0; NoPixelCallsWithInput=0
            Vertices=0L; Primitives=0L; VertexInvocations=0L; ClipInput=0L; ClipOutput=0L
            PixelInvocations=0L; PeakPixelInvocations=0L; PairRasterMsPerFrame=$costs[$pair]
        }
    }
    $g=$groups[$key]
    $g.Samples++
    if ([long]$f[7] -eq 0) { $g.EmptyInput++ } elseif ([long]$f[11] -eq 0) { $g.NoPixelCallsWithInput++ }
    $g.Vertices+=[long]$f[6]
    $g.Primitives+=[long]$f[7]
    $g.VertexInvocations+=[long]$f[8]
    $g.ClipInput+=[long]$f[9]
    $g.ClipOutput+=[long]$f[10]
    $g.PixelInvocations+=[long]$f[11]
    $g.PeakPixelInvocations=[math]::Max([long]$g.PeakPixelInvocations,[long]$f[11])
}
if ($groups.Count) {
    $groups.Values | Sort-Object PixelInvocations -Descending | Select-Object *,
        @{n='PixelCallsPerSample';e={[math]::Round($_.PixelInvocations/[double]$_.Samples,2)}},
        @{n='VertexCallsPerSample';e={[math]::Round($_.VertexInvocations/[double]$_.Samples,2)}},
        @{n='Scope';e={'Sample counts only. Pair timing includes all routes for that pair. Zero pixel calls can include depth-only work.'}} |
        Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
}
