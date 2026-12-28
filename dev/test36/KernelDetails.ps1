# The preloader may compile multiple variants on multiple workers. Its
# body36 rows have no variant or digest. Never associate a body with a
# gameplay variant by line order, shader prefix or byte length alone.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$details=Join-Path $Output 'test36-kernel-details.csv'
$compiler=Join-Path $Output 'test36-compiler.csv'
$health=Join-Path $Output 'test36-kernel-health.csv'
foreach ($file in $details,$compiler,$health) {
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
$meta=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($meta)) { return }
$settings=@([IO.File]::ReadAllLines($meta) | Where-Object { $_ -cmatch '^(Generation|Rendering36)=' })
if ($settings.Count -ne 2 -or $settings -cnotcontains 'Generation=36') { return }
$mode=($settings | Where-Object { $_ -cmatch '^Rendering36=' }) -creplace '^Rendering36=',''
if ($mode -cnotin 'Candidate','Control') { return }
$targets=@{}
foreach ($row in (Import-Csv "$PSScriptRoot\targets.csv")) {
    if ($row.Selected -ceq 'True') { $targets[$row.Stage+'/'+$row.Program]=$true }
}
$fields='wave','blocks','ir','dxil_bytes','integer','bit_folds','guard_folds','carry_folds',
    'shared','shared_cross','metadata','metadata_hits','resource','resource_hits','texture','texture_hits',
    'atomics','barriers','wave_ops','branches'
