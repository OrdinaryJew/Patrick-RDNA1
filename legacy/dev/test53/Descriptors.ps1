# Diagnostic session only. The native history persists between manual windows.
# Static and full keys use the same draws. Never combine their denominators.
# Only the independent GPU receipts in Gates.ps1 can establish an early skip.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$dest=Join-Path $Output 'test53-descriptors.csv'
$pairsFile=Join-Path $Output 'test53-descriptor-pairs.csv'
$sitesFile=Join-Path $Output 'test53-descriptor-sites.csv'
foreach ($p in $dest,$pairsFile,$sitesFile) { [IO.File]::Delete($p) }
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile) -or [IO.FileInfo]::new($profile).Length -gt 64KB) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '53' -or $meta.CaptureMode -cne 'Diagnostic' -or
    $meta.ProfileGpu -ne 'True' -or $meta.Rendering53 -cne 'Candidate') { return }

$raw=Join-Path $Output 'patrick-descriptors39.txt'
$sites=Join-Path $Output 'patrick-descriptor-sites39.txt'
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Slot1Declared,Slot1Resolved,CpuViews,GpuViews,MissingViews,OtherTables,RootViews,DynamicPicks,ConstantsKnown,OtherRisk,StaticInputs,AllInputs,StaticPrediction,FullPrediction'
$siteHeader='InputId,Dword,Origin,Bytes,Status,SourceChange'
$predictions='Incomplete','First','SameEpoch','Exact','FreshPositions','ChangedAttributes','ChangedShape','Limited'
$heldOut='Exact','FreshPositions','ChangedAttributes','ChangedShape'
$target='45f081396c2c59ba'
$seen=@{}
$pairs=@{}
$lanes=@{}
function New-Count39 {
    $r=[ordered]@{ Samples=0; OtherRisk=0; MissingViews=0; CpuViews=0; PairedGpuViews=0
        OtherTablesPresent=0; RootViewsPresent=0; DynamicPicksPresent=0; UnknownConstants=0 }
    foreach ($label in 'Static','Full') {
        foreach ($value in $predictions) { $r[$label+$value]=0 }
        $r[$label+'Compared']=0
    }
    return $r
}
$all=New-Count39

