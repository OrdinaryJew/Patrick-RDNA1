# Diagnostic only. A shader family can include many surfaces. Marker proximity
# never establishes a visible object, invariant source data or a safe draw skip.
. "$PSScriptRoot\Storage.ps1"

function Get-PatrickViewWindows([string]$Report) {
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $path = Join-Path $Report 'events.csv'
    if (![IO.File]::Exists($path)) { return }
    Assert-PlainPath $path
    if ([IO.FileInfo]::new($path).Length -gt 64KB) { throw 'Oversized events.csv' }
    $rows = [IO.File]::ReadAllLines($path)
    if ($rows[0] -cne 'Event,QPC,UTC') { throw 'Unexpected events.csv header' }
    $anchorFile = Join-Path $Report 'opening-anchor.csv'
    $anchor = $null
    if ([IO.File]::Exists($anchorFile)) {
        Assert-PlainPath $anchorFile
        if ([IO.FileInfo]::new($anchorFile).Length -gt 1KB) { throw 'Oversized timing anchor' }
        $anchor = Import-Csv -LiteralPath $anchorFile
        if (!$anchor -or $anchor -is [array] -or [long]$anchor.Frequency -le 0 -or [long]$anchor.QPC -le 0) {
            throw 'Invalid timing anchor'
        }
        $epoch = [datetimeoffset]::Parse($anchor.UTC,$inv).ToUnixTimeMilliseconds()
    }
    $previous = $null
    $lastQpc = $lastMs = 0L
    $number = 0
    for ($i=1; $i -lt $rows.Length; $i++) {
        if ($rows[$i] -cnotmatch '^(Focus|Lighting|Shadow|Geometry|Stutter|Road|Guardrail|Reference),([1-9][0-9]{0,18}),([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]{1,7})?Z)$') {
            throw "Malformed event at line $($i+1)"
        }
        $label = $Matches[1]
        $qpc = [long]$Matches[2]
        $ms = [datetimeoffset]::Parse($Matches[3],$inv).ToUnixTimeMilliseconds()
        if ($qpc -le $lastQpc -or $ms -lt $lastMs) { throw 'Non-monotonic event clock' }
        if ($anchor) {
            $elapsed = ($qpc - [long]$anchor.QPC) * 1000.0 / [long]$anchor.Frequency
            if ($elapsed -lt 0 -or [math]::Abs($ms-$epoch-$elapsed) -gt 500) { throw 'Marker clock drift exceeds 500 ms' }
        }
        $lastQpc = $qpc
        $lastMs = $ms
        if ($label -cnotin 'Road','Guardrail','Reference') { continue }
        $number++
        if ($number -gt 128) { throw 'Too many view markers' }
        $view = [pscustomobject]@{
            Marker=$number; Event=$label; UtcMs=$ms; Status='Pending'
            Before=0; After=0; Frames=@{}; Families=@{}; Draws=0L; Cutoff=0L
        }
        # Half-open windows [marker-4000, marker+4000). Discard both
        # neighbors if their views overlap, even if they use the same label.
        if ($previous -and $ms - $previous.UtcMs -lt 8000) {
            $view.Status = 'Overlap'
            $previous.Status = 'Overlap'
        }
        $previous = $view
        $view
    }
}

