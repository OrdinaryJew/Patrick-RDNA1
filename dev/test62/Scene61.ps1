# An occlusion query covers the whole original draw under its own tests.
# Join on the exact input receipt, never on model, time or pass alone.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test62-scene.csv'
$byModel=Join-Path $Output 'test62-scene-models.csv'
foreach ($file in $dest,$byModel) { Assert-PlainPath $file; [IO.File]::Delete($file) }
if ($Validated51.Mode -cne 'Diagnostic' -or !$Validated51.Windows.Count) { return }
$raw=Join-Path $Output 'patrick-scene61.txt'
Assert-PlainPath $raw
$devices=$Validated51.DeviceRows53
if ($null -eq $devices) { $devices=@{} }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Model,Pass,Route,PassedSamples,DrawTicks,Frequency,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},[0-9a-f]{16},f5267481806849cf,61d47169dce53a3b,'+
    '[1-9][0-9]{0,2},[0-9a-f]{16},(?:Compact|Extended|Direct|Indexed|Indirect|Ordered),'+
    '(?:(?:0|[1-9][0-9]{0,19}),){3}0\z'
function Read-Scene61 {
    if (![IO.File]::Exists($raw)) { return }
    $reader=[IO.File]::OpenText($raw)
    $set=@{}
    try {
        if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 2MB) { return }
        [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
        if ($reader.BaseStream.ReadByte() -ne 10) { return }
        [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return }
        [uint64]$value=0
        while ($null -ne ($line=$reader.ReadLine())) {
            if ($line.Length -gt 256 -or $line -cnotmatch $pattern -or $set.Count -ge 6144) { return }
            $r=$line.Split(','); $k=$r[2]
            if ($k -ceq '0000000000000000' -or $set.ContainsKey($k)) { return }
            foreach ($j in 1,8,9,10) {
                if (![uint64]::TryParse($r[$j],[ref]$value)) { return }
            }
            # A query may retire without a device receipt. An existing
            # receipt or stream row must still agree, even outside a window.
            $d=$devices[$k]
            if (!$d -and $Validated51.Device) { $d=$Validated51.Device[$k] }
            if ($d) {
                for ($j=0;$j -le 4;$j++) { if ($r[$j] -cne $d[$j]) { return } }
                if ($d[5] -cne '64' -or $r[5] -cne $d[7]) { return }
            }
            $set[$k]=$r
        }
    } finally { $reader.Dispose() }
    return $set
}
$rows=Read-Scene61
if (!$rows.Count) {
    Write-Warning 'Scene report omitted. The log is missing, empty, invalid or inconsistent with the original draws.'
    return
}
$inputs=@{}
foreach ($d in $devices.Values) {
    if ($d[3] -ceq 'f5267481806849cf' -and $d[4] -ceq '61d47169dce53a3b' -and
        $d[5] -ceq '64' -and $d[7] -cne '0') {
        $inputs[$d[2]]=$d[7]
    }
}
foreach ($k in $rows.Keys) { if (!$devices[$k]) { $inputs[$k]=$rows[$k][5] } }
$kinds='OriginalPassing','PassingAdmitted','PassingFull','PassingExact','PassingCenter','PassingCenterExact'
$sets=@{}
function New-SceneTotals61($tag,$id,$model) {
    $row=[ordered]@{Segment=$id;Mesh='f5267481806849cf';Pixel='61d47169dce53a3b';Stride=64}
    if ($null -ne $model) { $row.Model=$model }
    foreach ($name in 'Unmatched','Devices','Unscored','Missing','OriginalZero','Compact','Extended','Direct',
        'Indexed','Indirect','Ordered','Admitted','AdmittedMissing','AdmittedZero') { $row[$name]=0 }
    $sets[$tag]=@{}
    foreach ($kind in $kinds) {
        $row[$kind]=0
        # A sum of up to 6144 unsigned 64-bit sample counts fits in Decimal.
        $row["${kind}Samples"]=[decimal]0
        $row["${kind}Epochs"]=0; $row["${kind}Passes"]=0
        $sets[$tag][$kind]=@{Epochs=@{};Passes=@{}}
    }
    if ($null -ne $model) {
        $row.RepeatedFull=$false; $row.RepeatedExact=$false
        $row.RepeatedCenter=$false; $row.RepeatedCenterExact=$false
    } else {
        $row.Models=0; $row.RepeatedModels=0; $row.RepeatedExactModels=0
        $row.RepeatedCenterModels=0; $row.RepeatedCenterExactModels=0
    }
    $row.Scope='Samples cover the whole original draw under its own tests. Center refers to a private crop on the 1080p reference grid. Center visibility, road and guardrail identity are unverified.'
    $row.Skipped=0; $row.SavedMs=$null; $row.AuthorizesReplay=$false
    $row.VerifiedRoad=$false; $row.VerifiedGuardrail=$false
    return [pscustomobject]$row
}
$groups=@{}; $models=@{}
foreach ($k in $inputs.Keys) {
    $r=$rows[$k]; $d=$devices[$k]; $model=$inputs[$k]
    $utc=if ($d) { [long]$d[0] } else { [long]$r[0] }
    $a=$null
    if ($r) { $samples=[decimal]::Parse($r[8],[Globalization.CultureInfo]::InvariantCulture) }
    if ($d -and $d[8] -ceq 'Scored' -and $Validated51.Depth60) { $a=$Validated51.Depth60[$k] }
    foreach ($id in $Validated51.Windows.Keys) {
        $dt=$utc-$Validated51.Windows[$id].Start
        if ($dt -lt 0 -or $dt -ge 180000) { continue }
        $key="$id/$model"
        if (!$groups.ContainsKey($id)) { $groups[$id]=New-SceneTotals61 $id $id $null }
        if (!$models.ContainsKey($key)) { $models[$key]=New-SceneTotals61 $key $id $model }
        foreach ($tag in $id,$key) {
            $o=if ($tag -ceq $id) { $groups[$id] } else { $models[$key] }
            if (!$d) { $o.Unmatched++; continue }
            $o.Devices++
            if ($d[8] -cne 'Scored') { $o.Unscored++ }
            if ($a) { $o.Admitted++ }
            if (!$r) {
                $o.Missing++
                if ($a) { $o.AdmittedMissing++ }
                continue
            }
            $route=$r[7]; $o.$route++
            if ($r[8] -ceq '0') {
                $o.OriginalZero++
                if ($a) { $o.AdmittedZero++ }
                continue
            }
            $observed=@('OriginalPassing')
            if ($a) {
                $observed+='PassingAdmitted'
                if ($a.Full) { $observed+='PassingFull' }
                if ($a.Exact) { $observed+='PassingExact' }
                if ($a.Center) { $observed+='PassingCenter' }
                if ($a.Center -and $a.Exact) { $observed+='PassingCenterExact' }
            }
            foreach ($kind in $observed) {
                $o.$kind++
                $o."${kind}Samples"+=$samples
                $sets[$tag][$kind].Epochs[$r[1]]=$true
                $sets[$tag][$kind].Passes[$r[6]]=$true
            }
        }
    }
}
if (!$groups.Count) { return }
foreach ($tag in $sets.Keys) {
    $o=if ($groups.ContainsKey($tag)) { $groups[$tag] } else { $models[$tag] }
    foreach ($kind in $kinds) {
        $o."${kind}Epochs"=$sets[$tag][$kind].Epochs.Count
        $o."${kind}Passes"=$sets[$tag][$kind].Passes.Count
    }
}
foreach ($key in $models.Keys) {
    $m=$models[$key]; $g=$groups[$m.Segment]
    if (!$m.Devices) { continue }
    $g.Models++
    # Retain every Depth60 model exclusion. Also require scene receipts
    # for all admitted crops and positive samples in two distinct epochs.
    if (!$Validated51.DepthModels60 -or $m.Unmatched -or $m.AdmittedMissing) { continue }
    $depth=$Validated51.DepthModels60[$key]
    foreach ($kind in 'Full','Exact','Center','CenterExact') {
        $m."Repeated$kind"=($depth."Repeated$kind" -and $m."Passing${kind}Epochs" -ge 2)
    }
    $g.RepeatedModels+=[int]$m.RepeatedFull
    $g.RepeatedExactModels+=[int]$m.RepeatedExact
    $g.RepeatedCenterModels+=[int]$m.RepeatedCenter
    $g.RepeatedCenterExactModels+=[int]$m.RepeatedCenterExact
}
$models.Values | Sort-Object Segment,Model | Export-Csv -LiteralPath $byModel -NoTypeInformation
$groups.Values | Sort-Object Segment | Export-Csv -LiteralPath $dest -NoTypeInformation
foreach ($g in ($groups.Values | Sort-Object Segment)) {
    Write-Host "  $($g.Segment) whole draws    Passing $($g.OriginalPassing)    Zero $($g.OriginalZero)    Missing $($g.Missing)    Unmatched $($g.Unmatched)    Passing with full geometry $($g.PassingFull)"
}
Write-Host '  Samples apply to the whole original draw. Private probe alignment cannot establish center visibility or road identity.'