$irPattern='\APatrick (compute36|pixel36) shader=([0-9a-f]{16})'
foreach ($field in $fields) { $irPattern+=' '+$field+'=([0-9]{1,10})' }
$irPattern+='\z'
$bodyPattern='\APatrick body36 shader=([0-9a-f]{16}) pixel=(true|false) old_bytes=([1-9][0-9]{0,8}) new_bytes=([1-9][0-9]{0,8}) identical=(true|false)\z'
$events=[Collections.Generic.List[object]]::new()
$bodies=@{}
$irCount=0
$changed=0
$identical=0
$compileState='Unavailable'
$raw=Join-Path $Output 'patrick-compile36.txt'
if ($mode -ceq 'Control') {
    $compileState='Control excludes preload history'
} elseif ([IO.File]::Exists($raw)) {
    try {
        if ([IO.FileInfo]::new($raw).Length -gt 12MB) { throw 'Oversized compiler receipt.' }
        $native=@([IO.File]::ReadAllLines($meta) | Where-Object { $_ -cmatch '^Native=' })
        $first=$true
        foreach ($line in [IO.File]::ReadAllLines($raw)) {
            if ($first) {
                $first=$false
                if ($line -cmatch '^Build=([0-9a-f]{40})$') {
                    if ($native.Count -ne 1 -or $native[0] -cne ("Native="+$Matches[1])) {
                        throw 'Mismatched compiler build.'
                    }
                    continue
                }
                if ($native.Count) { throw 'Unversioned compiler receipt.' }
            }
            if (!$line.Trim()) { continue }
            if ($line.Length -gt 2048 -or $events.Count -ge 16384) { throw 'Compiler receipt exceeded bounds.' }
            $r=[ordered]@{Kind='IR'; Stage=''; Program=''; OldBytes=$null; NewBytes=$null
                Identical=$null; ByteDelta=$null; StaticDecisions=$null; Inspect=$null}
            foreach ($field in $fields) { $r[$field]=$null }
            if ($line -cmatch $irPattern) {
                $r.Stage=if ($Matches[1] -ceq 'compute36') { 'Compute' } else { 'Pixel' }
                $r.Program=$Matches[2]
                for ($j=0;$j -lt $fields.Count;$j++) { $r[$fields[$j]]=[long]$Matches[($j+3)] }
                if ($r.wave -notin 32,64 -or $r.dxil_bytes -lt 1 -or $r.blocks -lt 1 -or
                    $r.shared_cross -gt $r.shared -or $r.metadata_hits -gt $r.metadata -or
                    $r.metadata_hits -gt $r.shared -or $r.resource_hits -gt $r.resource -or
                    $r.texture_hits -gt $r.texture -or ($r.Stage -ceq 'Pixel' -and
                    ($r.shared_cross -or $r.resource_hits -or $r.texture_hits))) {
                    throw 'Inconsistent IR counters.'
                }
                $r.StaticDecisions=$r.bit_folds+$r.guard_folds+$r.carry_folds+$r.shared+$r.resource_hits+$r.texture_hits
                $inspect=@()
                if ($r.atomics) { $inspect+='Atomic operations' }
                if ($r.barriers) { $inspect+='Synchronization' }
                if ($r.wave_ops) { $inspect+='Wave or quad operations' }
                if ($r.metadata -gt $r.metadata_hits) { $inspect+='Metadata' }
                if ($r.texture -gt $r.texture_hits) { $inspect+='Texture reads' }
                if ($r.resource -gt $r.resource_hits) { $inspect+='Buffer reads' }
                if ($r.branches) { $inspect+='Branches' }
                $r.Inspect=$inspect -join ' / '
                $irCount++
            } elseif ($line -cmatch $bodyPattern) {
                $r.Kind='Body'
                $r.Stage=if ($Matches[2] -ceq 'true') { 'Pixel' } else { 'Compute' }
                $r.Program=$Matches[1]
                $r.OldBytes=[long]$Matches[3]
                $r.NewBytes=[long]$Matches[4]
                $r.Identical=$Matches[5] -ceq 'true'
                $r.ByteDelta=$r.NewBytes-$r.OldBytes
                if ($r.Identical -and $r.ByteDelta) { throw 'Identical bodies with conflicting lengths.' }
                if ($r.Identical) { $identical++ } else { $changed++ }
                $id=$r.Stage+'/'+$r.Program
                if (!$bodies.ContainsKey($id)) { $bodies[$id]=[Collections.Generic.List[object]]::new() }
                $bodies[$id].Add($r)
            } else { throw 'Malformed compiler receipt.' }
            if (!$targets.ContainsKey($r.Stage+'/'+$r.Program)) { throw 'Unknown compiler target or stage.' }
            $events.Add([pscustomobject]$r)
        }
        if ($events.Count) {
            $compileState=if ($irCount -and ($changed+$identical)) { 'Observed' } else { 'Partial' }
        }
    } catch {
        $events.Clear()
        $bodies=@{}
        $changed=0
        $identical=0
        $irCount=0
        $compileState='Rejected'
        Write-Warning "Ignoring invalid compiler receipt. $($_.Exception.Message)"
    }
}
if ($events.Count) { $events | Export-Csv -LiteralPath $compiler -NoTypeInformation -Encoding UTF8 }
$raw=Join-Path $Output 'patrick-kernel36.txt'
$header='Program,Stage,Variant,Selected,Bytes,Body,RootSrvs,RootUavs,RootCbvs,Samplers'
$kernelPattern='\A([a-f0-9]{16}),(Compute|Pixel),([0-3]),(true|false),([1-9][0-9]{0,8}),([a-f0-9]{16}),([0-9]{1,5}),([0-9]{1,5}),([0-9]{1,5}),([0-9]{1,5})\z'
$seen=@{}
$variants=@{}
$programs=@{}
$results=[Collections.Generic.List[object]]::new()
$runtimeState=if ($mode -ceq 'Control') { 'Control' } else { 'Unavailable' }
if ([IO.File]::Exists($raw)) {
    try {
        if ([IO.FileInfo]::new($raw).Length -gt 512KB) { throw 'Oversized kernel receipt.' }
        $lines=[IO.File]::ReadAllLines($raw)
        if (!$lines.Count -or $lines[0] -cne $header) { throw 'Missing kernel header.' }
        for ($i=1;$i -lt $lines.Count;$i++) {
            if ($mode -ceq 'Control') { throw 'Unexpected kernel selection on control.' }
            if (!($lines[$i] -cmatch $kernelPattern)) { throw 'Malformed kernel receipt.' }
            $id=$Matches[2]+'/'+$Matches[1]
            $variant=$id+'/'+$Matches[3]
            $signature=$variant+'/'+$Matches[4]
            if (!$targets.ContainsKey($id) -or $seen.ContainsKey($signature)) { throw 'Duplicate or unknown kernel.' }
            $seen[$signature]=$true
            $selected=$Matches[4] -ceq 'true'
            if ($selected) { $programs[$id]=$true }
            $variants[$variant]=1+[int]$variants[$variant]
            $size=[long]$Matches[5]
            $diff=0
            $same=0
            if ($bodies.ContainsKey($id)) {
                foreach ($obs in $bodies[$id]) {
                    if ($obs.NewBytes -ne $size) { continue }
                    if ($obs.Identical) { $same++ } else { $diff++ }
                }
            }
            $state=if (!$selected) { 'Fallback' } elseif ($diff -and $same) { 'Mixed' }
                elseif ($diff) { 'Changed' } elseif ($same) { 'Identical' } else { 'Unknown' }
            $results.Add([pscustomobject][ordered]@{
                Stage=$Matches[2]; Program=$Matches[1]; Variant=$Matches[3]; Selected=$selected
                BothOutcomes=$false; Bytes=$size; Body=$Matches[6]; RootSrvs=$Matches[7]
                RootUavs=$Matches[8]; RootCbvs=$Matches[9]; Samplers=$Matches[10]
                PreloadAtSameLength=$state; ChangedObservations=$diff; IdenticalObservations=$same
                RuntimeChangeVerified=$false
                Scope='Translation selection only. Equal byte length cannot identify a preload variant or establish GPU use.'
            })
        }
        if ($results.Count) {
            $runtimeState='Observed'
            foreach ($r in $results) {
                $r.BothOutcomes=$variants[$r.Stage+'/'+$r.Program+'/'+$r.Variant] -gt 1
            }
        }
    } catch {
        $results.Clear()
        $programs=@{}
        $runtimeState='Rejected'
        Write-Warning "Ignoring invalid kernel receipt. $($_.Exception.Message)"
    }
}
if ($results.Count) { $results | Export-Csv -LiteralPath $details -NoTypeInformation -Encoding UTF8 }
$selectedCount=@($results | Where-Object Selected -eq $true).Count
[pscustomobject][ordered]@{
    Rendering36=$mode; RuntimeStatus=$runtimeState; PreloadStatus=$compileState
    SelectedPrograms=$programs.Count; SelectedRows=$selectedCount; FallbackRows=$results.Count-$selectedCount
    IRRows=$irCount; ChangedBodies=$changed; IdenticalBodies=$identical
    Scope='Static compiler observations are separate from runtime selections. No draw, dispatch or savings inferred.'
} | Export-Csv -LiteralPath $health -NoTypeInformation -Encoding UTF8
Write-Host "Patrick kernels    $runtimeState    Selected programs $($programs.Count)    Fallback records $($results.Count-$selectedCount)"
Write-Host "  Preload    $compileState    IR rows $irCount    Changed bodies $changed    Identical bodies $identical"
