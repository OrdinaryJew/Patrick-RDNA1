# Translation selection, compile events and GPU time have different keys.
# Keep the time once per segment/queue/program, never once per variant.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$prefix=Join-Path $Output 'test54-specialization'
foreach ($name in 'health','programs','variants','compiler','cost') {
    $file="$prefix-$name.csv"
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile)) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '54' -or $meta.Compute40 -cnotin 'Candidate','Control') { return }
$mode=$meta.Compute40

# Body prefixes recorded in BOTH T38 diagnostic candidates, 090339 and
# 091513, native 339ad90983ab0a05e0d9dd509accc2b2372f28c7. Compare only
# the same variant. A difference from history cannot isolate a T54 effect.
$reference=@{
    '39f0e9aeb156a61c/2'='deee7612a05f3823'
    '8bbcbda6008eaa37/0'='14c4ad122b71c1f3'
    '915ed81ea580a276/0'='b779edb55016f23c'
    '776d835da5ffa646/0'='438549290f7d0e19'
    'df11dcd012cd7382/0'='d3b1ff9dbdd5eaa5'
    '8cb27ccf2d50c606/0'='2c4a41cff56536d1'
    '117143a278e9a631/0'='a9b69fda5fdcaad1'
}
# The T39 clean candidate (6d0391) changed six observed bodies. Track
# these separately, since these probes compare current selections with older test references.
$previous=@{
    '39f0e9aeb156a61c/2'='cf0b96c7fd125eeb'
    '8bbcbda6008eaa37/0'='de6c490093859be9'
    '915ed81ea580a276/0'='283215f435b314c5'
    '776d835da5ffa646/0'='04bee7be511a200a'
    'df11dcd012cd7382/0'='74bb89b56ec25221'
    '8cb27ccf2d50c606/0'='ab6ab4047972d25e'
    '117143a278e9a631/0'='a9b69fda5fdcaad1'
}
$targets='39f0e9aeb156a61c','8bbcbda6008eaa37','915ed81ea580a276','776d835da5ffa646',
    'df11dcd012cd7382','8cb27ccf2d50c606','34fb51b8a0312e82','117143a278e9a631'
$fields='legacy','shared','folded','clamps','fixups','matched','divisions','dxil_bytes'
$ir='\APatrick compute40 shader=([0-9a-f]{16}) wave=32'
foreach ($field in $fields) { $ir+=' '+$field+'=([0-9]{1,10})' }
$ir+='\z'
$body='\APatrick body40 shader=([0-9a-f]{16}) control_bytes=([1-9][0-9]{0,8}) trial_bytes=([1-9][0-9]{0,8}) identical=(true|false)\z'
$events=[Collections.Generic.List[object]]::new()
$compiler='Unavailable'
$path=Join-Path $Output 'patrick-compute40.txt'
if ([IO.File]::Exists($path)) {
    try {
        if ([IO.FileInfo]::new($path).Length -gt 9MB) { throw 'Oversized receipt.' }
        $lines=[IO.File]::ReadAllLines($path)
        if (!$lines.Count -or $lines.Count -gt 4097 -or $meta.Native -cnotmatch '\A[0-9a-f]{40}\z' -or
            $lines[0] -cne ('Build='+$meta.Native)) { throw 'Missing or stale build ID.' }
        for ($i=1;$i -lt $lines.Count;$i++) {
            $line=$lines[$i]
            if (!$line.Trim()) { continue }
            if ($line.Length -gt 2048) { throw 'Oversized row.' }
            $row=[ordered]@{Program='';Kind='';ControlBytes=$null;TrialBytes=$null;DeltaBytes=$null;Identical=$null}
            foreach ($field in $fields) { $row[$field]=$null }
            if ($line -cmatch $ir) {
                $row.Program=$Matches[1]
                $row.Kind='IR'
                for ($j=0;$j -lt $fields.Count;$j++) { $row[$fields[$j]]=[long]$Matches[($j+2)] }
                # A verified quotient can be used by more than one fixup.
                # Comparing matched and divisions as if 1:1 would discard
                # valid programs. Count only substitutions at a fixup.
                if (!$row.dxil_bytes -or ($row.shared+$row.folded) -gt (2*$row.legacy) -or
                    $row.divisions -gt $row.fixups -or ($row.divisions -gt 0 -and !$row.matched)) {
                    throw 'Inconsistent arithmetic counters.'
                }
            } elseif ($line -cmatch $body) {
                $row.Program=$Matches[1]
                $row.Kind='Body'
                $row.ControlBytes=[long]$Matches[2]
                $row.TrialBytes=[long]$Matches[3]
                $row.DeltaBytes=$row.TrialBytes-$row.ControlBytes
                $row.Identical=$Matches[4] -ceq 'true'
                if ($row.Identical -and $row.ControlBytes -ne $row.TrialBytes) { throw 'Inconsistent byte lengths.' }
            } else { throw 'Malformed row.' }
            if ($row.Program -cnotin $targets) { throw 'Unknown program.' }
            $events.Add([pscustomobject]$row)
        }
        if ($events.Count) {
            $compiler='Observed'
            $events | Export-Csv -LiteralPath "$prefix-compiler.csv" -NoTypeInformation -Encoding UTF8
        }
    } catch {
        $events.Clear()
        $compiler='Rejected'
        Write-Warning "Ignoring Test 54 compiler receipt. $($_.Exception.Message)"
    }
}