# Keep only the best 128 (label, family) leads per drive. The file is a bounded
# discovery history, separate from the shader and pipeline caches.
function Sync-PatrickLeads([string]$Root,[string]$RunId,[long]$Start,[string]$Digest,$Leads,$Summary,[switch]$Topology,[switch]$SharedCache) {
    $name = if ($Topology) { 'topology-leads-v1.json' } else { 'view-leads-v1.json' }
    $pattern = if ($Topology) { '^(Road|Guardrail)/[a-f0-9]{16}/[a-f0-9]{64}$' } else { '^(Road|Guardrail)/[a-f0-9]{16}$' }
    if ($SharedCache) {
        $Topology = $true
        $name = 'sharedcache-leads-v1.json'
        $pattern = '^Plan[01]/[a-f0-9]{16}/[a-f0-9]{64}$'
    }
    $path = Join-Path $Root $name
    foreach ($file in $path,"$path.lock") { Assert-PlainPath $file }
    [void](New-PatrickFolder $Root)
    $lock = [IO.File]::Open("$path.lock",'OpenOrCreate','ReadWrite','None')
    $tmp = "$path.$([guid]::NewGuid().ToString('N')).tmp"
    try {
        $records = @()
        $ids = @{}
        $digests = @{}
        if ([IO.File]::Exists($path)) {
            if ([IO.FileInfo]::new($path).Length -gt 512KB) { throw 'Oversized view history' }
            $old = [IO.File]::ReadAllText($path) | ConvertFrom-Json
            if ($old.Version -ne 1 -or $old.Runs -isnot [array] -or $old.Runs.Count -gt 32) { throw 'Invalid view history' }
            foreach ($run in $old.Runs) {
                if ($run.Id -isnot [string] -or $run.Id -cnotmatch '^[A-Za-z0-9_-]{1,80}$' -or
                    $run.Digest -isnot [string] -or $run.Digest -cnotmatch '^[A-F0-9]{64}$' -or
                    [string]$run.Start -cnotmatch '^[1-9][0-9]{0,14}$' -or $run.Keys -isnot [array] -or
                    $run.Keys.Count -gt 128 -or $ids.ContainsKey($run.Id) -or $digests.ContainsKey($run.Digest)) {
                    throw 'Invalid or duplicated view history record'
                }
                $ids[$run.Id] = $true
                $digests[$run.Digest] = $true
                $seen = @{}
                foreach ($k in $run.Keys) {
                    if ($k -isnot [string] -or $k -cnotmatch $pattern -or $seen.ContainsKey($k)) {
                        throw 'Invalid view history key'
                    }
                    $seen[$k] = $true
                }
                if ($run.Id -eq $RunId -or $run.Digest -eq $Digest) {
                    if ($run.Id -ne $RunId -or $run.Digest -ne $Digest -or [long]$run.Start -ne $Start) {
                        throw 'Reused run ID or duplicate capture'
                    }
                    continue
                }
                $records += [pscustomobject]@{Id=$run.Id;Start=[long]$run.Start;Digest=$run.Digest;Keys=$run.Keys}
            }
        }
        $keys = @()
        foreach ($lead in $Leads) {
            $id = "$($lead.Target)/$($lead.Family)"
            if ($Topology) { $id += "/$($lead.Topology)" }
            if ($keys -notcontains $id) { $keys += $id }
            if ($keys.Count -eq 128) { break }
        }
        $records += [pscustomobject]@{Id=$RunId;Start=$Start;Digest=$Digest;Keys=$keys}
        $latest = @($records | Sort-Object @{Expression={$_.Start};Descending=$true},Id | Select-Object -First 32)
        if ($latest.Id -notcontains $RunId) { $Summary.History='OutsideWindow'; return }
        $json = [ordered]@{Version=1;Runs=$latest} | ConvertTo-Json -Depth 5 -Compress
        [IO.File]::WriteAllText($tmp,$json)
        if ([IO.File]::Exists($path)) {
            [IO.File]::Replace($tmp,$path,[System.Management.Automation.Language.NullString]::Value)
        } else { [IO.File]::Move($tmp,$path) }
        $Summary.History = 'Recorded'
        $Summary.PriorDrives = 0
        $prior = @{}
        foreach ($run in $latest) {
            if ($run.Start -ge $Start) { continue }
            $Summary.PriorDrives++
            foreach ($k in $run.Keys) { $prior[$k]++ }
        }
        foreach ($lead in $Leads) {
            $id = "$($lead.Target)/$($lead.Family)"
            if ($Topology) { $id += "/$($lead.Topology)" }
            $lead.PriorDrives = [int]$prior[$id]
        }
    } finally {
        $lock.Dispose()
        [IO.File]::Delete($tmp)
    }
}

