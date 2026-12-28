# Compare logical upload reductions with separate clocks for CPU calls,
# whole-program GPU times and retired input samples. A matching 256-byte
# window is never evidence that execution of an entire shader may be skipped.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$upload=Join-Path $Output 'test38-upload-reuse.csv'
$targets=Join-Path $Output 'test38-compute-targets.csv'
foreach ($file in $upload,$targets) {
    if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) }
}
$profilePath=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profilePath)) { return }
$meta=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '38' -or $meta.CaptureMode -ne 'Diagnostic' -or $meta.ProfileGpu -ne 'True') { return }
. "$PSScriptRoot\Render.ps1" -Output $Output -WindowFunctionsOnly
function Read-PatrickCompute34([string]$File) {
    if ([IO.File]::Exists($File) -and [IO.FileInfo]::new($File).Length -le 8MB) {
        Import-Csv -LiteralPath $File
    }
}
$keys=@('compute34_victim_hits','compute34_victim_bytes','compute34_pair_hits','compute34_pair_words',
    'compute34_pair_left','compute34_pair_right','compute34_pair_both','compute34_pair_misses',
    'compute34_observed_calls','compute34_observed_parts','compute34_observed_split','compute34_observed_clamped',
    'compute34_observed_counted','compute34_observed_args','compute34_observed_unavailable','compute34_observed_capacity')
