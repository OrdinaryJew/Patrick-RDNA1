# A mirror tells us about the heap when the CPU recorded the command.
# The resource can still change before execution. Keep GPU versions unknown.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test62-compute-events.csv'
$callsDest=Join-Path $Output 'test62-compute-epochs.csv'
Assert-PlainPath $callsDest
[IO.File]::Delete($callsDest)
Assert-PlainPath $dest
[IO.File]::Delete($dest)
foreach ($name in 'active-profile.txt','test62-capture.csv') {
    $path=Join-Path $Output $name
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
}
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '62' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
    $meta.CoarseGpu -ceq 'True') { return }

$windows=@{}
foreach ($c in (Import-Csv -LiteralPath "$Output\test62-capture.csv")) {
    if ($c.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    $id=$Matches[1]
    if ($windows.ContainsKey($id) -or $windows.Count -ge 16) { throw 'Duplicate or excessive manual segments' }
    $windows[$id]=$null
    if ($c.Mode -ceq 'Diagnostic' -and $c.BenchmarkEligible -ceq 'True' -and $c.ManualComplete -ceq 'True' -and
        $c.ManualEnded -ceq 'True' -and $c.Status -ceq 'Complete') { $windows[$id]=$c.Segment }
}
# Join split interval counts by CPU recording epoch, never by GPU frame.
# More than one call is an investigation lead even when shape and program
# agree. Dispatch arguments and inputs can change between two submissions.
function Read-PatrickEpochs46 {
    $file=Join-Path $Output 'patrick-dispatch46.txt'
    $inventory=Join-Path $Output 'test62-compute-inventory.csv'
    foreach ($path in $file,$inventory) {
        Assert-PlainPath $path
        if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 8MB) { return }
    }
    $programs=@{}
    foreach ($i in (Import-Csv -LiteralPath $inventory)) {
        if ($i.Program -cnotin '39f0e9aeb156a61c','8bbcbda6008eaa37' -or $i.Queue -cne 'Main' -or
            $i.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
        $id=$Matches[1]
        if ($windows[$id] -cne $i.Segment) { continue }
        $key=$id+'/'+$i.Program
        if ($programs.ContainsKey($key) -or $i.CensusDirectCalls -cnotmatch '\A[0-9]{1,12}\z' -or
            $i.CensusIndirectCalls -cnotmatch '\A[0-9]{1,12}\z') { throw 'Invalid main program census' }
        $programs[$key]=[ordered]@{Segment=$i.Segment; Program=$i.Program
            CensusCalls=([long]$i.CensusDirectCalls+[long]$i.CensusIndirectCalls)
            Calls=0L; Submits=0L; ActiveEpochs=0; MultiCallEpochs=0; MultiSubmitEpochs=0
            PeakCalls=0L; PeakSubmits=0L; Status='Missing'; ByEpoch=@{}
            RemovalProven=$false; SavedMs=$null; Scope='CPU recording epochs. Repetition does not establish redundant GPU work.'}
    }
    if (!$programs.Count) { return }
    $reader=[IO.File]::OpenText($file)
    $count=0
    try {
        $stream=$reader.BaseStream
        if (!$stream.Length) { return }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) { throw 'Truncated dispatch epochs' }
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne 'Segment,Program,Epoch,Calls,Submits') { throw 'Unexpected dispatch schema' }
        while ($null -ne ($line=$reader.ReadLine())) {
            $count++
            if ($count -gt 65536 -or $line.Length -gt 96 -or
                $line -cnotmatch '\A[1-9][0-9]{0,19},(?:39f0e9aeb156a61c|8bbcbda6008eaa37),[1-9][0-9]{0,19},[1-9][0-9]{0,8},[0-9]{1,12}\z') { throw 'Invalid dispatch epoch' }
            $f=$line.Split(',')
            $r=$programs[$f[0]+'/'+$f[1]]
            if (!$r) { continue }
            $calls=[long]$f[3]; $submits=[long]$f[4]
            $r.Calls+=$calls; $r.Submits+=$submits
            if (!$r.ByEpoch.ContainsKey($f[2])) { $r.ByEpoch[$f[2]]=@{Calls=0L;Submits=0L} }
            $e=$r.ByEpoch[$f[2]]
            $e.Calls+=$calls; $e.Submits+=$submits
        }
    } finally { $reader.Dispose() }
    $report=foreach ($key in ($programs.Keys | Sort-Object)) {
        $r=$programs[$key]
        $r.ActiveEpochs=$r.ByEpoch.Count
        foreach ($e in $r.ByEpoch.Values) {
            if ($e.Calls -gt 1) { $r.MultiCallEpochs++ }
            if ($e.Submits -gt 1) { $r.MultiSubmitEpochs++ }
            if ($e.Calls -gt $r.PeakCalls) { $r.PeakCalls=$e.Calls }
            if ($e.Submits -gt $r.PeakSubmits) { $r.PeakSubmits=$e.Submits }
        }
        $r.Remove('ByEpoch')
        if ($count -eq 65536) { $r.Status='AtLimit' }
        elseif ($r.Calls) { $r.Status=if ($r.Calls -eq $r.CensusCalls) { 'Paired counts' } else { 'Partial' } }
        [pscustomobject]$r
    }
    $report | Export-Csv -LiteralPath $callsDest -NoTypeInformation -Encoding UTF8
}
try { Read-PatrickEpochs46 } catch { Write-Warning "Compute epoch report unavailable. $($_.Exception.Message)" }
foreach ($name in 'test62-compute-views.csv','patrick-events45.txt') {
    $path=Join-Path $Output $name
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 8MB) { return }
}
$sites=@{}
foreach ($r in (Import-Csv -LiteralPath "$Output\test62-compute-views.csv")) {
    if ($r.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    if ($windows[$Matches[1]] -cne $r.Segment -or $r.Queue -cne 'Main' -or $r.Binding -cne 'SRV' -or
        $r.Write -cne '0' -or !$r.Test59ImageShape) { continue }
    $key="$($r.Segment)/$($r.Program)/$($r.Kind)/$($r.Slot)/$($r.Dword)"
    if ($sites.ContainsKey($key) -or $sites.Count -ge 224 -or $r.VersionVerified -cne 'False' -or
        $r.BindingEvidence -cnotin 'Sampled','Partial','Unavailable') {
        throw 'Ambiguous event binding evidence'
    }
    $available=$r.BindingEvidence -cne 'Unavailable'
    if ($available) {
        if ($r.Observations -cnotmatch '\A[1-9][0-9]{0,8}\z' -or $r.PlacedEventImage -cnotmatch '\A[0-9]{1,9}\z' -or
            [int]$r.PlacedEventImage -gt [int]$r.Observations -or $r.DetailLossCumulative -cnotmatch '\A(?:0|[1-9][0-9]{0,19})\z' -or
            (($r.DetailLossCumulative -ceq '0') -ne ($r.BindingEvidence -ceq 'Sampled'))) {
            throw 'Invalid event census counts or detail loss'
        }
    } elseif ($r.Observations -or $r.PlacedEventImage) { throw 'Unexpected counts on an unavailable binding' }
    $sites[$key]=[ordered]@{
        Segment=$r.Segment; Program=$r.Program; Kind=$r.Kind; Slot=$r.Slot; Dword=$r.Dword
        BindingEvidence=$r.BindingEvidence; DetailLossCumulative=$r.DetailLossCumulative
        CensusSamples=$(if ($available) { [int]$r.Observations })
        CensusEventImages=$(if ($available) { [int]$r.PlacedEventImage })
        CountsMatch=$null
        Coverage='Unsampled'; Samples=0; EventImages=0; HostRecordAndShape=0; DifferentShape=0
        SameBackingAddress=0; MovedSlots=0; ChangedBacking=0; AbsentBacking=0; OtherRecord=0
        Uncertain=0; Drain=0; Mip=0; Retry=0; Release=0; Remake=0; EventShapes=@{}
        TaggedSamples=0; DistinctObjects=0; Classes=@{}; RepeatedObject=0; ChangedObject=0
        SameObjectMovedSlot=0; DifferentObjectMovedSlot=0; RepeatedInEpoch=0; Seen=@{}
        VersionVerified=$false; RemovalProven=$false; SavedMs=$null
        Scope='Object labels cover all sampled views. Event counters overlap. GPU contents and dispatch ordering remain unknown.'
    }
}
if (!$sites.Count) { return }
$file=Join-Path $Output 'patrick-events45.txt'
$header='Segment,Epoch,Program,Kind,Slot,Dword,Status,Mirror,Shape,ResourceChange,EventMask,DeclaredWidth,DeclaredHeight,DeclaredDepth,DeclaredLevels,DeclaredFormat,HostWidth,HostHeight,HostDepth,HostLevels,HostFormat,VersionVerified,ObjectClass,PriorObject'
$reader=[IO.File]::OpenText($file)
$count=0
try {
    $stream=$reader.BaseStream
    if (!$stream.Length) { return }
    [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
    if ($stream.ReadByte() -ne 10) { throw 'Truncated event survey' }
    [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { throw 'Unexpected event survey schema' }
    $grammar='\A[1-9][0-9]{0,19},[0-9]{1,20},(39f0e9aeb156a61c,Direct,0,(424|448|488|584|928)|8bbcbda6008eaa37,Indirect,(0,(192|272|336|344|400|528|568|600)|1,32)),[A-Za-z0-9_]{1,64},(CurrentRecord|NoBacking|Unpublished|DifferentRecord|ChangedDuringRead|Unavailable),(Match|Different|Unknown),(First|Moved|Appeared|Lost|Absent|Same|Changed|Unknown),[0-9]{1,2},([0-9]{1,20},){10}0,(?:0|[1-9][0-9]{0,4}),(?:Unknown|First|Same|Different)\z'
    while ($null -ne ($line=$reader.ReadLine())) {
        $count++
        if ($count -gt 16384 -or $line.Length -gt 512 -or $line -cnotmatch $grammar) { throw 'Invalid event survey row' }
        $v=$line.Split(',')
        $mask=[int]$v[10]
        if ($mask -gt 31 -or ($mask -and $v[9] -cin 'First','Moved','Unknown')) { throw 'Impossible event history' }
        $a=$v[11..15] -join '/'
        $b=$v[16..20] -join '/'
        if ($v[8] -ceq 'Match' -and ($a -cne $b -or $v[7] -cin 'NoBacking','Unavailable','ChangedDuringRead' -or
            $a -match '(^|/)0(/|$)')) { throw 'Invalid matching event shape' }
        $tag=[int]$v[22]
        if ($tag -gt 16384 -or (($tag -eq 0) -ne ($v[23] -ceq 'Unknown')) -or
            ($tag -and ($v[7] -cne 'CurrentRecord' -or $v[8] -cne 'Match')) -or
            ($v[9] -ceq 'First' -and $v[23] -cin 'Same','Different')) { throw 'Impossible resource identity' }
        $segment=$windows[$v[0]]
        if (!$segment) { continue }
        $key=$segment+'/'+($v[2..5] -join '/')
        $r=$sites[$key]
        if (!$r) { continue }
        $r.Samples++
        if ($tag) {
            $r.TaggedSamples++
            $r.Classes[$tag]=$true
            $unique=$v[1]+'/'+$v[22]
            if ($r.Seen.ContainsKey($unique)) { $r.RepeatedInEpoch++ }
            $r.Seen[$unique]=$true
            if ($v[23] -ceq 'Same') {
                $r.RepeatedObject++
                if ($v[9] -ceq 'Moved') { $r.SameObjectMovedSlot++ }
            } elseif ($v[23] -ceq 'Different') {
                $r.ChangedObject++
                if ($v[9] -ceq 'Moved') { $r.DifferentObjectMovedSlot++ }
            }
        }
        if ($v[6] -cne 'PlacedEventImage') { continue }
        $r.EventImages++
        $r.EventShapes[$a]=$true
        if ($v[7] -ceq 'CurrentRecord' -and $v[8] -ceq 'Match') { $r.HostRecordAndShape++ }
        elseif ($v[7] -ceq 'CurrentRecord' -and $v[8] -ceq 'Different') { $r.DifferentShape++ }
        elseif ($v[7] -ceq 'NoBacking') { $r.AbsentBacking++ }
        elseif ($v[7] -cin 'DifferentRecord','Unpublished') { $r.OtherRecord++ }
        else { $r.Uncertain++ }
        if ($v[9] -ceq 'Same') { $r.SameBackingAddress++ }
        if ($v[9] -ceq 'Moved') { $r.MovedSlots++ }
        if ($v[9] -cin 'Appeared','Lost','Changed') { $r.ChangedBacking++ }
        if ($mask -band 1) { $r.Drain++ }
        if ($mask -band 2) { $r.Mip++ }
        if ($mask -band 4) { $r.Retry++ }
        if ($mask -band 8) { $r.Release++ }
        if ($mask -band 16) { $r.Remake++ }
    }
} finally { $reader.Dispose() }
$rows=foreach ($key in ($sites.Keys|Sort-Object)) {
    $s=$sites[$key]
    if ($s.Samples) {
        # Two retained streams can agree after a drop. Report the match
        # independently of the warning about missing census detail.
        if ($s.BindingEvidence -cne 'Unavailable') {
            $s.CountsMatch=($s.Samples -eq $s.CensusSamples -and $s.EventImages -eq $s.CensusEventImages)
        }
        $s.Coverage=if ($count -eq 16384) { 'AtLimit' }
            elseif ($s.BindingEvidence -cne 'Sampled' -or !$s.CountsMatch) { 'Partial' }
            else { 'Paired counts' }
    }
    $s.DistinctObjects=$s.Classes.Count
    $s.Remove('Classes')
    $s.Remove('Seen')
    $s.EventShapes=($s.EventShapes.Keys|Sort-Object) -join '|'
    [pscustomobject]$s
}
$rows|Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