function Read-Descriptor39 {
    foreach ($path in $raw,$sites) {
        $info=[IO.FileInfo]::new($path)
        if (!$info.Exists) { return 'Missing' }
        if (!$info.Length -or $info.Length -gt 48MB) { return 'Invalid size' }
        $stream=[IO.File]::OpenRead($path)
        try {
            $stream.Position=$stream.Length-1
            if ($stream.ReadByte() -ne 10) { return 'Truncated' }
        } finally { $stream.Dispose() }
    }
    $detail=[IO.File]::OpenText($sites)
    try {
        if ($detail.ReadLine() -cne $siteHeader) { return 'Malformed' }
        $first=$true
        $reader39=[IO.File]::OpenText($raw)
        try {
            while ($null -ne ($line=$reader39.ReadLine())) {
                if ($first) {
                    if ($line -cne $header) { return 'Malformed' }
                    $first=$false
                    continue
                }
                if ($seen.Count -ge 16384 -or $line.Length -gt 320 -or
                    $line -cnotmatch '\A[1-9][0-9]{12},[0-9]{1,20},(?:[0-9a-f]{16},){3}(?:[0-9]{1,8},){9}(?:[01],){4}[A-Za-z]+,[A-Za-z]+\z') { return 'Malformed' }
                $f=$line.Split(',')
                $key=$f[2]
                if ($key -eq '0000000000000000' -or $seen.ContainsKey($key)) { return 'Duplicate or invalid input' }
                $seen[$key]=$true
                $mesh=$f[3]; $pixel=$f[4]; $stride=[int]$f[5]
                $declared=[int]$f[6]; $mapped=[int]$f[7]; $cpu=[int]$f[8]; $gpu=[int]$f[9]; $missing=[int]$f[10]
                if ($stride -lt 20 -or $stride -gt 248 -or $stride%4 -or !$declared -or
                    $mapped -gt $declared -or ($cpu+$gpu) -gt $mapped -or ($cpu+$gpu+$missing) -ne $declared -or
                    ($f[15] -eq '0' -and ($missing -or [int]$f[11] -or [int]$f[12] -or $f[14] -eq '0')) -or
                    $f[18] -cnotin $predictions -or $f[19] -cnotin $predictions) { return 'Inconsistent totals' }

                # The native writer emits each sample's sorted sites in the same
                # order as the summary. Detect shifted, repeated and missing joins.
                $last=-1L; $gotCpu=0; $gotGpu=0; $resolved=0; $selected=0; $available=0
                $family="$mesh,$pixel,$stride"
                for ($i=0;$i -lt [math]::Min(32,$declared);$i++) {
                    $row=$detail.ReadLine()
                    if ($null -eq $row -or $row -cnotmatch '\A([0-9a-f]{16}),([0-9]{1,10}),(Declared|Indexed|Half),([0-9]{1,20}),(Unresolved|Unobserved|CpuSnapshot|PairedGpu),(Unknown|First|Same|DifferentSource|Resized|ChangedInPlace|Relocated|Rebound)\z') { return 'Malformed site' }
                    $site=[long]$Matches[2]; $origin=$Matches[3]; $bytes=$Matches[4]; $status=$Matches[5]; $change=$Matches[6]
                    if ($Matches[1] -cne $key -or $site -le $last -or $site -gt 4294967295L -or $site%8) { return 'Unmatched site' }
                    $last=$site
                    $sampled=$status -in 'CpuSnapshot','PairedGpu'
                    if (($status -eq 'Unresolved') -ne ($bytes -eq '0') -or (!$sampled -and $change -ne 'Unknown') -or
                        ($sampled -and [decimal]$bytes -gt 65536)) { return 'Invalid site status' }
                    if ($status -ne 'Unresolved') { $resolved++ }
                    if ($status -eq 'CpuSnapshot') { $gotCpu++ }
                    if ($status -eq 'PairedGpu') { $gotGpu++ }
                    $use=if ($mesh -ceq $target) { $site -in 16,40 } else { $site -ne 32 }
                    if ($use) { $selected++; if ($sampled) { $available++ } }
                    $k="$family,$site,$origin"
                    if (!$lanes.ContainsKey($k)) {
                        # Bound site aggregation separately from the native row cap.
                        if ($lanes.Count -ge 65536) { return 'Detail cap' }
                        $lanes[$k]=[ordered]@{ Mesh=$mesh; Pixel=$pixel; Stride=$stride; Dword=$site; Origin=$origin
                            StaticMember=$use; Views=0; Unresolved=0; Unobserved=0; CpuSnapshot=0; PairedGpu=0
                            Unknown=0; First=0; Same=0; DifferentSource=0; Resized=0; ChangedInPlace=0; Relocated=0; Rebound=0 }
                    }
                    $lane=$lanes[$k]
                    $lane.Views++; $lane[$status]++; $lane[$change]++
                }
                $subset=$declared -le 32 -and $selected -gt 0 -and $selected -eq $available -and ($mesh -cne $target -or $selected -eq 2)
                $full=$declared -le 32 -and !$missing -and $f[14] -eq '1'
                if ($resolved -ne $mapped -or $gotCpu -ne $cpu -or $gotGpu -ne $gpu -or
                    $subset -ne ($f[16] -eq '1') -or $subset -ne ($f[18] -cne 'Incomplete') -or
                    $full -ne ($f[17] -eq '1') -or $full -ne ($f[19] -cne 'Incomplete')) { return 'Inconsistent inputs' }

                if (!$pairs.ContainsKey($family)) { $pairs[$family]=New-Count39 }
                foreach ($r in @($all,$pairs[$family])) {
                    $r.Samples++; $r.OtherRisk+=[int]$f[15]; $r.MissingViews+=$missing
                    $r.CpuViews+=$cpu; $r.PairedGpuViews+=$gpu
                    if ([int]$f[11]) { $r.OtherTablesPresent++ }
                    if ([int]$f[12]) { $r.RootViewsPresent++ }
                    if ([int]$f[13]) { $r.DynamicPicksPresent++ }
                    if ($f[14] -eq '0') { $r.UnknownConstants++ }
                    $r['Static'+$f[18]]++; $r['Full'+$f[19]]++
                    if ($f[18] -cin $heldOut) { $r.StaticCompared++ }
                    if ($f[19] -cin $heldOut) { $r.FullCompared++ }
                }
            }
        } finally { $reader39.Dispose() }
        if ($first -or !$detail.EndOfStream) { return 'Unmatched site' }
        if (!$seen.Count) { return 'No samples' }
        if ($seen.Count -eq 16384) { return 'Capped' }
        return 'Observed'
    } finally { $detail.Dispose() }
}