function Get-PatrickReuse34($v,$id,$coverage,$seconds) {
    $hits=$v.compute34_victim_hits
    $bytes=$v.compute34_victim_bytes
    $pairs=$v.compute34_pair_hits
    $words=$v.compute34_pair_words
    $calls=$v.compute34_observed_calls
    # Independent atomics may be split across the boundaries of a drive.
    # Retain the raw counters in that case and suppress derived numbers.
    $balanced=($bytes%4 -eq 0 -and $bytes -ge 4L*$hits -and $bytes -le 4096L*$hits -and
        $pairs -eq ($v.compute34_pair_left+$v.compute34_pair_right+$v.compute34_pair_both) -and
        $words -ge ($pairs+$v.compute34_pair_both) -and $words -le 1024L*$pairs)
    $valid=($v.compute34_observed_parts -ge $calls -and $v.compute34_observed_counted -le $calls -and
        ($v.compute34_observed_split+$v.compute34_observed_clamped) -le $calls)
    [pscustomobject]@{
        Scope=$(if ($id) {'Drive'} else {'Session'})
        Segment=$id; Coverage=$coverage; Seconds=$seconds
        DisplacedHits=$hits; DisplacedBytes=$bytes
        ExtendedPairHits=$pairs; AdditionalPairWords=$words
        LeftOnly=$v.compute34_pair_left; RightOnly=$v.compute34_pair_right; Both=$v.compute34_pair_both
        UnresolvedPairs=$v.compute34_pair_misses; UploadCountsBalanced=$balanced
        AdditionalLogicalBytes=$(if ($balanced) { $bytes+4L*$words })
        AdditionalIndirectCalls=$calls; SubmittedParts=$v.compute34_observed_parts
        SplitCalls=$v.compute34_observed_split; ClampedCalls=$v.compute34_observed_clamped
        CountBufferCalls=$v.compute34_observed_counted; CallCountsBalanced=$valid
        PartsPerCall=$(if ($valid -and $calls) { [math]::Round($v.compute34_observed_parts/[double]$calls,4) })
        ScheduledArgumentCopies=$v.compute34_observed_args
        Unavailable=$v.compute34_observed_unavailable; LimitedOrDuplicate=$v.compute34_observed_capacity
        Interpretation='Logical reuse is included in regular table totals. It excludes padding and is not time saved. Calls and argument copies cover the eight additional indirect programs only.'
    }
}
$totals=@(Read-PatrickCompute34 "$Output\probe-totals.csv")
$drives=@(Read-PatrickCompute34 "$Output\test38-capture.csv")
$eligible=@()
if ($drives.Count -le 16) {
    foreach ($d in $drives) {
        $id=$d.Segment
        if ($id -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or $d.Mode -ne 'Diagnostic' -or
            $d.Status -ne 'Complete' -or $d.ManualComplete -ne 'True' -or $d.BenchmarkEligible -ne 'True' -or
            @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
        $eligible+=$id
    }
}
$records=@(
    if ($totals.Count -eq 1) {
        $v=@{}
        foreach ($k in $keys) {
            $n=$totals[0].($k+'_total')
            if ($n -cmatch '^[0-9]{1,15}$') { $v[$k]=[long]$n }
        }
        if ($v.Count -eq $keys.Count) { Get-PatrickReuse34 $v '' 'Cumulative' $null }
    }
    foreach ($id in $eligible) {
        $window=Read-PatrickWindows28 $Output $id $keys
        if ($window) { Get-PatrickReuse34 $window.Counts $id $window.Coverage $window.Seconds }
    }
)
if ($records.Count) {
    $records | Export-Csv -LiteralPath $upload -NoTypeInformation -Encoding UTF8
    foreach ($r in $records) {
        if (!$r.UploadCountsBalanced -or !$r.CallCountsBalanced) {
            Write-Warning "Partial compute counters for $($r.Scope) $($r.Segment). Review test38-upload-reuse.csv."
        } elseif ($r.Scope -eq 'Drive') {
            Write-Host "Patrick Compute    $($r.Segment)    Recovered $($r.DisplacedHits) displaced uploads and extended $($r.ExtendedPairHits) table pairs    $($r.AdditionalLogicalBytes) logical bytes"
        }
    }
}
if (!$eligible.Count) { return }

# Always include every target, even one with no trace. A missing reading
# must remain distinguishable from a genuine zero-ms time or zero changes.
$primary=@('39f0e9aeb156a61c','8bbcbda6008eaa37','df11dcd012cd7382','2dc364df5d3278b8','776d835da5ffa646')
$indirect=@('191ecaed66eea3b1','982f3cccd5c04294','71883e40620a567a','915ed81ea580a276',
    '4fb416369fc50b6e','87df99711607dd60','b48d48f8304e5bd3','940c2635dc1312f4')
$direct=@('34fb51b8a0312e82','117143a278e9a631','fd46520032208bed','577248728544d74b',
    '68029c67dca01425','2f03a2df10503cef','a64f464c720ebaed')
$programs=$primary+$indirect+$direct
$timings=@{}
foreach ($t in (Read-PatrickCompute34 "$Output\test38-compute.csv")) {
    if ($t.Segment -cnotin $eligible -or $t.Program -cnotin $programs) { continue }
    $key=$t.Segment+':'+$t.Program
    if ($timings.ContainsKey($key)) { return }
    foreach ($field in 'Epochs','Samples','Direct','Indirect','Sampled30sPeriods') {
        if ($t.$field -cnotmatch '^[0-9]{1,9}$') { return }
    }
    if ($t.WholeProgramMs -and $t.WholeProgramMs -cnotmatch '^[0-9]{1,8}([.,][0-9]{1,12})?([eE][+-]?[0-9]{1,3})?$') { return }
    $timings[$key]=$t
}
$pages=@{}
$seen=@{}
foreach ($s in (Read-PatrickCompute34 "$Output\test38-samples.csv")) {
    if ($s.Segment -cnotin $eligible -or $s.Program -cnotin $programs) { continue }
    $key=$s.Segment+':'+$s.Program
    $identity=$key+':'+$s.Kind+':'+$s.Slot+':'+$s.Dword+':'+$s.ViewBytes
    if ($seen.ContainsKey($identity) -or $s.Kind -cnotin 'SRV','Argument' -or $s.Slot -cne '0' -or
        $s.Dword -cnotmatch '^[0-9]{1,3}$' -or $s.ViewBytes -cnotmatch '^[1-9][0-9]{0,17}$') { return }
    $seen[$identity]=$true
    foreach ($field in 'Observations','AdjacentPairs','ChangedBytes','UnchangedBytes','EmptyRecords','OversizeRecords') {
        if ($s.$field -cnotmatch '^[0-9]{1,4}$') { return }
    }
    if ([int]$s.Observations -gt 4096 -or [int]$s.Observations -lt 2*[int]$s.AdjacentPairs -or
        [int]$s.AdjacentPairs -ne ([int]$s.ChangedBytes+[int]$s.UnchangedBytes)) { return }
    if (!$pages.ContainsKey($key)) { $pages[$key]=@{Sites=@{}; Reads=0; Pairs=0; Changed=0; Args=0; ArgPairs=0; ArgChanged=0; Empty=0; Large=0} }
    $a=$pages[$key]
    if ($s.Kind -ceq 'Argument') {
        $a.Args+=[int]$s.Observations
        $a.ArgPairs+=[int]$s.AdjacentPairs
        $a.ArgChanged+=[int]$s.ChangedBytes
        $a.Empty+=[int]$s.EmptyRecords
        $a.Large+=[int]$s.OversizeRecords
    } else {
        $a.Sites[$s.Dword]=$true
        $a.Reads+=[int]$s.Observations
        $a.Pairs+=[int]$s.AdjacentPairs
        $a.Changed+=[int]$s.ChangedBytes
    }
}
if (!$timings.Count -and !$pages.Count) { return }
$summary=@(
    foreach ($id in $eligible) {
        foreach ($program in $programs) {
            $key=$id+':'+$program
            $t=$timings[$key]
            $a=$pages[$key]
            [pscustomobject]@{
                Segment=$id; Program=$program
                Survey=$(if ($program -in $primary) {'Primary'} elseif ($program -in $indirect) {'Indirect'} else {'Direct'})
                HasTiming=([bool]$t.WholeProgramMs); WholeProgramMs=$t.WholeProgramMs
                Epochs=$t.Epochs; Samples=$t.Samples; Direct=$t.Direct; Indirect=$t.Indirect
                Sampled30sPeriods=$t.Sampled30sPeriods
                ArgumentReads=$a.Args; ArgumentPairs=$a.ArgPairs; ChangedArguments=$a.ArgChanged
                EmptyArguments=$a.Empty; OversizeArguments=$a.Large
                SrvSites=$(if ($a) { $a.Sites.Count })
                WindowReads=$a.Reads; WindowPairs=$a.Pairs; ChangedWindows=$a.Changed
                Interpretation='Times cover the whole program and may overlap. Reads cover only sampled input windows or source arguments before split or clamp.'
            }
        }
    }
)
$summary | Export-Csv -LiteralPath $targets -NoTypeInformation -Encoding UTF8
