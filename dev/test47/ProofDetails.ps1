# Summarize the same single-group observations as the private archive.
# Classifications compare verified outputs after dispatch, never game inputs.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$details=Join-Path $Output 'test47-proof-details.csv'
$pairs=Join-Path $Output 'test47-proof-pairs.csv'
foreach ($f in $details,$pairs) { if ([IO.File]::Exists($f)) { [IO.File]::Delete($f) } }
function Read-Proof36([string]$Name) {
    $f=Join-Path $Output $Name
    if ([IO.File]::Exists($f) -and [IO.FileInfo]::new($f).Length -lt 1MB) { Import-Csv -LiteralPath $f }
}
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile)) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '47' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic') { return }
$r=@(Read-Proof36 'probe-totals.csv')
$proof=@(Read-Proof36 'test47-asset-proof.csv')
if ($r.Count -ne 1 -or $proof.Count -ne 1 -or $proof[0].ReplacedGameDraws -ne 'False') { return }
$p=$proof[0]
$v=@{}
foreach ($k in 'single','wide','payload','unkeyed','accepted','topology','position_only','attributes_only',
    'both_changed','static_attribute_bytes','empty_attributes','compare_limited','device_bytes','upload_bytes') {
    $prefix=if ($k -in 'device_bytes','upload_bytes') { 'bank36_' } else { 'proof36_' }
    $value=$r[0].($prefix+$k+'_total')
    if ($value -cnotmatch '\A[0-9]{1,12}\z') { return }
    $v[$k]=[long]$value
}
# AssetProof validates the private draw. Require this exact receipt, including
# the distinction between a bank check and a match from the current scene.
$names=@{loaded='PriorRecords';captured='NewRecords';match='PriorByteMatches';submitted='Submitted'
    confirmed='Confirmed';exact_confirmed='MatchedDepthDraws';repeated='RepeatedThisLaunch';limited='Limited'
    invalid='Invalid';io_fail='StorageFailures';gpu_fail='GPUFailures'}
foreach ($k in $names.Keys) {
    $value=$r[0].('proof35_'+$k+'_total')
    if ($value -cnotmatch '\A[0-9]{1,12}\z' -or $p.($names[$k]) -cne $value) { return }
    $v[$k]=[long]$value
}
$classified=$v.match+$v.position_only+$v.attributes_only+$v.both_changed+$v.empty_attributes+$v.compare_limited
$accounted=$v.captured+$v.match+$v.repeated+$v.limited
if ($v.single -gt 32768 -or $v.single -ne $v.wide+$v.payload+$v.accepted -or
    $v.unkeyed -gt $v.single -or $classified -ne $v.topology -or $v.topology -gt $v.accepted -or
    (!$v.loaded -and $v.topology) -or $accounted -gt $v.accepted -or (!$v.io_fail -and $accounted -ne $v.accepted) -or
    $v.static_attribute_bytes -lt 4*$v.position_only -or $v.static_attribute_bytes -gt 30720*$v.position_only) {
    Write-Warning 'Incomplete geometry counters. No split comparison.'; return
}
$bank=if ($v.device_bytes -and $v.upload_bytes) { 'Multiple placements' }
    elseif ($v.device_bytes) { 'Device local' } elseif ($v.upload_bytes) { 'Upload' } else { 'Unobserved' }

