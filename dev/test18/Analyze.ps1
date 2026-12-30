[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { throw 'Expected a Test 18 through 62 recording.' }

& "$PSScriptRoot\..\test17\Analyze.ps1" -Output $Output
& "$PSScriptRoot\Insights.ps1" -Output $Output

# Clean deliberately skips source inspection. Never turn absent evidence into
# zero-cost work, and never count a recurring binding as a static object.
$file=Join-Path $Output "test$($meta.Generation)-dependencies.csv"
if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file -Force }
if ($meta.ProfileGpu -ne 'True') { return }
$fields=@('geo16_direct','geo16_indirect','geo16_unknown_version','geo16_direct_bytes')
$fields+=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation $meta.Generation | Where-Object { $_ -like 'assets18_*' })
$results=foreach ($part in (Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*')) {
    if ($part.Name -notmatch '^Manual\d+-\d+$') { continue }
    $timeline=Join-Path $part.FullName 'bottleneck-windows.csv'
    $sum=@{}
    foreach ($key in $fields) { $sum[$key]=0L }
    $seen=0; $used=0; $frames=0L
    if (Test-Path -LiteralPath $timeline -PathType Leaf) {
        foreach ($w in (Import-Csv -LiteralPath $timeline)) {
            $seen++
            if ($w.Complete -ne 'True' -or $w.native_present_ok_delta -notmatch '^[1-9]\d*$') { continue }
            $valid=$true
            foreach ($key in $fields) {
                if ($w.($key+'_delta') -notmatch '^\d+$') { $valid=$false; break }
            }
            if (!$valid -or [long]$w.assets18_stable_direct_delta -gt [long]$w.geo16_direct_delta -or
                [long]$w.assets18_stable_indirect_delta -gt [long]$w.geo16_indirect_delta -or
                [long]$w.assets18_repeat_bytes_delta -gt [long]$w.geo16_direct_bytes_delta) { continue }
            foreach ($key in $fields) { $sum[$key]+=[long]$w.($key+'_delta') }
            $frames+=[long]$w.native_present_ok_delta
            $used++
        }
    }
    $draws=$sum.geo16_direct+$sum.geo16_indirect
    $validations=$sum.assets18_reader_reuse+$sum.assets18_reader_checks
    $row=[ordered]@{
        Segment=$part.Name; Mode=$meta.CaptureMode; WindowsUsed=$used; WindowsSeen=$seen
        Status=if (!$used) { 'No qualifying windows' } elseif (!$draws) { 'No draw samples' }
            elseif ($used -lt $seen) { 'Partial coverage' } else { 'Observed' }
        Presents=$(if ($used) { $frames })
        RecurringDirectPct=$(if ($sum.geo16_direct) { [math]::Round(100.0*$sum.assets18_stable_direct/$sum.geo16_direct,3) })
        RecurringIndirectPct=$(if ($sum.geo16_indirect) { [math]::Round(100.0*$sum.assets18_stable_indirect/$sum.geo16_indirect,3) })
        RecurringDirectMiBPerPresent=$(if ($frames -and $sum.geo16_direct) { [math]::Round($sum.assets18_repeat_bytes/1MB/$frames,4) })
        UnknownWriteVersionPct=$(if ($draws) { [math]::Round(100.0*$sum.geo16_unknown_version/$draws,3) })
        ReaderReusePct=$(if ($validations) { [math]::Round(100.0*$sum.assets18_reader_reuse/$validations,3) })
    }
    foreach ($key in $fields) { $row[$key]=if ($used) { $sum[$key] } }
    [pscustomobject]$row
}
if ($results) { $results | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding UTF8 }
