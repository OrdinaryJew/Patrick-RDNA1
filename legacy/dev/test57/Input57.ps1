# Audit the frozen pass/constants filter against the same preselected models
# as Anchor56. Never treat retired view agreement as pre-draw verification.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[switch]$PassThru57,[hashtable]$Validated57)
if ($null -ne $Validated57) { $Validated57.Remove('Audit') }
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$summary=Join-Path $Output 'test57-input-audit.csv'
$detail=Join-Path $Output 'test57-input-models.csv'
foreach ($file in $summary,$detail) { Assert-PlainPath $file; if (!$PassThru57) { [IO.File]::Delete($file) } }
$raw=Join-Path $Output 'patrick-input57.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 2MB) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Frozen,HeapTraversal,Promotions,WritesOrReplacement,TableRisk,OtherUserData,PlanRisk,ResidualRisk,Root3,Piece16,Hint,Constants,PassKnown,Prior,PassMatches,PriorConstants,ConstantsMatch,Filter,PassConfirmed,Pose,ObjectScheduled,ObjectRead,ObjectAgrees,SeedPose,BasisChanged,OriginChanged,RowTrial,RowPass,ColumnTrial,ColumnPass,Skipped'
$fields=$header.Split(',')
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?!0000000000000000,)(?:[0-9a-f]{16},){3}(?:24|48),(?:[01],){30}0\z'
$pairs=@{'e2bfb4680f41ceec/3c62430c3db42328'='24';'674baed2c9ef9873/86077023d6c1ec62'='48'}
$records=@{}
$bytes=[IO.File]::ReadAllBytes($raw)
if (!$bytes.Length -or $bytes[-1] -ne 10) { return }
$lines=[IO.File]::ReadAllLines($raw)
if ($lines.Count -gt 4097 -or $lines[0] -cne $header) { return }
for ($i=1;$i -lt $lines.Count;$i++) {
    if ($lines[$i].Length -gt 200 -or $lines[$i] -cnotmatch $pattern) { return }
    $f=$lines[$i].Split(',')
    $key=$f[3]+'/'+$f[4]
    if ($pairs[$key] -cne $f[5] -or [decimal]$f[1] -gt [decimal][uint64]::MaxValue -or
        $records.ContainsKey($f[2]) -or
        ($f[6] -eq '0' -and ($f[7,8,9,10,11,12,16,17,18,19,24] -join '') -match '1') -or
        ($f[12] -eq '0' -and ($f[7..11] -join '') -match '1') -or
        ($f[16] -eq '1' -and ($f[14,15] -join '') -ne '11') -or
        ($f[19] -eq '0' -and ($f[20,21,22,29] -join '') -match '1') -or
        ($f[18] -eq '0' -and ($f[20,24] -join '') -match '1') -or
        ($f[22] -eq '1' -and ($f[17,21] -join '') -ne '11') -or
        (($f[23] -eq '1') -ne (($f[19,20,22] -join '') -eq '111')) -or
        ($f[27] -eq '1' -and $f[26] -ne '1') -or
        ($f[28] -eq '1' -and ($f[25,27] -join '') -ne '11') -or
        (($f[30,31] -join '') -match '1' -and ($f[25,29] -join '') -ne '11') -or
        (($f[32,34] -join '') -match '1' -and $f[30] -ne '1') -or
        ($f[33] -eq '1' -and $f[32] -ne '1') -or ($f[35] -eq '1' -and $f[34] -ne '1')) { return }
    $records[$f[2]]=$f
}
if (!$records.Count) { return }
# This path independently validates both endpoints, proof and motion files,
# descriptor identity, unique manual windows and the geometry counters.
if ($null -eq $Validated57) { $evidence=& "$PSScriptRoot\Anchor56.ps1" -Output $Output -PassThru57 }
elseif ($Validated57.Output -ceq $Output) { $evidence=$Validated57.Anchor }
else { return }
if (!$evidence.Bound.Count) { return }
$counters=@('Anchors','Missing','Joined','OtherRisk','MissingSlot','OtherTables')+$fields[6..35]+@(
    'ObjectMismatch','Linked','MissingSeed','PairRisk','FilteredLinks','FilterFull','FilterMiss',
    'FilterConflict','ExcludedFull','ExcludedMiss','ExcludedConflict','UnprovenFilter',
    'BothObjectCopies','BothCopiesFull','RowRecovered','ColumnRecovered')
