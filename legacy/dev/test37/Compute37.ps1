# Compile receipts can contain interleaved variants. Selection receipts also
# occur on warm cache hits. Keep separate evidence for compilation and use.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$details=Join-Path $Output 'test37-compute-selection.csv'
$compiler=Join-Path $Output 'test37-compute-ir.csv'
$health=Join-Path $Output 'test37-compute-health.csv'
foreach ($file in $details,$compiler,$health) {
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
$meta=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($meta)) { return }
$settings=[IO.File]::ReadAllLines($meta)
$generation=@($settings | Where-Object { $_ -cmatch '^Generation=' })
if ($generation.Count -ne 1 -or $generation[0] -cne 'Generation=37') { return }
$native=@($settings | Where-Object { $_ -cmatch '^Native=' })
$program='(39f0e9aeb156a61c|8bbcbda6008eaa37)'
$fields='reads','metadata','tagged','untagged','invalid','unique','changed','fenced','distant',
    'exact','components','cross','texture','descriptor','constants','address','guard','phi','barriers'
$pattern='\APatrick compute37 shader='+$program+' wave=32'
foreach ($field in $fields) { $pattern+=' '+$field+'=([0-9]{1,10})' }
$pattern+='\z'
$events=[Collections.Generic.List[object]]::new()
$compileState='Unavailable'
$raw=Join-Path $Output 'patrick-compute37.txt'
if ([IO.File]::Exists($raw)) {
    try {
        if ([IO.FileInfo]::new($raw).Length -gt 1MB) { throw 'Oversized compiler receipt.' }
        $lines=[IO.File]::ReadAllLines($raw)
        if (!$lines.Count -or $lines.Count -gt 2049 -or $lines[0] -cnotmatch '\ABuild=([0-9a-f]{40})\z' -or
            $native.Count -ne 1 -or $native[0] -cne ('Native='+$lines[0].Substring(6))) {
            throw 'Missing or mismatched compiler build.'
        }
        for ($i=1;$i -lt $lines.Count;$i++) {
            if (!$lines[$i].Trim()) { continue }
            if ($lines[$i].Length -gt 1024 -or !($lines[$i] -cmatch $pattern)) { throw 'Malformed compute record.' }
            $r=[ordered]@{Program=$Matches[1]; Wave=32}
            for ($j=0;$j -lt $fields.Count;$j++) { $r[$fields[$j]]=[long]$Matches[($j+2)] }
            $forwarded=$r.exact+$r.components
            if ($r.reads -ne ($r.metadata+$r.tagged+$r.untagged) -or
                $r.tagged -ne ($r.invalid+$r.unique+$r.changed+$r.fenced+$r.distant+$forwarded) -or
                $r.cross -gt $forwarded -or $r.texture -gt $r.exact) {
                throw 'Inconsistent read or forwarding counters.'
            }
            $r['Forwarded']=$forwarded
            $r['Scope']='Static IR sites before dead-code elimination. Cross and texture are overlapping subsets of forwarded reads.'
            $events.Add([pscustomobject]$r)
        }
        $compileState=if ($events.Count) { 'Observed' } else { 'NoRows' }
    } catch {
        $events.Clear()
        $compileState='Rejected'
        Write-Warning "Ignoring invalid compute compiler receipt. $($_.Exception.Message)"
    }
}
if ($events.Count) { $events | Export-Csv -LiteralPath $compiler -NoTypeInformation -Encoding UTF8 }
$runtimeState='Unavailable'
$raw=Join-Path $Output 'patrick-kernel37.txt'
$pattern='\A'+$program+',([0-3]),(true|false),([1-9][0-9]{0,8}),([a-f0-9]{16})\z'
$seen=@{}
$results=[Collections.Generic.List[object]]::new()
if ([IO.File]::Exists($raw)) {
    try {
        if ([IO.FileInfo]::new($raw).Length -gt 4096) { throw 'Oversized runtime receipt.' }
        $lines=[IO.File]::ReadAllLines($raw)
        if (!$lines.Count -or $lines[0] -cne 'Program,Variant,Selected,Bytes,Body') { throw 'Missing runtime header.' }
        for ($i=1;$i -lt $lines.Count;$i++) {
            if (!($lines[$i] -cmatch $pattern)) { throw 'Malformed compute selection.' }
            $variant=$Matches[1]+'/'+$Matches[2]
            $result=$variant+'/'+$Matches[3]
            if ($seen.ContainsKey($result)) { throw 'Duplicate compute selection.' }
            $seen[$result]=$true
            $results.Add([pscustomobject][ordered]@{
                Program=$Matches[1]; Variant=$Matches[2]; Selected=$Matches[3] -ceq 'true'
                Bytes=[long]$Matches[4]; Body=$Matches[5]; BothOutcomes=$false
                Scope='Runtime translation selection only. A selected variant can still emit identical code.'
            })
        }
        foreach ($row in $results) {
            $variant=$row.Program+'/'+$row.Variant
            $row.BothOutcomes=$seen.ContainsKey($variant+'/true') -and $seen.ContainsKey($variant+'/false')
        }
        $runtimeState=if ($results.Count) { 'Observed' } else { 'NoRows' }
    } catch {
        $results.Clear()
        $runtimeState='Rejected'
        Write-Warning "Ignoring invalid compute selection receipt. $($_.Exception.Message)"
    }
}
if ($results.Count) { $results | Export-Csv -LiteralPath $details -NoTypeInformation -Encoding UTF8 }
$chosen=@($results | Where-Object { $_.Selected })
$programCount=@($chosen | Select-Object -ExpandProperty Program -Unique).Count
[pscustomobject][ordered]@{
    RuntimeStatus=$runtimeState; PreloadStatus=$compileState; IRRows=$events.Count
    SelectedPrograms=$programCount; SelectedRows=$chosen.Count; FallbackRows=$results.Count-$chosen.Count
    Scope='Static compiler sites and translation selections cannot establish dispatch counts or GPU time saved.'
} | Export-Csv -LiteralPath $health -NoTypeInformation -Encoding UTF8
Write-Host "Patrick Compute 37    Runtime $runtimeState    Selected targets $programCount/2    Compiler $compileState    IR records $($events.Count)"
