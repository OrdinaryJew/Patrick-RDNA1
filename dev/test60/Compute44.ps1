# Compare the two expensive Main-queue programs without assigning their
# whole GPU time to individual bindings, overwrites or mesh consumers.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$prefix=Join-Path $Output 'test60-'
foreach ($name in 'compute-hot','compute-views') {
    Assert-PlainPath "$prefix$name.csv"
    [IO.File]::Delete("$prefix$name.csv")
}
$profile=Join-Path $Output 'active-profile.txt'
Assert-PlainPath $profile
if (![IO.File]::Exists($profile)) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '60' -or $meta.CaptureMode -cne 'Diagnostic' -or
    $meta.ProfileGpu -cne 'True' -or $meta.CoarseGpu -ceq 'True') { return }
foreach ($name in 'compute-inventory','compute-bindings','compute-focus','census-health','capture') {
    $path="$prefix$name.csv"
    Assert-PlainPath $path
    if (![IO.File]::Exists($path)) {
        if ($name -eq 'compute-inventory') { return }
        continue
    }
    if ([IO.FileInfo]::new($path).Length -gt 32MB) { throw "Oversized $name report" }
}

# Test 59 had 1,927 timed frames and no detail loss in the binding census.
# Match prior slot and image shape separately. Other images in the same
# slot cannot establish resolution of the previously unobserved view.
$baseline=@{
    '39f0e9aeb156a61c'=@{
        Ms=6.928741; Shape='direct 2040x1x1'; Kind='Direct'; Views=2470; Missing=148
        Shapes=@{
            '0/424'='Texture2D/1024/1024/1/9/83'
            '0/448'='Texture2D/1/1/1/1/28'
            '0/488'='Texture2D/1/1/1/1/30'
            '0/584'='Texture2D/1/1/1/1/28'
            '0/928'='Texture2D/1/1/1/1/28'
        }
        Placed=@{'0/424'=65;'0/448'=6;'0/488'=6;'0/584'=65;'0/928'=6}
    }
    '8bbcbda6008eaa37'=@{
        Ms=2.990558; Shape='indirect max1'; Kind='Indirect'; Views=3392; Missing=384
        Shapes=@{
            '0/192'='Texture3D/128/128/128/8/83'
            '0/272'='Texture2D/8/256/1/1/29'
            '0/336'='Texture2D/1/1/1/1/28'
            '0/344'='Texture3D/32/32/32/6/61'
            '0/400'='Texture2D/1/1/1/1/28'
            '0/528'='Texture2D/1024/2048/1/12/95'
            '0/568'='Texture2D/1/1/1/1/30'
            '0/600'='Texture2D/64/64/32/1/56'
            '1/32'='Texture2D/1/1/1/1/28'
        }
        Placed=@{'0/192'=64;'0/272'=64;'0/336'=26;'0/344'=64;'0/400'=26;'0/528'=64;'0/568'=6;'0/600'=64;'1/32'=6}
    }
}
$segments=@{}
foreach ($name in 'capture','census-health') {
    if (![IO.File]::Exists("$prefix$name.csv")) { continue }
    foreach ($r in (Import-Csv -LiteralPath "$prefix$name.csv")) {
        if ($r.Segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,20}\z') { continue }
        $id="$name/$($r.Segment)"
        if ($segments.ContainsKey($id) -or $segments.Count -ge 32) { throw 'Ambiguous manual capture' }
        $segments[$id]=$r
    }
}
$programs=@{}
foreach ($r in (Import-Csv -LiteralPath "$($prefix)compute-inventory.csv")) {
    if ($r.Queue -cne 'Main' -or $r.Program -cnotin $baseline.Keys -or
        $r.Segment -cnotmatch '\AManual[0-9]{1,6}-[0-9]{1,20}\z') { continue }
    $id="$($r.Segment)/$($r.Program)"
    if ($programs.ContainsKey($id) -or $programs.Count -ge 32 -or $r.Timed -cnotin 'True','False' -or
        ($r.Timed -ceq 'True' -and ($r.TimedFrames -cnotmatch '\A[1-9][0-9]{0,8}\z' -or
        $r.MsPerTimedFrame -cnotmatch '\A[0-9]{1,9}(\.[0-9]{1,12})?\z'))) { throw 'Invalid hot program inventory' }
    $h=$segments["census-health/$($r.Segment)"]
    # DetailLoss is a process-wide counter shared by the sampled commands
    # and the dependency graph. Keep intact rows, but qualify the entire
    # sample if detail was lost anywhere. Never infer which site was lost.
    $programs[$id]=@{
        Info=$r; Focus=$null; Sites=@{}; Total=0L; Root=0L; Resolved=0L; Placed=0L
        DetailLoss=$h.DetailLossCumulative
        Readable=($h.BindingStatus -ceq 'Observed' -and $h.BadBindingRows -ceq '0' -and
            $h.DetailLossCumulative -cmatch '\A(?:0|[1-9][0-9]{0,19})\z' -and $h.OverflowRows -ceq '0')
    }
}
if (!$programs.Count) { return }
foreach ($name in 'compute-focus','compute-bindings') {
    if (![IO.File]::Exists("$prefix$name.csv")) { continue }
    foreach ($r in (Import-Csv -LiteralPath "$prefix$name.csv")) {
        if ($r.Queue -cne 'Main') { continue }
        $p=$programs["$($r.Segment)/$($r.Program)"]
        if (!$p) { continue }
        if ($name -eq 'compute-focus') {
            if ($p.Focus -or $r.RemovalProven -cne 'False' -or $r.AttributedSavedMs) { throw 'Inconsistent hot producer evidence' }
            $p.Focus=$r
            continue
        }
        if (!$p.Readable -or $r.Kind -cnotin 'Direct','Indirect') { continue }
        if ($r.Samples -cnotmatch '\A[1-9][0-9]{0,8}\z' -or $r.Slot -cnotmatch '\A[0-9]{1,10}\z' -or
            $r.Dword -cnotmatch '\A[0-9]{1,10}\z' -or $r.Write -cnotin '0','1' -or
            $r.Binding -cnotmatch '\A[A-Za-z0-9_]{1,64}\z' -or $r.Status -cnotmatch '\A[A-Za-z0-9_]{1,64}\z' -or
            $r.ChangedResource -cnotmatch '\A[0-9]{1,9}\z' -or [long]$r.ChangedResource -gt [long]$r.Samples) {
            throw 'Invalid hot binding sample'
        }
        $n=[long]$r.Samples
        $p.Total+=$n
        if ($r.Status -ceq 'Root') { $p.Root+=$n; continue }
        $key="$($r.Kind)/$($r.Binding)/$($r.Slot)/$($r.Dword)/$($r.Write)"
        if (!$p.Sites.ContainsKey($key)) {
            if ($p.Sites.Count -ge 2048) { throw 'Excessive binding sites' }
            $p.Sites[$key]=@{Total=0L;Resolved=0L;Placed=0L;Changed=0L;Status=@{};Matched=0L;MatchedImage=0L}
        }
        $s=$p.Sites[$key]
        $s.Total+=$n
        $s.Changed+=[long]$r.ChangedResource
        $s.Status[$r.Status]=$true
        # A slot can alternate between a normal view and a 1x1 image.
        # Distinguish the historical failing shape from other uses of the slot.
        $b=$baseline[$r.Program]
        if ($r.Kind -ceq $b.Kind -and $r.Binding -ceq 'SRV' -and $r.Write -ceq '0') {
            $shape=($r.Dimension,$r.Width,$r.Height,$r.DepthOrArray,$r.Levels,$r.Format) -join '/'
            if ($shape -ceq $b.Shapes["$($r.Slot)/$($r.Dword)"]) {
                $s.Matched+=$n
                if ($r.Status -ceq 'Image') { $s.MatchedImage+=$n }
            }
        }
        if ($r.Status -cin 'Buffer','Image','Bound') { $s.Resolved+=$n; $p.Resolved+=$n }
        if ($r.Status -ceq 'PlacedEventImage') { $s.Placed+=$n; $p.Placed+=$n }
    }
}