function Write-ProofPairs36 {
    $captures=@(Read-Proof36 'test47-capture.csv')
    if (!$captures.Count) { return 'Capture unavailable' }
    foreach ($cap in $captures) {
        if ($cap.Mode -cne 'Diagnostic' -or $cap.Status -cne 'Complete' -or $cap.BenchmarkEligible -ne 'True' -or
            $cap.ManualComplete -ne 'True' -or $cap.Segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,20}\z') {
            return 'Incomplete capture'
        }
    }
    if ($v.invalid -or $v.io_fail) { return 'Archive unavailable' }
    if (!$v.single) { return 'No verified single groups' }
    if ($v.single -gt 16384) { return 'Pair log capped' }
    $path=Join-Path $Output 'patrick-proof36.txt'
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return 'Log unavailable' }
    $lines=[IO.File]::ReadAllLines($path)
    # An asynchronous worker can finish a few more observations after the
    # last native counter snapshot. Use only an exactly reconciled prefix.
    if ($lines.Count -lt 1+$v.single -or $lines.Count -gt 16385 -or
        $lines[0] -cne 'UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes') {
        return 'Incomplete log'
    }
    # Timing is optional context for the whole material pair on a single
    # complete drive. Never multiply an observation count by the pair cost.
    $costs=@{}
    if ($captures.Count -eq 1) {
        foreach ($item in (Read-Proof36 ($captures[0].Segment+'\asset-pair-costs.csv'))) {
            if ($item.TimingStatus -cne 'OK' -or $item.Stage -cne 'raster' -or
                $item.MeanMs -cnotmatch '\A[0-9]{1,6}(?:\.[0-9]{1,10})?\z') { continue }
            $pair=$item.Mesh+'-'+$item.Pixel
            if ($costs.ContainsKey($pair)) { $costs[$pair]=$null } else { $costs[$pair]=$item.MeanMs }
        }
    }
    $counts=@{Wide=0;Payload=0;NewShape=0;Exact=0;PositionChanged=0;AttributesChanged=0;BothChanged=0;EmptyAttributes=0;MixedPrior=0}
    $matched=0L; $unkeyed=0; $groups=@{}
    for ($i=1;$i -le $v.single;$i++) {
        $line=$lines[$i]
        if ($line -cnotmatch '\A[0-9]{1,20},[0-9]{1,20},[a-f0-9]{16},[a-f0-9]{16},[01],[a-f0-9]{16},[01],[0-9]{1,5},[0-9]{1,3},[0-9]{1,3},[0-9]{1,6},(Wide|Payload|NewShape|Exact|PositionChanged|AttributesChanged|BothChanged|EmptyAttributes|MixedPrior),[0-9]{1,6}\z') {
            return 'Invalid log'
        }
        $f=$line.Split(',')
        $stride=[int]$f[7]; $faces=[int]$f[8]; $vertices=[int]$f[9]; $attr=[int]$f[10]; $kind=$f[11]; $bytes=[int]$f[12]
        if ($stride -lt 16 -or $stride%4 -or $faces -lt 1 -or $faces -gt 128 -or $vertices -lt 1 -or
            $vertices -gt 128 -or $vertices -gt 3*$faces -or $attr -ne $vertices*($stride-16) -or
            (($kind -eq 'Wide') -ne ($stride -gt 256)) -or ($kind -eq 'EmptyAttributes' -and $attr) -or
            ($kind -eq 'PositionChanged' -and (!$bytes -or $bytes -ne $attr)) -or ($kind -ne 'PositionChanged' -and $bytes)) {
            return 'Invalid attribute accounting'
        }
        $counts[$kind]++; $matched+=$bytes
        $pair=$f[2]+'-'+$f[3]
        if (!$groups.ContainsKey($pair)) {
            $groups[$pair]=[ordered]@{Mesh=$f[2];Pixel=$f[3];Samples=0;Direct=0;Unkeyed=0
                Exact=0;PositionChanged=0;AttributesChanged=0;BothChanged=0;EmptyAttributes=0;MixedPrior=0
                Wide=0;Payload=0;NewShape=0;MatchedAttributeBytes=0L;ManualPairRasterMs=$costs[$pair]
                AuthorizesBypass=$false;Scope='Session samples. Optional timing covers all raster work for this pair on one manual drive.'}
        }
        $g=$groups[$pair]
        $g.Samples++; $g.Direct+=[int]$f[4]; $g[$kind]++; $g.MatchedAttributeBytes+=$bytes
        if ($f[6] -eq '0') { $unkeyed++; $g.Unkeyed++ }
    }
    if ($matched -ne $v.static_attribute_bytes -or $unkeyed -ne $v.unkeyed -or $counts.Exact -ne $v.match -or
        $counts.Wide -ne $v.wide -or $counts.Payload -ne $v.payload -or $counts.PositionChanged -ne $v.position_only -or
        $counts.AttributesChanged -ne $v.attributes_only -or $counts.BothChanged -ne $v.both_changed -or
        $counts.EmptyAttributes -ne $v.empty_attributes -or $counts.MixedPrior -ne $v.compare_limited) {
        return 'Log disagrees with counters'
    }
    $groups.Values | ForEach-Object { [pscustomobject]$_ } | Sort-Object MatchedAttributeBytes,PositionChanged,Samples -Descending |
        Export-Csv -LiteralPath $pairs -NoTypeInformation -Encoding UTF8
    if ($lines.Count -gt 1+$v.single) { return 'Matched snapshot prefix' }
    return 'Complete session'
}
$state=Write-ProofPairs36
[pscustomobject][ordered]@{
    Scope='Diagnostic session';PairEvidence=$state;BankPlacement=$bank;DeviceBankBytes=$v.device_bytes;UploadBankBytes=$v.upload_bytes
    PriorRecords=$v.loaded;NewRecords=$v.captured;PriorByteMatches=$v.match;ArchiveCheckDraws=$v.confirmed-$v.exact_confirmed
    MatchedDepthDraws=$v.exact_confirmed;SingleGroups=$v.single;Unkeyed=$v.unkeyed;Wide=$v.wide;Payload=$v.payload
    Accepted=$v.accepted;TopologyMatches=$v.topology;PositionChanged=$v.position_only;AttributesChanged=$v.attributes_only
    BothChanged=$v.both_changed;EmptyAttributes=$v.empty_attributes;MixedPrior=$v.compare_limited
    MatchedAttributeBytes=$v.static_attribute_bytes;AuthorizesBypass=$false
    Interpretation='Verified output comparisons after live mesh work. Count matching attribute bytes only where position changed.'
} | Export-Csv -LiteralPath $details -NoTypeInformation -Encoding UTF8
Write-Host "Patrick Assets    R16 bank $bank    Prior topology $($v.topology)    Position changed only $($v.position_only)    $state"
