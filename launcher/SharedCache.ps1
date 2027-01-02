# Diagnostic analysis runs after exit. SharedCache keeps only keys, never raw
# indices or vertices. A matching key cannot authorize substitution or replay.
. "$PSScriptRoot/Static.ps1"

function Export-PatrickSharedCache {
    [CmdletBinding()]
    param([string]$Session,[string]$StaticRoot,[string]$RunId,[switch]$Publish)
    $ErrorActionPreference = 'Stop'
    $source = Join-Path $Session 'topology.csv'
    $result = Join-Path $Session 'sharedcache-summary.json'
    $details = Join-Path $Session 'sharedcache-candidates.csv'
    foreach ($file in $result,$details) {
        Assert-PlainPath $file
        [IO.File]::Delete($file)
    }
    $summary = [ordered]@{
        Version=1; Status='Missing'; History='Skipped'; PriorDrives=$null; SeenBefore=$null
        Complete=0; VerifiedReturns=0; RepeatedPlans=0; SmallerPlans=0; Shortlisted=0
        IndexBytes=0L; PackedBytes=0L; ReplacedDraws=0; OmittedGroups=0
        Scope='Private index plans reconstructed on a later frame. Byte counts include one copy per shortlisted plan and its ID table. Matches across drives compare digests only. No asset identity, live reuse or measured savings.'
    }
    try {
        # Export-PatrickStatic has already validated all topology rows, including
        # when there are no road or guardrail markers. Reject incomplete surveys.
        $reports = @{}
        foreach ($name in 'geometry','static','topology') {
            $path = Join-Path $Session "$name-summary.json"
            Assert-PlainPath $path
            if (![IO.File]::Exists($path)) { return }
            if ([IO.FileInfo]::new($path).Length -gt 64KB) { throw 'Oversized geometry metadata' }
            $reports[$name] = [IO.File]::ReadAllText($path) | ConvertFrom-Json
        }
        $geo = $reports.geometry
        $top = $reports.topology
        if ($geo.Status -cne 'Valid' -or $geo.Session -cne $RunId -or $geo.DroppedDrawsTotal -ne 0 -or
            $RunId -cnotmatch '^[A-Za-z0-9_-]{1,80}$' -or [long]$geo.FirstUtcMs -le 0 -or
            $reports.static.Status -cnotin 'NoMarkers','NoReference','NoTarget','Compared' -or
            $top.Status -cne 'Observed' -or $top.LostBatches -ne 0 -or $top.Invalid -ne 0 -or $top.Mismatch -ne 0) {
            $summary.Status = 'Incomplete'
            return
        }

        # A new plan can be evicted and observed again without being verified.
        # Count only returns checked against every original index by the worker.
        Assert-PlainPath $source
        $plans = @{}
        $reader = [IO.File]::OpenText($source)
        try {
            if ($reader.BaseStream.Length -gt 64MB) { throw 'Oversized topology stream' }
            $pattern = '^[1-9][0-9]{0,14},[1-9][0-9]{0,4},[a-f0-9]{16},[1-9][0-9]{0,9},[1-9][0-9]{0,4},[01],Complete,[a-f0-9]{64},[1-9][0-9]{0,4},[1-9][0-9]{0,5},[01],0$'
            while ($null -ne ($line = $reader.ReadLine())) {
                if (!$line.Contains(',Complete,')) { continue }
                if ($line -cnotmatch $pattern) { throw 'Malformed complete sample' }
                $summary.Complete++
                $f = $line.Split(',')
                # The worker digest covers family, base, groups and ordered IDs.
                # Keep compact and noncompact observations in separate buckets.
                $key = "$($f[5])/$($f[7])"
                $frame = [int]$f[1]
                if (!$plans.ContainsKey($key)) {
                    if ($plans.Count -ge 32768) { throw 'Too many distinct private plans' }
                    $plans[$key] = [pscustomobject]@{
                        Target="Plan$($f[5])"; Family=$f[2]; Topology=$f[7]; Groups=[long]$f[3]
                        IndexBytes=4*[int]$f[4]; PackedBytes=[int]$f[9]; FirstFrame=$frame
                        VerifiedReturns=0; PriorDrives=$null
                    }
                }
                $plan = $plans[$key]
                if ($plan.Family -cne $f[2] -or $plan.Groups -ne [long]$f[3] -or $plan.IndexBytes -ne 4*[int]$f[4] -or
                    $plan.PackedBytes -ne [int]$f[9] -or $plan.PackedBytes -ne 4*[int]$f[8]+2*[int]$f[4]) {
                    throw 'Inconsistent index digest'
                }
                if ($f[10] -eq '1') {
                    $summary.VerifiedReturns++
                    if ($frame -gt $plan.FirstFrame) { $plan.VerifiedReturns++ }
                }
                $plan.FirstFrame = [math]::Min($frame,$plan.FirstFrame)
            }
            if ($summary.Complete -ne $top.Complete -or $summary.VerifiedReturns -ne $top.VerifiedReturns) {
                throw 'Topology run changed during export'
            }
            $reader.BaseStream.Position = 0
            $digest = (Get-FileHash -InputStream $reader.BaseStream -Algorithm SHA256).Hash
        } finally { $reader.Dispose() }

        $repeated = @($plans.Values | Where-Object { $_.VerifiedReturns -gt 0 })
        $smaller = @($repeated | Where-Object { $_.PackedBytes -lt $_.IndexBytes })
        $summary.Status = 'Observed'
        $summary.RepeatedPlans = $repeated.Count
        $summary.SmallerPlans = $smaller.Count
        $ranked = @($smaller | Sort-Object @{Expression={$_.VerifiedReturns};Descending=$true},
            @{Expression={$_.IndexBytes-$_.PackedBytes};Descending=$true},Topology,Target | Select-Object -First 128)
        $summary.Shortlisted = $ranked.Count
        if (!$ranked.Count) { return }
        foreach ($plan in $ranked) {
            $summary.IndexBytes += $plan.IndexBytes
            $summary.PackedBytes += $plan.PackedBytes
        }
        # Report.ps1 supplies the profile/scale-specific Static directory only
        # for successful Diagnostic sessions. Recovery never publishes history.
        if ($Publish) {
            try {
                Sync-PatrickLeads $StaticRoot $RunId $geo.FirstUtcMs $digest $ranked $summary -SharedCache
                if ($summary.History -eq 'Recorded') {
                    $summary.SeenBefore = @($ranked | Where-Object { $_.PriorDrives -gt 0 }).Count
                }
            } catch {
                $summary.History = 'Unavailable'
                Write-Warning "SharedCache history unchanged. $_"
            }
        }
        $ranked | Export-Csv -LiteralPath $details -NoTypeInformation -Encoding UTF8
    } catch {
        $summary.Status = 'Invalid'
        Write-Warning "SharedCache observation unavailable. $_"
    } finally {
        $summary | ConvertTo-Json | Set-Content -LiteralPath $result -Encoding UTF8
    }
}
