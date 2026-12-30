# Compare fence-retired content in adjacent manual epochs. These samples
# cannot establish visibility, level of detail, or safe dispatch elision.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$dest=Join-Path $Output 'test41-samples.csv'
if ([IO.File]::Exists($dest)) { Remove-Item -LiteralPath $dest -Force }
$pageReport=Join-Path $Output 'test41-compute-pages.csv'
if ([IO.File]::Exists($pageReport)) { [IO.File]::Delete($pageReport) }
$status=Join-Path $Output 'test41-sample-health.csv'
if ([IO.File]::Exists($status)) { Remove-Item -LiteralPath $status -Force }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '41' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic') { return }
# If every read was declined, no sample file exists. Explain the absence
# using the aggregate channels without fabricating any observed inputs.
$totals=Join-Path $Output 'probe-totals.csv'
if ([IO.File]::Exists($totals) -and [IO.FileInfo]::new($totals).Length -lt 1MB) {
    $v=@(Import-Csv -LiteralPath $totals)
    $values=[ordered]@{Scope='Session'}
    foreach ($key in 'views','arguments','unavailable','limited','submitted','dropped') {
        if ($v.Count -ne 1 -or $v[0].("compute32_"+$key+"_total") -cnotmatch '^[0-9]{1,15}$') { break }
        $values[$key]=[long]$v[0].("compute32_"+$key+"_total")
    }
    if ($values.Count -eq 7) {
        $values.Scheduled=$values.views+$values.arguments
        $values.WorkerErrorOrDrop=($values.dropped -gt 0)
        $values.NoSubmissions=($values.submitted -eq 0)
        [pscustomobject]$values | Export-Csv -LiteralPath $status -NoTypeInformation -Encoding UTF8
    }
}
$input32=Join-Path $Output 'patrick-compute32.txt'
$receipt=Join-Path $Output 'test41-capture.csv'
if (![IO.File]::Exists($input32) -or [IO.FileInfo]::new($input32).Length -gt 1MB -or ![IO.File]::Exists($receipt)) { return }
$valid=@{}
foreach ($row in (Import-Csv -LiteralPath $receipt)) {
    if ($row.ManualComplete -eq 'True' -and $row.BenchmarkEligible -eq 'True' -and
        $row.Mode -eq 'Diagnostic' -and $row.Status -eq 'Complete' -and $row.Segment -cmatch '^Manual\d+-([0-9]{1,20})$') {
        if ($valid.ContainsKey($Matches[1])) { return }
        $valid[$Matches[1]]=$row.Segment
    }
}
$lines=[IO.File]::ReadAllLines($input32)
if ($lines.Length -lt 2 -or $lines.Length -gt 4097 -or
    $lines[0] -cne 'Segment,Epoch,Program,Kind,Slot,Dword,ViewBytes,Offset,SampleBytes,Adjacent,BindingChanged,BytesChanged,X,Y,Z') { return }