function Read-PatrickFamilies([string]$Source,$Geometry,$Views,$Summary) {
    $header = 'UtcMs,Frame,Family,Path,Dispatch,Phase3Class,DepthCommutative,GroupBytes,MaxPrimitives,Draws,DirectGroups,IndirectCapSum,ComputeAcross,FullAcross,DroppedDrawsTotal'
    $pattern = '^[1-9][0-9]{0,14},[1-9][0-9]{0,4},[0-9a-f]{16},(arena|indices|fast|expanded),(direct|multi|single),[0-9]{1,3},[01],[0-9]{1,10},[0-9]{1,10},[1-9][0-9]{0,9}(,[0-9]{1,13}){5}$'
    if ([IO.FileInfo]::new($Source).Length -gt 64MB) { throw 'Oversized family stream' }
    # Match the independent layout survey by timestamp and frame number.
    # A partially written frame cannot masquerade as a capped one.
    $frames = @{}
    $raw = Join-Path ([IO.Path]::GetDirectoryName($Source)) 'geometry.csv'
    Assert-PlainPath $raw
    if ([IO.FileInfo]::new($raw).Length -gt 80MB) { throw 'Oversized layout stream' }
    foreach ($row in [IO.File]::ReadLines($raw)) {
        if ($row.StartsWith('UtcMs,')) { continue }
        $parts = $row.Split(',')
        $n = [int]$parts[1]
        if (!$frames.ContainsKey($n)) {
            if ($frames.Count -ge 2048) { throw 'Too many layout frames' }
            $frames[$n] = [long[]]@([long]$parts[0],0,[long]$parts[16])
        }
        $frames[$n][1] += [long]$parts[8]
    }
    if ($frames.Count -ne $Geometry.SampledFrames) { throw 'Layout stream differs from summary' }
    $stream = [IO.File]::OpenRead($Source)
    $reader = $null
    try {
        if (!$stream.Length) { throw 'Empty family stream' }
        $stream.Position = $stream.Length - 1
        if ($stream.ReadByte() -ne 10) { throw 'Incomplete family stream' }
        $stream.Position = 0
        $reader = [IO.StreamReader]::new($stream)
        if ($reader.ReadLine() -cne $header) { throw 'Unexpected families.csv header' }
        $last = $time = $cursor = 0
        $layouts = @{}
        $active = $null
        while ($null -ne ($line = $reader.ReadLine())) {
            if ($line.Length -gt 240 -or $line -cnotmatch $pattern) { throw 'Malformed family row' }
            $f = $line.Split(',')
            $ms = [long]$f[0]
            $frame = [int]$f[1]
            $key = $f[2]
            $draws = [long]$f[9]
            if ($frame -ne $last) {
                if ($frame -lt $last -or $frame -gt 63458 -or $frame % 31 -ne 1 -or $ms -lt $time) {
                    throw 'Invalid family frame order'
                }
                if (!$frames.ContainsKey($frame) -or $frames[$frame][0] -ne $ms) { throw 'Mismatched family frame' }
                if ($last -and $remaining -and $seen.Count -lt 96) { throw 'Missing family records' }
                $remaining = $frames[$frame][1]
                if (!$last) { $Summary.FirstUtcMs = $ms }
                $time = $ms
                $last = $frame
                $Summary.SampledFrames++
                $seen = @{}
                $minimum = [long]::MaxValue
                $active = $null
                while ($cursor -lt $Views.Count -and $ms -ge $Views[$cursor].UtcMs + 4000) { $cursor++ }
                if ($cursor -lt $Views.Count -and $ms -ge $Views[$cursor].UtcMs - 4000 -and $Views[$cursor].Status -eq 'Pending') {
                    $active = $Views[$cursor]
                    $active.Frames[$frame] = @{Ms=$ms;Counts=@{}}
                    if ($ms -lt $active.UtcMs) { $active.Before++ } else { $active.After++ }
                }
            }
            if ($ms -ne $time -or $seen.ContainsKey($key) -or $seen.Count -ge 96 -or [long]$f[14] -ne $frames[$frame][2] -or
                [long]$f[12] -gt $draws -or [long]$f[13] -gt $draws -or [int]$f[5] -gt 255 -or
                [long]$f[7] -gt [uint32]::MaxValue -or [long]$f[8] -gt [uint32]::MaxValue -or
                ($f[4] -eq 'direct' -and ([long]$f[10] -lt $draws -or [long]$f[11])) -or
                ($f[4] -ne 'direct' -and [long]$f[10])) { throw 'Inconsistent family sample' }
            $layout = $f[3..8] -join '/'
            if ($layouts.ContainsKey($key) -and $layouts[$key] -cne $layout) { throw 'Family layout changed' }
            $layouts[$key] = $layout
            if ($layouts.Count -gt 8192) { throw 'Too many distinct families' }
            $seen[$key] = $true
            $minimum = [Math]::Min($minimum,$draws)
            $remaining -= $draws
            if ($remaining -lt 0) { throw 'Excess family draws' }
            $Summary.CapturedDraws += $draws
            if ($seen.Count -eq 96) {
                $Summary.CappedFrames++
                # The native map admits up to 4096 families. Beyond the top
                # 96, another 4000 draws are needed before that map can fill.
                # Reserve any excess as possibly belonging to a single family.
                $cutoff = [math]::Min($minimum,$remaining)
                if ($remaining -gt 4000) { $cutoff = [math]::Max($cutoff,($remaining - 4000L)) }
                if ($active) { $active.Cutoff += $cutoff }
            }
            if (!$active) { continue }
            $active.Draws += $draws
            $active.Frames[$frame].Counts[$key] = $draws
            if (!$active.Families.ContainsKey($key)) { $active.Families[$key] = [long[]]::new(7) }
            $counts = $active.Families[$key]
            $counts[0]++
            for ($i=1; $i -le 5; $i++) { $counts[$i] += [long]$f[$i+8] }
            if ($seen.Count -eq 96) {
                # Subtract the missing-family allowance for families actually present.
                foreach ($k in $seen.Keys) { $active.Families[$k][6] += $cutoff }
            }
        }
        $Summary.TotalDraws = [long]$Geometry.Draws
        if (!$last -or ($remaining -and $seen.Count -lt 96) -or $Summary.FirstUtcMs -ne $Geometry.FirstUtcMs -or $time -ne $Geometry.LastUtcMs -or
            $Summary.SampledFrames -ne $Geometry.SampledFrames -or $Summary.CapturedDraws -gt $Summary.TotalDraws -or
            (!$Summary.CappedFrames -and $Summary.CapturedDraws -ne $Summary.TotalDraws)) {
            throw 'Family stream does not cover the geometry survey'
        }
        $Summary.CoveragePct = [math]::Round(100.0*$Summary.CapturedDraws/$Summary.TotalDraws,3)
        foreach ($view in $Views) {
            if ($view.Status -eq 'Overlap') { continue }
            $view.Status = if ($view.Before -and $view.After -and $view.Before+$view.After -ge 3 -and
                $view.UtcMs - 4000 -ge $Summary.FirstUtcMs -and $view.UtcMs + 4000 -le $time) { 'Usable' } else { 'Sparse' }
        }
        return $layouts
    } finally {
        if ($reader) { $reader.Dispose() }
        $stream.Dispose()
    }
}