$groups=@{}; $models=@{}
function New-InputAudit57($segment,$a,$model) {
    $obj=[ordered]@{Segment=$segment;Mesh=$a[3];Pixel=$a[4];Stride=$a[5]}
    if ($model) { $obj.Model=$model }
    foreach ($field in $counters) { $obj[$field]=0 }
    $obj.Scope='Pass and constants are recording-time checks. Object copies and pose alternatives are retirement checks.'
    $obj.Skipped=0; $obj.AuthorizesReplay=$false; $obj.VerifiedRoad=$false; $obj.SavedMs=$null
    return [pscustomobject]$obj
}
foreach ($a in $evidence.Bound.Values) {
    $id=$a[2]; $segment=$evidence.SegmentOf[$id]; $group="$segment/$($a[3])/$($a[4])"
    if (!$groups.ContainsKey($group)) { $groups[$group]=New-InputAudit57 $segment $a 0 }
    $rows=@($groups[$group])
    if ($a[11] -ne '0') {
        $tag="$group/$($a[11])"
        if (!$models.ContainsKey($tag)) { $models[$tag]=New-InputAudit57 $segment $a $a[11] }
        $rows+=$models[$tag]
    }
    $d=$evidence.Descriptors[$id]
    foreach ($r in $rows) { $r.Anchors++ }
    $f=$records[$id]
    if (!$f) { foreach ($r in $rows) { $r.Missing++ }; continue }
    if (($a[0..5] -join ',') -cne ($f[0..5] -join ',') -or
        $d.MissingViews -cnotmatch '\A[0-9]{1,5}\z' -or $d.OtherTables -cnotmatch '\A[0-9]{1,5}\z' -or
        ($f[6] -eq '1' -and $d.ConstantsKnown -cne $f[17]) -or
        ($f[14] -eq '1' -and $d.RootViews -ne '1') -or
        ($f[27] -eq '1' -and $d.GpuViews -eq '0')) { return }
    foreach ($r in $rows) {
        $r.Joined++; $r.OtherRisk+=[int]$d.OtherRisk
        if ([int]$d.MissingViews) { $r.MissingSlot++ }
        if ([int]$d.OtherTables) { $r.OtherTables++ }
        for ($j=6;$j -le 35;$j++) { $r.($fields[$j])+=[int]$f[$j] }
        if (($f[25,27,28] -join '') -eq '110') { $r.ObjectMismatch++ }
    }
    if ($a[9] -eq '0') { continue }
    $prior=$a[10]; $base=$evidence.Bound[$prior]; $b=$records[$prior]
    if (!$base -or !$b) { foreach ($r in $rows) { $r.MissingSeed++ }; continue }
    if ($base[8] -cne 'Learned' -or $base[11] -cne $a[11] -or
        ($f[19] -eq '1' -and ($b[6,16] -join '') -ne '11') -or
        ($f[19] -eq '1' -and $b[17] -ne $f[21])) { return }
    $full=$a[30] -eq '1'
    $conflict=$a[8] -ceq 'Conflict'
    $miss=(!$full -and !$conflict -and $a[15] -eq '1' -and $a[17] -eq '1')
    $retained=($f[23] -eq '1')
    $both=($b[28] -eq '1' -and $f[28] -eq '1')
    foreach ($r in $rows) {
        $r.Linked++
        if ($d.OtherRisk -eq '1' -or $evidence.Descriptors[$prior].OtherRisk -eq '1') { $r.PairRisk++ }
        if ($both) { $r.BothObjectCopies++; if ($full) { $r.BothCopiesFull++ } }
        if ($a[15] -eq '1' -and $a[28] -eq '0') {
            $r.RowRecovered+=[int]$f[33]; $r.ColumnRecovered+=[int]$f[35]
        }
        # Missing evidence is not a rejection. Never count its absence as a
        # filtered failure even if the original prediction was wrong.
        if (($f[16,17,18,19,21,24] -join '') -ne '111111' -or $b[24] -ne '1') { $r.UnprovenFilter++; continue }
        if ($retained) {
            $r.FilteredLinks++
            if ($full) { $r.FilterFull++ }
            if ($miss) { $r.FilterMiss++ }
            if ($conflict) { $r.FilterConflict++ }
        } else {
            if ($full) { $r.ExcludedFull++ }
            if ($miss) { $r.ExcludedMiss++ }
            if ($conflict) { $r.ExcludedConflict++ }
        }
    }
}
if (!$groups.Count) { return }
$joined=@{Records=$records;Models=$models;Groups=$groups}
if ($PassThru57) { return $joined }
if ($null -ne $Validated57) { $Validated57.Audit=$joined }
if ($models.Count) { $models.Values | Sort-Object Segment,Mesh,Model | Export-Csv -LiteralPath $detail -NoTypeInformation }
$groups.Values | Sort-Object Segment,Mesh | Export-Csv -LiteralPath $summary -NoTypeInformation
foreach ($g in ($groups.Values | Sort-Object Segment,Mesh)) {
    Write-Host "  $($g.Segment)    $($g.Mesh)    Input checks $($g.Linked)    Pass and constants $($g.FilteredLinks)    Object agreement at both ends $($g.BothObjectCopies)    Remaining risk $($g.PairRisk)"
}