# KernelDetails validates the full raw file, including duplicate outcomes.
# 'Selected' on the control refers to the previous full-rate translation.
$runtime='Unavailable'
$health=Join-Path $Output 'test54-kernel-health.csv'
$details=Join-Path $Output 'test54-kernel-details.csv'
if ([IO.File]::Exists($health)) { $runtime=(Import-Csv -LiteralPath $health).RuntimeStatus }
$variants=@(
    if ($runtime -ceq 'Observed' -and [IO.File]::Exists($details)) {
        foreach ($r in (Import-Csv -LiteralPath $details)) {
            if ($r.Stage -cne 'Compute' -or $r.Program -cnotin $targets) { continue }
            $key=$r.Program+'/'+$r.Variant
            $selected=$r.Selected -ceq 'True'
            $status=if (!$selected) { 'Fallback' } elseif (!$reference.ContainsKey($key)) { 'Unknown' }
                elseif ($reference[$key] -ceq $r.Body) { 'Same' } else { 'Different' }
            [pscustomobject]@{
                Program=$r.Program;Variant=$r.Variant;Compute40=$mode;Selected=$selected
                BothOutcomes=$r.BothOutcomes;Bytes=$r.Bytes;Body=$r.Body
                T38Body=$reference[$key];VersusT38=$status
                T39Body=$previous[$key]
                VersusT39=$(if (!$selected) { 'Fallback' } elseif (!$previous.ContainsKey($key)) { 'Unknown' }
                    elseif ($previous[$key] -ceq $r.Body) { 'Same' } else { 'Different' })
                Scope='Translation receipt only. Historical body comparison. Use paired control runs to estimate an effect.'
            }
        }
    }
)
if ($variants.Count) { $variants | Export-Csv -LiteralPath "$prefix-variants.csv" -NoTypeInformation -Encoding UTF8 }