function Export-PatrickStatic {
    [CmdletBinding()]
    param([string]$Session,[string]$Report,[string]$StaticRoot,[string]$RunId,[switch]$Publish)
    $ErrorActionPreference = 'Stop'
    $source = Join-Path $Session 'families.csv'
    $geometry = Join-Path $Report 'geometry-summary.json'
    $details = Join-Path $Report 'static-candidates.csv'
    $markers = Join-Path $Report 'static-windows.csv'
    $summaryPath = Join-Path $Report 'static-summary.json'
    foreach ($file in $summaryPath,$markers,$details,"$Report\topology-summary.json","$Report\topology-candidates.csv") {
        Assert-PlainPath $file
        [IO.File]::Delete($file)
    }
    $summary = [ordered]@{
        Version=1; Status='Missing'; DroppedDraws=$null; History='Skipped'; PriorDrives=$null; FirstUtcMs=$null
        SampledFrames=0; CappedFrames=0; CapturedDraws=0L; TotalDraws=0L; CoveragePct=$null
        RoadViews=0; GuardrailViews=0; ReferenceViews=0; ReferenceFrames=0; Leads=0
        Window='Four seconds either side of each marker. Require independent windows with at least three samples spanning the marker.'
        Ranking='Repeated family draws per sampled frame above the reference upper bound. Reference estimates include an allowance for omitted families at the 96-row and 4096-family limits.'
        Scope='Structural families only. Indirect counts are capacity. PriorDrives counts matching target and family leads in earlier retained drives. No asset identity or draw replacement.'
        VerifiedAssets=0; ReplacedDraws=0; OmittedGroups=0
    }
    try {
        if (![IO.File]::Exists($source) -or ![IO.File]::Exists($geometry)) { return }
        $summary.Status = 'Invalid'
        Assert-PlainPath $source
        Assert-PlainPath $geometry
        if ($RunId -cnotmatch '^[A-Za-z0-9_-]{1,80}$' -or [IO.FileInfo]::new($geometry).Length -gt 64KB) { throw 'Invalid survey metadata' }
        $survey = [IO.File]::ReadAllText($geometry) | ConvertFrom-Json
        if ($survey.Status -cne 'Valid' -or $survey.Session -cne $RunId) {
            throw 'Incomplete or mismatched geometry survey'
        }
        $summary.DroppedDraws = [long]$survey.DroppedDrawsTotal
        # Retain local counts even after a queue overflow. Do not advance a
        # candidate or write a cross-run record from an incomplete survey.
        if ($summary.DroppedDraws) { $Publish = $false }
        $views = @(Get-PatrickViewWindows $Report)
        $layouts = Read-PatrickFamilies $source $survey $views $summary
        if (!$views.Count) {
            $summary.Status='NoMarkers'
            Export-PatrickTopology $Session $Report $StaticRoot $RunId @() @() $summary.FirstUtcMs $false
            return
        }
        $views | Select-Object Marker,Event,UtcMs,Status,Before,After,Draws,Cutoff |
            Export-Csv -LiteralPath $markers -NoTypeInformation -Encoding UTF8
        $usable = @($views | Where-Object Status -eq 'Usable')
        $reference = @{}
        $ceiling = 0L
        foreach ($view in $usable) {
            $summary[$view.Event+'Views']++
            if ($view.Event -ne 'Reference') { continue }
            $summary.ReferenceFrames += $view.Before+$view.After
            $ceiling += $view.Cutoff
            foreach ($key in $view.Families.Keys) {
                $v = $view.Families[$key]
                if (!$reference.ContainsKey($key)) { $reference[$key] = [long[]]::new(2) }
                $reference[$key][0] += $v[1]
                $reference[$key][1] += $v[6]
            }
        }
        if (!$summary.RoadViews -and !$summary.GuardrailViews) {
            $summary.Status='NoTarget'
            Export-PatrickTopology $Session $Report $StaticRoot $RunId $usable @() $summary.FirstUtcMs $false
            return
        }
        $summary.Status = if ($summary.DroppedDraws) { 'Partial' } elseif ($summary.ReferenceViews) { 'Compared' } else { 'NoReference' }
        $rows = @(foreach ($view in $usable) {
            if ($view.Event -eq 'Reference') { continue }
            $samples = $view.Before + $view.After
            foreach ($family in $view.Families.Keys) {
                $v = $view.Families[$family]
                $baseline = $upper = $delta = $null
                if ($summary.ReferenceFrames) {
                    $baseline = 0L
                    $upper = $ceiling
                    if ($reference.ContainsKey($family)) {
                        $baseline = $reference[$family][0]
                        $upper += $baseline - $reference[$family][1]
                    }
                    $delta = [Math]::Round($v[1]/[double]$samples - $upper/[double]$summary.ReferenceFrames,5)
                }
                [pscustomobject]@{
                    Marker=$view.Marker; Target=$view.Event; Family=$family; Layout=$layouts[$family]
                    Samples=$samples; PresentSamples=$v[0]; Draws=$v[1]; DirectGroups=$v[2]; IndirectCapSum=$v[3]
                    ComputeAcross=$v[4]; FullAcross=$v[5]; ReferenceSamples=$summary.ReferenceFrames
                    ReferenceDraws=$baseline; ReferenceUpper=$upper; ExcessPerSample=$delta
                    Lead=(!$summary.DroppedDraws -and $v[0] -ge 2 -and $null -ne $delta -and $delta -gt 0); PriorDrives=$null
                }
            }
        })
        $ranked = @($rows | Sort-Object @{Expression={$_.Lead};Descending=$true},@{Expression={$_.ExcessPerSample};Descending=$true},Target,Family,Marker)
        $leads = @($ranked | Where-Object { $_.Lead })
        $summary.Leads = $leads.Count
        if ($Publish -and $summary.Status -eq 'Compared') {
            try {
                $digest = (Get-FileHash -Algorithm SHA256 -LiteralPath $source).Hash
                Sync-PatrickLeads $StaticRoot $RunId $summary.FirstUtcMs $digest $leads $summary
            } catch {
                $summary.History='Unavailable'
                $summary.HistoryError=$_.Exception.Message
                Write-Warning "View history unchanged. $($summary.HistoryError)"
            }
        }
        $ranked | Export-Csv -LiteralPath $details -Encoding UTF8 -NoTypeInformation
        try {
            Export-PatrickTopology $Session $Report $StaticRoot $RunId $usable $leads $summary.FirstUtcMs ($summary.History -eq 'Recorded')
        } catch { Write-Warning "Topology export unavailable. $_" }
    } catch {
        $summary.Status='Invalid'
        $summary.Error=$_.Exception.Message
        Write-Warning "No static comparison. $($summary.Error)"
    } finally {
        $summary | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath $summaryPath -Encoding UTF8
    }
}