function Complete-Counts39($Bins) {
    foreach ($label in 'Static','Full') {
        $n=$Bins[$label+'Compared']
        $Bins[$label+'ExactPct']=if ($n) { [math]::Round(100.0*$Bins[$label+'Exact']/$n,2) }
        $Bins[$label+'SameShape']=($n-$Bins[$label+'ChangedShape'])
        $Bins[$label+'StableAttributes']=($Bins[$label+'Exact']+$Bins[$label+'FreshPositions'])
    }
}

$status39=Read-Descriptor39
$result=[ordered]@{ Scope='Diagnostic session'; PredictorStatus=$status39; PredictorAdmitsDraws=$false
    RoadIdentityVerified=$false; GateEvidence='Unavailable'; SessionSealedInputs=$null
    SessionQualifiedKeys=$null; SessionStoredSkipObserved=$null; SessionVertexSkipObserved=$null }
# Show the session gate as separate context. Never attach a session skip to
# a predictor sample, count overlapping audits twice, or infer road identity.
$gateFile=Join-Path $Output 'test53-gates.csv'
if ([IO.File]::Exists($gateFile) -and [IO.FileInfo]::new($gateFile).Length -le 1MB) {
    $gate=@(Import-Csv -LiteralPath $gateFile | Where-Object { $_.Segment -ceq 'Session' -and
        $_.Arm -ceq 'Candidate' -and $_.Capture -ceq 'Diagnostic' })
    if ($gate.Count -eq 1) {
        $g=$gate[0]
        if ($g.Evidence -cin 'Stored skip','Stored audit only','Direct vertex only','No confirmed skip','Missing admission proof',
            'No receipts','Audit conflict','Malformed','Unexpected arm') { $result.GateEvidence=$g.Evidence }
        if ($g.Evidence -cin 'Stored skip','Stored audit only','Direct vertex only','No confirmed skip') {
            $result.SessionSealedInputs=$g.SealedInputs
            $result.SessionQualifiedKeys=$g.QualifiedKeys
            $result.SessionStoredSkipObserved=$g.StoredSkipObserved
            $result.SessionVertexSkipObserved=$g.DirectVertexObserved
        }
    }
}
if ($status39 -in 'Observed','Capped') {
    Complete-Counts39 $all
    foreach ($key in $all.Keys) { $result[$key]=$all[$key] }
    $rows=foreach ($family in $pairs.Keys) {
        $mesh,$pixel,$stride=$family.Split(',')
        $v=$pairs[$family]
        Complete-Counts39 $v
        $sourceKey=if ($mesh -ceq $target) { 'Slot 1 dwords 16 and 40' } else { 'Slot 1 except dword 32' }
        $finding=if ($v.StaticChangedShape -or $v.StaticChangedAttributes) { 'Subset contradicted' }
            elseif (!$v.StaticCompared) { 'No later epoch comparison' }
            elseif ($v.StaticFreshPositions) { 'Check live transform dependencies' }
            else { 'Check remaining input dependencies' }
        $row=[ordered]@{ Mesh=$mesh; Pixel=$pixel; Stride=$stride; StaticKey=$sourceKey; Finding=$finding }
        foreach ($key in $v.Keys) { $row[$key]=$v[$key] }
        [pscustomobject]$row
    }
    $rows | Sort-Object -Property StaticStableAttributes,StaticCompared -Descending |
        Export-Csv -LiteralPath $pairsFile -NoTypeInformation -Encoding UTF8
    $lanes.Values | ForEach-Object { [pscustomobject]$_ } |
        Export-Csv -LiteralPath $sitesFile -NoTypeInformation -Encoding UTF8
    Write-Host "  Geometry predictions across epochs    Exact $($all.StaticExact) of $($all.StaticCompared)    Positions changed only $($all.StaticFreshPositions)"
    Write-Host "  Independent GPU evidence for the session    $($result.GateEvidence)"
}
[pscustomobject]$result | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