$views=[Collections.Generic.List[object]]::new()
$hot=@(foreach ($id in ($programs.Keys | Sort-Object)) {
    $p=$programs[$id]
    $r=$p.Info
    $b=$baseline[$r.Program]
    $capture=$segments["capture/$($r.Segment)"]
    $timed=$r.Timed -ceq 'True'
    $status=if (!$timed) { 'Untimed' }
        elseif ($capture.Mode -cne 'Diagnostic' -or $capture.ManualComplete -cne 'True' -or
            $capture.BenchmarkEligible -cne 'True') { 'Incomplete capture' }
        elseif ($meta.Scene -cne 'Driving' -or $meta.Compute40 -cne 'Candidate' -or $r.ShapeHints -cne $b.Shape) { 'Different workload' }
        else { 'Historical only' }
    $observed=$p.Readable -and $p.Total -gt 0
    if ($observed -and ($r.BindingObservations -cne [string]$p.Total -or
        $r.ResolvedViewObservations -cne [string]$p.Resolved)) { throw 'Hot binding observations do not match inventory' }
    $evidence=if (!$observed) { 'Unavailable' } elseif ($p.DetailLoss -cne '0') { 'Partial' } else { 'Sampled' }
    $sampled=0; $resolved=0; $mixed=0; $shapesSeen=0; $shapesResolved=0; $writing=0; $missingSites=0
    $keys=@{}
    foreach ($key in $p.Sites.Keys) { $keys[$key]=0 }
    foreach ($key in $b.Placed.Keys) { $keys["$($b.Kind)/SRV/$key/0"]=$b.Placed[$key] }
    foreach ($key in ($keys.Keys | Sort-Object)) {
        $k=$key.Split([char]'/')
        $s=$p.Sites[$key]
        $old=$keys[$key]
        $tracked=($k[0] -ceq $b.Kind -and $k[1] -ceq 'SRV' -and $k[4] -eq '0' -and
            $b.Placed.ContainsKey("$($k[2])/$($k[3])"))
        $state=if (!$s) { 'Unsampled' }
            elseif ($s.Resolved -eq $s.Total -and $evidence -ceq 'Partial') { 'Partial' }
            elseif ($s.Resolved -eq $s.Total) { 'Resolved in sample' }
            elseif ($s.Resolved) { 'Mixed' } else { 'Unresolved' }
        if ($s) {
            if ($k[4] -eq '1') { $writing++ }
            if ($s.Resolved -lt $s.Total) { $missingSites++ }
            if ($old) {
                $sampled++
                if ($s.Matched) {
                    $shapesSeen++
                    if ($evidence -ceq 'Sampled' -and $s.MatchedImage -eq $s.Matched) { $shapesResolved++ }
                }
                if ($state -ceq 'Resolved in sample') { $resolved++ } elseif ($state -ceq 'Mixed') { $mixed++ }
            }
        }
        if (!$tracked -and $k[4] -eq '0' -and $s.Total -eq $s.Resolved) { continue }
        $views.Add([pscustomobject][ordered]@{
            Segment=$r.Segment; Queue='Main'; Program=$r.Program; Kind=$k[0]; Binding=$k[1]; Slot=$k[2]; Dword=$k[3]; Write=$k[4]
            Test59ImageShape=$(if ($tracked) { $b.Shapes["$($k[2])/$($k[3])"] })
            MatchingShapeSamples=$(if ($tracked -and $s) { $s.Matched })
            MatchingShapeImageResolutions=$(if ($tracked -and $s) { $s.MatchedImage })
            Test59PlacedSamples=$(if ($tracked) { $old }); CurrentState=$state; Observations=$s.Total
            Resolved=$s.Resolved; PlacedEventImage=$s.Placed; ChangedResource=$s.Changed
            BindingEvidence=$(if ($s) { $evidence } else { 'Unavailable' })
            DetailLossCumulative=$(if ($p.Readable) { $p.DetailLoss })
            Statuses=$(if ($s) { ($s.Status.Keys | Sort-Object) -join '|' })
            VersionVerified=$false
        })
    }
    $n=$p.Total-$p.Root
    [pscustomobject][ordered]@{
        Segment=$r.Segment; Queue='Main'; Program=$r.Program; Shape=$r.ShapeHints; Compare=$status
        TimedFrames=$(if ($timed) { $r.TimedFrames }); MsPerTimedFrame=$(if ($timed) { $r.MsPerTimedFrame })
        Test59MsPerTimedFrame=$b.Ms; CurrentMinusTest59Ms=$(if ($status -ceq 'Historical only') {
            [math]::Round(([double]$r.MsPerTimedFrame-$b.Ms),6)
        })
        QueueComputePct=$r.QueueComputePct; PeakWindowMsPerFrame=$r.PeakWindowMsPerFrame
        MeanGroupsInGpuSamples=$p.Focus.MeanGroupsInGpuSamples; GpuSamples=$p.Focus.GpuSamples
        NonMeshReaderGroups=$p.Focus.NonMeshReaderGroups; SameListOverwriteRows=$p.Focus.SameListOverwriteRows
        BindingEvidence=$evidence; DetailLossCumulative=$(if ($p.Readable) { $p.DetailLoss })
        RootConstants=$(if ($observed) { $p.Root }); ViewObservations=$(if ($observed) { $n })
        MissingViews=$(if ($observed) { $n-$p.Resolved }); PlacedEventImages=$(if ($observed) { $p.Placed })
        MissingViewPct=$(if ($n) { [math]::Round(100*($n-$p.Resolved)/$n,4) })
        Test59MissingViews=$b.Missing; Test59ViewObservations=$b.Views
        Test59MissingViewPct=[math]::Round(100*$b.Missing/$b.Views,4)
        UnresolvedSites=$(if ($observed) { $missingSites }); OutputSites=$(if ($observed) { $writing })
        Test59TrackedSites=$b.Placed.Count; Test59BlockedSites=@($b.Placed.Values | Where-Object { $_ -gt 0 }).Count; PriorSitesSampled=$sampled; PriorSitesFullyResolved=$resolved; PriorSitesMixed=$mixed
        PriorImageShapesObserved=$shapesSeen; PriorImageShapesFullyResolved=$shapesResolved
        RemovalProven=$false; AttributedSavedMs=$null
        Scope='T59 Main reference. Partial counts and rates cover only retained observations. No proof of resource identity or safe removal.'
    }
})
$hot | Export-Csv -LiteralPath "$($prefix)compute-hot.csv" -NoTypeInformation -Encoding UTF8
if ($views.Count) { $views | Export-Csv -LiteralPath "$($prefix)compute-views.csv" -NoTypeInformation -Encoding UTF8 }