# Readbacks arrive in fence completion order. Join only to the exact family and
# sampled frame, and retain the batch timestamp for the marker boundary check.
function Export-PatrickTopology($Session,$Report,$Root,$RunId,$Views,$Leads,$Start,$Publish) {
    $path = Join-Path $Session 'topology.csv'
    $s = [ordered]@{
        Status='Missing'; History='Skipped'; PriorDrives=$null; Complete=0; Empty=0; Outside=0; Invalid=0; Mismatch=0
        LostBatches=0L; Matched=0; Unmatched=0; Candidates=0; VerifiedReturns=0
        Scope='Complete arena draws matching a marked family. VerifiedReturns checks the private index reconstruction within this launch. PriorDrives counts digest matches only. Neither establishes a visible asset or safe replacement.'
    }
    $reader = $null
    try {
        if (![IO.File]::Exists($path)) { return }
        $s.Status = 'Invalid'
        Assert-PlainPath $path
        if ([IO.FileInfo]::new($path).Length -gt 64MB) { throw 'Oversized topology stream' }
        $frames = @{}
        $targets = @{}
        $references = @{}
        $items = @{}
        foreach ($view in $Views) {
            foreach ($frame in $view.Frames.Keys) { $frames[$frame] = $view }
        }
        foreach ($lead in $Leads) { $targets["$($lead.Marker)/$($lead.Family)"] = $lead }
        $header = 'UtcMs,Frame,Family,Groups,Indices,Compacted,Status,Topology,UniqueIds,PackedBytes,VerifiedReturn,LostBatches'
        $pattern = '^[1-9][0-9]{0,14},[1-9][0-9]{0,4},[a-f0-9]{16},[0-9]{1,10},[0-9]{1,10},[01],(Complete|Empty|Invalid|Outside|Mismatch),(?:[a-f0-9]{64})?,[0-9]{1,5},[0-9]{1,6},[01],[0-9]{1,14}$'
        $reader = [IO.File]::OpenText($path)
        $stream = $reader.BaseStream
        if (!$stream.Length) { throw 'Empty topology stream' }
        $stream.Position = $stream.Length - 1
        if ($stream.ReadByte() -ne 10) { throw 'Incomplete topology stream' }
        $stream.Position = 0
        if ($reader.ReadLine() -cne $header) { throw 'Unexpected topology header' }
        $n = 0
        while ($null -ne ($line = $reader.ReadLine())) {
            $n++
            if ($n -gt 262400 -or $line.Length -gt 230 -or $line -cnotmatch $pattern) { throw "Malformed topology row $n" }
            $f = $line.Split(',')
            $ms = [long]$f[0]
            $frame = [int]$f[1]
            $family = $f[2]
            $status = $f[6]
            $digest = $f[7]
            $s[$status]++
            $s.LostBatches = [math]::Max($s.LostBatches,[long]$f[11])
            if ($status -ne 'Complete') {
                if ($digest -or [int]$f[8] -or [int]$f[9] -or [int]$f[10]) { throw 'Incomplete topology carried a digest' }
                continue
            }
            $indices = [long]$f[4]
            $unique = [int]$f[8]
            if (!$digest -or [long]$f[3] -le 0 -or $indices -lt 3 -or $indices -gt 32768 -or $indices%3 -or
                !$unique -or $unique -gt $indices -or [int]$f[9] -ne $unique*4+$indices*2) { throw 'Invalid packed index plan' }
            $s.VerifiedReturns += [int]$f[10]
            $view = $frames[$frame]
            if (!$view -or $ms -lt $view.UtcMs - 4000 -or $ms -ge $view.UtcMs + 4000 -or
                [math]::Abs($ms - $view.Frames[$frame].Ms) -gt 500 -or !$view.Frames[$frame].Counts[$family]) {
                $s.Unmatched++
                continue
            }
            $view.Frames[$frame].Counts[$family]--
            $s.Matched++
            if ($view.Event -eq 'Reference') {
                $references[$digest] = $true
                continue
            }
            $key = "$($view.Marker)/$family"
            $lead = $targets[$key]
            if (!$lead -or !$lead.Layout.StartsWith('arena/')) { continue }
            $key += "/$digest"
            if (!$items.ContainsKey($key)) {
                if ($items.Count -ge 8192) { throw 'Too many distinct marked index plans' }
                $items[$key] = [pscustomobject]@{
                    Marker=$view.Marker; Target=$view.Event; Family=$family; Topology=$digest
                    Groups=[long]$f[3]; Indices=$indices; Compacted=[int]$f[5]; UniqueIds=$unique; PackedBytes=[int]$f[9]
                    Draws=0; VerifiedReturns=0; SeenInReference=$false; PriorDrives=$null
                }
            }
            $item = $items[$key]
            if ($item.Groups -ne [long]$f[3] -or $item.Indices -ne $indices -or $item.UniqueIds -ne $unique -or
                $item.Compacted -ne [int]$f[5]) { throw 'Inconsistent index digest' }
            $item.Draws++
            $item.VerifiedReturns += [int]$f[10]
        }
        $reader.Dispose()
        $reader = $null
        $ranked = @($items.Values | Sort-Object @{Expression={$_.VerifiedReturns};Descending=$true},@{Expression={$_.Draws};Descending=$true},Topology,Marker)
        foreach ($item in $ranked) { $item.SeenInReference = $references.ContainsKey($item.Topology) }
        $selected = @($ranked | Where-Object { !$_.SeenInReference })
        $s.Candidates = $selected.Count
        $s.Status = if ($s.Mismatch -or $s.LostBatches -or $s.Invalid) { 'Partial' } elseif (!$n) { 'Empty' } else { 'Observed' }
        if ($Publish -and $s.Status -eq 'Observed' -and $selected.Count) {
            try {
                $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
                Sync-PatrickLeads $Root $RunId $Start $hash $selected $s -Topology
            } catch {
                $s.History='Unavailable'
                $s.HistoryError=$_.Exception.Message
            }
        }
        if ($ranked.Count) { $ranked | Export-Csv -LiteralPath "$Report\topology-candidates.csv" -NoTypeInformation -Encoding UTF8 }
    } catch {
        $s.Status='Invalid'
        $s.Error=$_.Exception.Message
        Write-Warning "Topology evidence unavailable. $($s.Error)"
    } finally {
        if ($reader) { $reader.Dispose() }
        $s | ConvertTo-Json | Set-Content -LiteralPath "$Report\topology-summary.json" -Encoding UTF8
    }
}