$groups=@{}
$regions=@{}
$seen=@{}
foreach ($line in $lines[1..($lines.Length-1)]) {
    if ($line -cnotmatch '^[0-9]{1,20},[0-9]{1,18},[a-f0-9]{16},(?:Argument|SRV),0,\d{1,3},\d{1,18},\d{1,18},\d{1,3},[01],[01],[01],\d{1,10},\d{1,10},\d{1,10}$') { return }
    $f=$line.Split(',')
    if (!$valid.ContainsKey($f[0])) { continue }
    $epoch=[long]$f[1]
    $argument=$f[3] -ceq 'Argument'
    $view=[long]$f[6]
    $at=[long]$f[7]
    $length=[int]$f[8]
    if ($epoch%64 -notin 11,12 -or $view%4 -or $at%4 -or $length -lt 4 -or
        $length -ne [math]::Min([long]256,$view) -or $at+$length -gt $view -or
        ($argument -and ($view -ne 12 -or $f[5] -ne '0')) -or
        (!$argument -and ($f[12..14] -ne '0').Count) -or
        ($f[9] -eq '0' -and ($f[10] -ne '0' -or $f[11] -ne '0'))) { return }
    $id=$f[0]+':'+($f[2..6] -join ':')
    $k=$id+':'+$at
    if ($seen.ContainsKey($k) -and $epoch -le $seen[$k]) { return }
    $paired=$epoch%64 -eq 12 -and $seen[$k] -eq ($epoch-1)
    # An intervening GPU observation can invalidate the device's cached predecessor.
    # Treat such a row as unpaired. Never invent a comparison from timing alone.
    if ($f[9] -eq '1' -and !$paired) { return }
    $paired=$paired -and ($f[9] -eq '1')
    $seen[$k]=$epoch
    if ($f[2] -ceq '39f0e9aeb156a61c' -and !$argument -and $f[5] -eq '400' -and $view -eq 655360) {
        if ($at%256) { return }
        if (!$regions.ContainsKey($id)) { $regions[$id]=@{Segment=$valid[$f[0]]; Pages=@{}; Pairs=@{}; Totals=@(0,0,0,0); Changed=@(0,0,0,0)} }
        $r=$regions[$id]
        $r.Pages[$at]=$true
        if ($paired) {
            $part=[int][math]::Floor($at/163840.0)
            if (!$r.Pairs.ContainsKey($epoch)) { $r.Pairs[$epoch]=@{} }
            if ($r.Pairs[$epoch].ContainsKey($part)) { return }
            $r.Pairs[$epoch][$part]=[int]$f[11]
            $r.Totals[$part]++
            $r.Changed[$part]+=[int]$f[11]
        }
    }
    if (!$groups.ContainsKey($id)) {
        $groups[$id]=[pscustomobject]@{
            Segment=$valid[$f[0]]; Program=$f[2]; Kind=$f[3]; Slot=0; Dword=$f[5]; ViewBytes=$view
            ObservedBytes=$length; WholeView=($length -eq $view); Windows=@{}; Observations=0
            AdjacentPairs=0; ChangedBindings=0; ChangedBytes=0; UnchangedBytes=0; SameBytesNewBinding=0
            Shapes=@{}; EmptyRecords=0; OversizeRecords=0
        }
    }
    $g=$groups[$id]
    $g.Observations++
    $g.Windows[$f[7]]=$true
    if ($paired) {
        $g.AdjacentPairs++
        $g.ChangedBindings+=[int]$f[10]
        if ($f[11] -eq '1') { $g.ChangedBytes++ }
        else { $g.UnchangedBytes++; $g.SameBytesNewBinding+=[int]$f[10] }
    }
    if ($argument) {
        if (@($f[12..14] | Where-Object { [long]$_ -gt 65535 }).Count) { $g.OversizeRecords++ }
        elseif ($f[12..14] -contains '0') { $g.EmptyRecords++ }
        else { $g.Shapes[($f[12..14] -join 'x')]=$true }
    }
}
$rows=@(foreach ($id in ($groups.Keys | Sort-Object)) {
    $g=$groups[$id]
    $g | Select-Object Segment,Program,Kind,Slot,Dword,ViewBytes,ObservedBytes,WholeView,
        @{n='DistinctOffsets';e={$_.Windows.Count}},Observations,AdjacentPairs,ChangedBindings,
        ChangedBytes,UnchangedBytes,SameBytesNewBinding,EmptyRecords,OversizeRecords,
        @{n='SourceShapes';e={$_.Shapes.Count}},@{n='Examples';e={($_.Shapes.Keys | Sort-Object | Select-Object -First 4) -join ' '}},
        @{n='Scope';e={if ($_.Kind -eq 'Argument') {'Before split or clamp'} else {'Sampled input only'}}}
})
if ($rows.Count) { $rows | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8 }
$pages=@(foreach ($id in ($regions.Keys | Sort-Object)) {
    $r=$regions[$id]
    $complete=0
    $same=0
    foreach ($pair in $r.Pairs.Values) {
        if ($pair.Count -ne 4) { continue }
        $complete++
        if ($pair.Values -notcontains 1) { $same++ }
    }
    [pscustomobject]@{
        Segment=$r.Segment; Program='39f0e9aeb156a61c'; ViewBytes=655360; PageBytes=256
        DistinctPages=$r.Pages.Count; AddressCoveragePct=[math]::Round(100.0*$r.Pages.Count/2560,4)
        CompletePairs=$complete; PartialPairs=$r.Pairs.Count-$complete; AllFourUnchanged=$same
        FirstQuarterPairs=$r.Totals[0]; FirstQuarterChanges=$r.Changed[0]
        SecondQuarterPairs=$r.Totals[1]; SecondQuarterChanges=$r.Changed[1]
        ThirdQuarterPairs=$r.Totals[2]; ThirdQuarterChanges=$r.Changed[2]
        FourthQuarterPairs=$r.Totals[3]; FourthQuarterChanges=$r.Changed[3]
        AuthorizesSkip=$false
        Scope='One 256-byte page per quarter per sampled epoch. Coverage accumulates across time. This never verifies the full view in one frame.'
    }
})
if ($pages.Count) { $pages | Export-Csv -LiteralPath $pageReport -NoTypeInformation -Encoding UTF8 }
