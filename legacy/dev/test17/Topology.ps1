# A sample covers ONE rotating meshlet in a selected direct draw.
# Empty matches include untouched zeros. Never call them live reuse.
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { throw 'Expected Test 17 through 62 topology counters.' }
$keys='draws','groups','empty_built','empty_hit','live_built','live_hit'
$rows=foreach ($folder in (Get-ChildItem -LiteralPath $Output -Directory)) {
    $timeline=Join-Path $folder.FullName 'bottleneck-windows.csv'
    if (!(Test-Path -LiteralPath $timeline -PathType Leaf)) { continue }
    $totals=@{}
    foreach ($key in $keys) { $totals[$key]=0L }
    $used=0
    $available=0
    foreach ($w in (Import-Csv -LiteralPath $timeline)) {
        $available++
        if ($w.Complete -ne 'True' -or [long]$w.native_present_ok_delta -le 0) { continue }
        $valid=$true
        foreach ($key in $keys) {
            if ($w.("topo17_"+$key+"_delta") -notmatch '^\d+$') { $valid=$false; break }
        }
        if (!$valid) { continue }
        foreach ($key in $keys) { $totals[$key]+=[long]$w.("topo17_"+$key+"_delta") }
        $used++
    }
    $live=$totals.live_built+$totals.live_hit
    $empty=$totals.empty_built+$totals.empty_hit
    $hits=$totals.live_hit+$totals.empty_hit
    $n=$live+$empty
    $instrumented=$meta.ProfileGpu -eq 'True'
    $sampled=$instrumented -and $used -and $n -gt 0
    [pscustomobject]@{
        Segment=$folder.Name; CompleteWindows=$used; AvailableWindows=$available
        Status=if (!$used) { 'Missing counters' } elseif (!$totals.draws) { 'Inactive or ineligible' }
            elseif (!$instrumented) { 'Clean - readback disabled' } elseif (!$n) { 'No retired samples' }
            elseif ($used -ne $available) { 'Partial window coverage' } else { 'Sampled' }
        DirectDraws=if ($used) { $totals.draws } else { $null }
        DirectGroups=if ($used) { $totals.groups } else { $null }
        LiveBlocks=if ($sampled) { $live } else { $null }
        LiveMatches=if ($sampled) { $totals.live_hit } else { $null }
        LiveReusePct=if ($sampled -and $live) { [math]::Round(100.0*$totals.live_hit/$live,3) } else { $null }
        EmptyBlocks=if ($sampled) { $empty } else { $null }
        EmptyMatches=if ($sampled) { $totals.empty_hit } else { $null }
        MatchPct=if ($sampled) { [math]::Round(100.0*$hits/$n,3) } else { $null }
        # A hit reads 12 bytes. A miss reads 12 and writes 36, versus 24
        # bytes of baseline stores. No assumption about L2 or bus traffic.
        LogicalIndexAndKeyBytesAvoidedPerSample=if ($sampled) { [math]::Round((36.0*$hits/$n)-24.0,3) } else { $null }
    }
}
if ($rows) { $rows | Export-Csv "$Output\test$($meta.Generation)-topology.csv" -NoTypeInformation }
