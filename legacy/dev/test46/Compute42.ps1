# Reuse the reduced census only. Keep queue costs at program granularity.
# CPU recording-order overlaps never prove GPU read order or resource version.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$prefix=Join-Path $Output 'test46-'
foreach ($name in 'compute-focus','compute-links','compute-sites') {
    Assert-PlainPath "$prefix$name.csv"
    [IO.File]::Delete("$prefix$name.csv")
}
$profilePath=Join-Path $Output 'active-profile.txt'
Assert-PlainPath $profilePath
if (![IO.File]::Exists($profilePath)) { return }
$meta=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '46' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True') { return }
foreach ($name in 'producers','consumers','census-health','compute-inventory','dependencies','dispatch-evidence','compute-bindings') {
    $path="$prefix$name.csv"
    Assert-PlainPath $path
    if (![IO.File]::Exists($path)) {
        if ($name -in 'dispatch-evidence','compute-bindings') { continue }
        return
    }
    if ([IO.FileInfo]::new($path).Length -gt 64MB) { throw "Oversized reduced $name report" }
}
$health=@{}
foreach ($r in (Import-Csv -LiteralPath "$($prefix)census-health.csv")) {
    if ($r.DependencyStatus -cne 'Observed' -or $r.BadDependencyRows -cne '0') { continue }
    if ($r.Segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,20}\z' -or
        $health.Count -ge 16 -or $health.ContainsKey($r.Segment)) { throw 'Ambiguous manual segment' }
    $health[$r.Segment]=$r
}
$writers=@{}
$hot='39f0e9aeb156a61c','8bbcbda6008eaa37'
foreach ($r in (Import-Csv -LiteralPath "$($prefix)producers.csv")) {
    if (!$health.ContainsKey($r.Segment)) { continue }
    $id="$($r.Segment)/$($r.Queue)/$($r.Program)"
    if ($r.Program -cnotmatch '\A[0-9a-f]{16}\z' -or $r.Queue -cnotin 'Main','Async' -or
        $writers.ContainsKey($id) -or $writers.Count -ge 16384 -or
        $r.MeshPrograms -cnotmatch '\A[0-9]{1,5}\z' -or $r.RemovalProven -cne 'False') {
        throw 'Duplicate or invalid compute producer'
    }
    $writers[$id]=@{
        Info=$r; Hot=$r.Program -cin $hot; Meshes=@{}; Contacts=@{}; Timed=$null
        MeshData=0; Arguments=0; Images=0; Other=0; Overwrites=0; OtherOverwrite=0
        Gpu=0L; Groups=0L; Empty=0L; Unknown=0L; UnresolvedSites=0; OutputSites=0
        SharedReaders=@{}; SameListMesh=@{}; DataMeshes=@{}; StoredMatches=@{}
    }
}
if (!$writers.Count) { return }
foreach ($r in (Import-Csv -LiteralPath "$($prefix)compute-inventory.csv")) {
    $w=$writers["$($r.Segment)/$($r.Queue)/$($r.Program)"]
    if (!$w) { continue }
    if ($w.Timed -or $r.Timed -cnotin 'True','False' -or ($r.Timed -ceq 'True' -and
        ($r.MsPerTimedFrame -cnotmatch '\A[0-9]{1,10}(\.[0-9]{1,12})?\z' -or $r.TimedFrames -cnotmatch '\A[1-9][0-9]{0,8}\z'))) {
        throw 'Ambiguous producer inventory'
    }
    $w.Timed=$r
}
# The consumer report already cross-checks sampled stored draws against both
# gate and static receipts. Link to its mesh family, never to a specific draw.
foreach ($r in (Import-Csv -LiteralPath "$($prefix)consumers.csv")) {
    if (!$health.ContainsKey($r.Segment) -or $r.Mesh -ceq 'All' -or !$r.WriterPrograms) { continue }
    foreach ($hash in $r.WriterPrograms.Split([char]'|')) {
        $w=$writers["$($r.Segment)/$($r.WriterQueue)/$hash"]
        if (!$w -or $r.Mesh -cnotmatch '\A[0-9a-f]{16}\z' -or $w.Meshes.ContainsKey($r.Mesh)) {
            throw 'Duplicate or unpaired mesh consumer'
        }
        $w.Meshes[$r.Mesh]=$r
    }
}
# Census38 emits ASCII, comma-free fields in a fixed order. Stream its small
# aggregate instead of opening millions of raw events or creating PSObjects
# for every unrelated reader.
$header='Segment,Writer,WriterQueue,WriterKind,Reader,ReaderQueue,ReaderKind,Role,Scope,CrossEpoch,Hits,OverlapBytes,Images,Unresolved,Special,Truncated,Evidence'
$pending=$true
$edges=[Collections.Generic.List[object]]::new()
foreach ($line in [IO.File]::ReadLines("$($prefix)dependencies.csv")) {
    if ($pending) {
        if ($line -cne $header) { throw 'Dependency census schema changed' }
        $pending=$false
        continue
    }
    if ($line.Length -gt 1024) { throw 'Oversized dependency row' }
    $d=$line.Split([char]',')
    if ($d.Count -ne 17) { throw 'Truncated dependency row' }
    if ($d[7] -ceq 'Survey' -or $d[3] -cnotin 'Direct','Indirect') { continue }
    $w=$writers[$d[0]+'/'+$d[2]+'/'+$d[1]]
    if (!$w) { continue }
    $overwrite=$d[7] -ceq 'Overwrite'
    $mesh=$d[6] -cin 'Mesh','MeshArgs'
    $target=$d[4]
    $endpoint=$d[5]+'/'+$d[6]+'/'+$target
    $same=$d[8] -ceq 'SameList'
    if ($target -cnotmatch '\A[0-9a-f]{16}\z' -or $d[5] -cnotin 'Main','Async' -or
        $d[7] -cnotin 'Read','Arguments','Counter','Overwrite' -or $d[9] -cnotin '0','1' -or
        $d[8] -cnotin 'SameList','OtherList','OtherEpoch','OtherQueue' -or
        (($d[2] -cne $d[5]) -ne ($d[8] -ceq 'OtherQueue')) -or
        ($d[8] -cne 'OtherQueue' -and (($d[8] -ceq 'OtherEpoch') -ne ($d[9] -ceq '1'))) -or
        $d[10] -cnotmatch '\A[1-9][0-9]{0,17}\z' -or $d[11] -cnotmatch '\A[0-9]{1,20}\z' -or
        $d[12] -cnotmatch '\A[0-9]{1,18}\z' -or ([uint64]$d[11] -eq 0 -and [long]$d[12] -eq 0)) {
        throw 'Invalid recorded overlap'
    }
    $m=$null
    if ($overwrite) {
        if ($same) { $w.Overwrites++ } else { $w.OtherOverwrite++ }
    } elseif (!$mesh) {
        $w.SharedReaders[$endpoint]=$true
        if ($same) { $w.Other++ }
    } else {
        $m=$w.Meshes[$target]
        if (!$m) { throw 'Missing consumer for sampled dependency' }
        $w.Contacts[$target]=$true
        if ($same) {
            $w.SameListMesh[$target]=$true
            if ($d[6] -ceq 'MeshArgs' -or $d[7] -cne 'Read') { $w.Arguments++ }
            else {
                if ([uint64]$d[11] -gt 0) {
                    $w.MeshData++
                    $w.DataMeshes[$target]=$true
                    if ([long]$m.StoredCommandSkips -gt 0) { $w.StoredMatches[$target]=$true }
                }
                if ([long]$d[12] -gt 0) { $w.Images++ }
            }
        }
    }
    # Stash only hot destinations and relevant mesh leads. The complete
    # recording-order graph remains in dependencies.csv.
    if (!$w.Hot -and (!$m -or (!$same -and [long]$m.StoredCommandSkips -le 0 -and
        [long]$m.SealedInputs -le 0 -and $target -cnotin 'ff2afa5e9a460ff0','e2bfb4680f41ceec','f5267481806849cf'))) { continue }
    if ($edges.Count -ge 65536) { throw 'Excessive compute links' }
    $reason=if ($overwrite) { 'Check intervening readers and subresource versions before any rewrite' }
        elseif (!$mesh) { 'Trace the non-mesh consumer through GPU submission' }
        elseif (!$same) { 'Need command-list submission and fence order' }
        elseif ($d[6] -ceq 'MeshArgs' -or $d[7] -cne 'Read') { 'Keep dynamic counts and visibility arguments live' }
        elseif ([uint64]$d[11] -eq 0) { 'Verify image identity and mip or slice range' }
        else { 'Match written range and version to the exact draw' }
    $edges.Add([pscustomobject][ordered]@{
        Segment=$d[0]; Writer=$d[1]; WriterQueue=$d[2]; WriterKind=$d[3]
        NextProgram=$target; NextQueue=$d[5]; NextKind=$d[6]; Role=$d[7]; Scope=$d[8]
        CrossEpoch=$d[9]; Samples=$d[10]; SummedOverlapBytes=$d[11]; ImageOverlaps=$d[12]
        FamilyStoredSamples=$m.StoredCommandSkips; FamilySealedInputs=$m.SealedInputs
        VersionedRangeVerified=$false; ExactCommandVerified=$false; RemovalProven=$false; FollowUp=$reason
    })
}
if ($pending) { throw 'Missing dependency census header' }