# Timeline has already limited inventory to validated manual captures.
$timing='Unavailable'
$cost=[Collections.Generic.List[object]]::new()
$inventory=Join-Path $Output 'test54-compute-inventory.csv'
if ($meta.CaptureMode -ceq 'Diagnostic' -and $meta.ProfileGpu -ceq 'True' -and [IO.File]::Exists($inventory)) {
    try {
        $seen=@{}
        foreach ($r in (Import-Csv -LiteralPath $inventory)) {
            if ($r.Program -cnotin $targets -or $r.Timed -cne 'True') { continue }
            $key=$r.Segment+'/'+$r.Queue+'/'+$r.Program
            if ($seen.ContainsKey($key) -or $r.Queue -cnotin 'Main','Async' -or
                $r.Segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,19}\z' -or
                $r.TimedFrames -cnotmatch '\A[1-9][0-9]{0,8}\z' -or
                $r.MsPerTimedFrame -cnotmatch '\A[0-9]{1,9}(?:\.[0-9]{1,12})?\z') { throw 'Invalid or duplicate queue cost.' }
            $seen[$key]=$true
            $rows=@($variants | Where-Object Program -eq $r.Program)
            $cost.Add([pscustomobject]@{
                Segment=$r.Segment;Queue=$r.Queue;Program=$r.Program;TimedFrames=$r.TimedFrames
                MsPerTimedFrame=$r.MsPerTimedFrame;DirectCalls=$r.CensusDirectCalls;IndirectCalls=$r.CensusIndirectCalls
                SelectedRows=@($rows | Where-Object Selected -eq $true).Count
                FallbackRows=@($rows | Where-Object Selected -eq $false).Count
                Scope='Whole program on this queue. Dispatch variant and savings unknown. Queues may overlap.'
            })
        }
        if ($cost.Count) {
            $timing='Observed'
            $cost | Export-Csv -LiteralPath "$prefix-cost.csv" -NoTypeInformation -Encoding UTF8
        }
    } catch {
        $cost.Clear()
        $timing='Rejected'
        Write-Warning "Ignoring Test 54 program costs. $($_.Exception.Message)"
    }
}
$programs=foreach ($id in $targets) {
    $rows=@($variants | Where-Object Program -eq $id)
    $compile=@($events | Where-Object Program -eq $id)
    $bodies=@($compile | Where-Object Kind -eq Body)
    $hits=@($cost | Where-Object Program -eq $id)
    $lowered=@($compile | Where-Object Kind -eq IR)
    $picked=@($rows | Where-Object Selected -eq $true)
    [pscustomobject]@{
        Program=$id;Compute40=$mode;SelectedRows=$picked.Count;FallbackRows=$rows.Count-$picked.Count
        Variants=($picked.Variant -join '/');DifferentFromT38=@($picked | Where-Object VersusT38 -eq Different).Count
        IRRows=$compile.Count-$bodies.Count;ChangedBodies=@($bodies | Where-Object Identical -eq $false).Count
        IdenticalBodies=@($bodies | Where-Object Identical -eq $true).Count
        DifferentFromT39=@($picked | Where-Object VersusT39 -eq Different).Count
        SmallerBodies=@($bodies | Where-Object DeltaBytes -lt 0).Count
        LargerBodies=@($bodies | Where-Object DeltaBytes -gt 0).Count
        MinDeltaBytes=$(if ($bodies.Count) { ($bodies | Measure-Object -Property DeltaBytes -Minimum).Minimum })
        MaxDeltaBytes=$(if ($bodies.Count) { ($bodies | Measure-Object -Property DeltaBytes -Maximum).Maximum })
        PeakLegacy=$(if ($lowered.Count) { ($lowered | Measure-Object -Property legacy -Maximum).Maximum })
        PeakShared=$(if ($lowered.Count) { ($lowered | Measure-Object -Property shared -Maximum).Maximum })
        PeakFolded=$(if ($lowered.Count) { ($lowered | Measure-Object -Property folded -Maximum).Maximum })
        PeakClamps=$(if ($lowered.Count) { ($lowered | Measure-Object -Property clamps -Maximum).Maximum })
        PeakFixups=$(if ($lowered.Count) { ($lowered | Measure-Object -Property fixups -Maximum).Maximum })
        PeakMatched=$(if ($lowered.Count) { ($lowered | Measure-Object -Property matched -Maximum).Maximum })
        PeakDivisions=$(if ($lowered.Count) { ($lowered | Measure-Object -Property divisions -Maximum).Maximum })
        Scope='Independent maxima per compiler event. Counts do not measure executed GPU operations.'
        TimedQueueSegments=$hits.Count;TimedWithoutSelection=($hits.Count -gt 0 -and !$picked.Count)
    }
}
$programs | Export-Csv -LiteralPath "$prefix-programs.csv" -NoTypeInformation -Encoding UTF8
$selectedCount=@($programs | Where-Object SelectedRows -gt 0).Count
$timedCount=@($programs | Where-Object TimedQueueSegments -gt 0).Count
$missing=@($programs | Where-Object TimedWithoutSelection -eq $true).Count
[pscustomobject]@{
    Compute40=$mode;Targets=$targets.Count;RuntimeStatus=$runtime;PreloadStatus=$compiler;TimingStatus=$timing
    SelectedPrograms=$selectedCount;FallbackRows=@($variants | Where-Object Selected -eq $false).Count
    TimedPrograms=$timedCount;TimedWithoutSelection=$missing
    IRRows=@($events | Where-Object Kind -eq 'IR').Count
    ChangedBodies=@($events | Where-Object { $_.Kind -eq 'Body' -and !$_.Identical }).Count
    IdenticalBodies=@($events | Where-Object { $_.Kind -eq 'Body' -and $_.Identical }).Count
    DifferentFromT38=@($variants | Where-Object VersusT38 -eq 'Different').Count
    DifferentFromT39=@($variants | Where-Object VersusT39 -eq 'Different').Count
    SameAsT39=@($variants | Where-Object VersusT39 -eq 'Same').Count
    NoT39Match=@($variants | Where-Object VersusT39 -eq 'Unknown').Count
    ProgramsWithGuards=@($programs | Where-Object { $_.PeakShared -gt 0 -or $_.PeakFolded -gt 0 }).Count
    ProgramsWithClamps=@($programs | Where-Object PeakClamps -gt 0).Count
    ProgramsWithFixups=@($programs | Where-Object PeakFixups -gt 0).Count
    ProgramsWithMatches=@($programs | Where-Object PeakMatched -gt 0).Count
    ProgramsWithDivisions=@($programs | Where-Object PeakDivisions -gt 0).Count
    SameAsT38=@($variants | Where-Object VersusT38 -eq 'Same').Count
    NoT38Match=@($variants | Where-Object VersusT38 -eq 'Unknown').Count
    Scope='Preload events may repeat for a variant and can appear on control runs. Only paired drives can estimate an effect.'
} | Export-Csv -LiteralPath "$prefix-health.csv" -NoTypeInformation -Encoding UTF8
Write-Host "Patrick Compute 40    $mode    Selected programs $selectedCount of 8    Preload $compiler"
if ($compiler -eq 'Observed') {
    $div=@($programs | Where-Object PeakDivisions -gt 0).Count
    $different=@($programs | Where-Object ChangedBodies -gt 0).Count
    Write-Host "  Preload programs with new divisions $div    Programs with changed shader bodies $different"
}
if ($timing -eq 'Observed') { Write-Host "  Timed programs $timedCount    Timed without selection $missing" }