$hardware="$($prefix)dispatch-evidence.csv"
if ([IO.File]::Exists($hardware)) {
    foreach ($r in (Import-Csv -LiteralPath $hardware)) {
        $w=$writers["$($r.Segment)/$($r.Queue)/$($r.Program)"]
        if (!$w -or $r.Queue -cne 'Main' -or $health[$r.Segment].HardwareStatus -cne 'Observed') { continue }
        foreach ($field in 'GpuSamples','EmptySamples','ExactGroupsInSamples','UnknownSamples') {
            if ($r.$field -cnotmatch '\A[0-9]{1,16}\z') { throw 'Invalid hardware statistic' }
        }
        if ([long]$r.EmptySamples -gt [long]$r.GpuSamples -or [long]$r.UnknownSamples -gt [long]$r.GpuSamples) {
            throw 'Invalid hardware sample count'
        }
        $w.Gpu+=[long]$r.GpuSamples
        $w.Groups+=[long]$r.ExactGroupsInSamples
        $w.Empty+=[long]$r.EmptySamples
        $w.Unknown+=[long]$r.UnknownSamples
    }
}
$bindings="$($prefix)compute-bindings.csv"
$sites=@(if ([IO.File]::Exists($bindings)) {
    foreach ($r in (Import-Csv -LiteralPath $bindings)) {
        $w=$writers["$($r.Segment)/$($r.Queue)/$($r.Program)"]
        if (!$w -or $health[$r.Segment].BindingStatus -cne 'Observed') { continue }
        $missing=$r.Status -cnotin 'Image','Buffer','Root','Bound'
        if ($missing) { $w.UnresolvedSites++ }
        if ($r.Write -ceq '1') { $w.OutputSites++ }
        if (!$missing -and $r.Write -cne '1' -and $r.Binding -cnotin 'Counter','Arguments') { continue }
        $need=if ($r.Status -ceq 'PlacedEventImage') { 'Trace placed image and alias lifetime at dispatch' }
            elseif ($missing) { 'Resolve this binding before testing equivalence' }
            elseif ($r.Binding -cin 'Counter','Arguments') { 'Track the live argument writer and exact count' }
            elseif ($r.Status -ceq 'Image') { 'Match resource version and every consumed subresource' }
            else { 'Trace byte intervals and intervening GPU writes' }
        [pscustomobject][ordered]@{
            Segment=$r.Segment; Program=$r.Program; Queue=$r.Queue; Kind=$r.Kind
            Binding=$r.Binding; Slot=$r.Slot; Dword=$r.Dword; Write=$r.Write; Status=$r.Status
            Missing=$missing; Bytes=$r.Bytes; Width=$r.Width; Height=$r.Height; FirstMip=$r.FirstMip
            MipCount=$r.MipCount; FirstSlice=$r.FirstSlice; SliceCount=$r.SliceCount; Samples=$r.Samples
            ChangedResource=$r.ChangedResource; SameResource=$r.SameResource; FirstEpoch=$r.FirstEpoch
            LastEpoch=$r.LastEpoch; VersionVerified=$false; FollowUp=$need
        }
    }
})
$summary=@(foreach ($w in $writers.Values) {
    $p=$w.Info
    if ($w.Contacts.Count -ne [int]$p.MeshPrograms -or $w.Meshes.Count -ne $w.Contacts.Count -or
        $w.SameListMesh.Count -ne [int]$p.SameListMeshPrograms -or $w.SharedReaders.Count -ne [int]$p.OtherReaderGroups) {
        throw 'Producer and consumer census disagree'
    }
    $probe=if ($w.StoredMatches.Count) { 'Trace specific stored command and exact written range' }
        elseif ($w.Hot -and !$w.SharedReaders.Count -and !$w.Contacts.Count -and $w.Overwrites) {
            'Trace possible overwritten outputs through all readers and GPU barriers'
        } elseif ($w.Hot -and $w.SharedReaders.Count) { 'Inspect other passes before trying to fuse or remove outputs' }
        elseif ($w.MeshData) { 'Verify the geometry bytes, allocation generation and draw' }
        elseif ($w.Arguments) { 'Map indirect visibility and count generation separately' }
        else { 'Reconstruct queue submission order and actual views' }
    $missing=[Collections.Generic.List[string]]::new()
    if ($p.BindingEvidence -cne 'Sampled') { $missing.Add('Unresolved bindings') }
    if ($w.SharedReaders.Count) { $missing.Add('Other readers') }
    if ($w.Meshes.Count -gt 1) { $missing.Add('Shared across meshes') }
    if ($w.Arguments) { $missing.Add('Live arguments or counters') }
    if (!$w.MeshData) { $missing.Add('No same-list mesh data overlap') }
    if (!$w.StoredMatches.Count) { $missing.Add('No corresponding stored family on a same-list data link') }
    if ($health[$p.Segment].DetailLossCumulative -ne '0') { $missing.Add('Incomplete census') }
    $missing.Add('Versioned byte or subresource ranges')
    $missing.Add('Exact submission, draw and side effects')
    [pscustomobject][ordered]@{
        Segment=$p.Segment; Queue=$p.Queue; Program=$p.Program; Focus=$p.Focus
        WholeProgramMsPerFrame=$p.WholeProgramMsPerFrame; TimedFrames=$w.Timed.TimedFrames
        Shape=$w.Timed.ShapeHints; TimedQueuePct=$w.Timed.QueueComputePct
        GpuSamples=if ($w.Gpu) { $w.Gpu }; EmptyGpuSamples=if ($w.Gpu) { $w.Empty } else { $null }
        MeanGroupsInGpuSamples=if ($w.Gpu -and !$w.Unknown) { [math]::Round($w.Groups/$w.Gpu,3) } else { $null }
        BindingEvidence=$p.BindingEvidence; BindingIssue=$p.UnresolvedIssue
        UnresolvedSiteRows=$w.UnresolvedSites; OutputSiteRows=$w.OutputSites
        MeshPrograms=$w.Contacts.Count; NonMeshReaderGroups=$w.SharedReaders.Count
        SameListMeshBufferRows=$w.MeshData; SameListMeshImageRows=$w.Images
        SameListControlRows=$w.Arguments; SameListOtherReads=$w.Other
        SameListOverwriteRows=$w.Overwrites; OtherOverwriteRows=$w.OtherOverwrite
        SameListMeshBufferPrograms=$w.DataMeshes.Count
        StoredFamiliesWithBufferOverlap=$w.StoredMatches.Count
        EvidenceGaps=($missing -join ' | '); NextProbe=$probe; RemovalProven=$false; AttributedSavedMs=$null
        Scope='Recording-order overlap by shader family. GPU samples are per program. Time includes all calls on this queue.'
    }
})
# Validate before emitting. Never assign a producer's GPU cost to each mesh.
if ($summary.Count) {
    $summary | Sort-Object Segment,Queue,@{e={ [double]$_.WholeProgramMsPerFrame };Descending=$true},Program |
        Export-Csv -LiteralPath "$($prefix)compute-focus.csv" -NoTypeInformation -Encoding UTF8
}
if ($edges.Count) { $edges | Export-Csv -LiteralPath "$($prefix)compute-links.csv" -NoTypeInformation -Encoding UTF8 }
if ($sites.Count) { $sites | Export-Csv -LiteralPath "$($prefix)compute-sites.csv" -NoTypeInformation -Encoding UTF8 }
foreach ($r in $summary) {
    if ($r.Program -cin $hot) {
        Write-Host "Patrick Compute    $($r.Segment)    $($r.Queue) $($r.Program)    $($r.WholeProgramMsPerFrame) ms/program per frame    $($r.NextProbe)"
    }
}
