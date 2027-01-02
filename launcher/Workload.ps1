function Get-PatrickReportProfile([string]$Session) {
    $file = [IO.FileInfo]::new((Join-Path $Session 'profile.txt'))
    if ($file.Exists -and $file.Length -le 64 -and !($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        $preset = [IO.File]::ReadAllText($file.FullName).Trim()
        if ($preset -cin 'rdna1','stock_s','stock_x') { return $preset }
    }
    # Older sessions did not record the selector. Never infer it from the current menu.
    return 'Unknown'
}

# Normalize the pinned Navi runtime's periodic tracing reports. These are
# rounded interval rates. Never multiply them into "saved" work or frame counts.
function Export-PatrickWorkload([string]$Session,$Segments) {
    $ErrorActionPreference = 'Stop'
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $mode = [IO.File]::ReadAllText("$Session\mode.txt").Trim()
    if ($mode -cnotin 'Diagnostic','Clean') { return }
    $preset = Get-PatrickReportProfile $Session
    $labels = @{rdna1='RDNA1 Optimized'; stock_s='Series S Native'; stock_x='Series X Native'}
    $consoles = @{rdna1='series-s'; stock_s='series-s'; stock_x='series-x'}
    [IO.File]::Delete("$Session\workload-windows.csv")
    [IO.File]::Delete("$Session\workload.json")
    $windows = [Collections.Generic.List[object]]::new()
    $exitCode = if ([IO.File]::Exists("$Session\exit.txt")) { [IO.File]::ReadAllText("$Session\exit.txt").Trim() }
    $mesh = [ordered]@{
        Emulation=$null; PoolMiB=$null; Slots=$null; ArenaBankMiB=$null; MaxGroupCap=$null
        ReducedCapacity=$false; ClipReports=0; UnparsedClips=0
        ArenaLostGroups=0L; ArenaHitDraws=0L; CapLostGroups=0L
    }
    $failure = $code = $row = $previous = $null
    $lighting = [ordered]@{Preflight=$null; SceneProjection=$null}
    $continuity = [ordered]@{
        TiledLighting=$null; BackBuffers=$null; LastReportedViewBreak=$null
        LoadingNoticeShown=$null; LoadingNoticeCleared=$null; StreamingCache=$null
        LoggedPipelineWaits=0; LongestLoggedWaitMs=$null; LongestWaitEndUtc=$null
        Scope='Runtime messages only. A loading notice does not measure black pixels. View breaks are sampled cumulative counts and only long pipeline waits are logged.'
    }
    $waits = [Collections.Generic.List[object]]::new()
    $world = $fullWait = $worldHeld = $null
    $bad = 0
    $log = "$Session\play.err"
    $hasLog = [IO.File]::Exists($log)
    # Intervals are keyed by the headline in host::Meter. A missing measurement
    # stays null, including graphics/compute queue statistics on Clean drives.
    if ($hasLog) {
        foreach ($raw in [IO.File]::ReadLines($log)) {
            $line = $raw -replace '\x1b\[[0-9;]*m',''
            if ($line -match 'host GPU (device removed|failure:)|device removed(:| before title watchdog)|device removal: collecting DRED') {
                $failure = 'GPU failure'
                if ($line -match '\b0x887a[0-9a-f]{4}\b') { $code = $Matches[0] }
            }
            # Inspect the play process itself. A previous warmup cannot confirm
            # which cached objects the driver accepted on this launch.
            if ($line.Contains('Patrick tiled lighting active')) { $continuity.TiledLighting = $true }
            elseif ($line.Contains('Patrick tiled lighting unavailable')) { $continuity.TiledLighting = $false }
            elseif ($line.Contains('Patrick AMD presentation uses three back buffers')) { $continuity.BackBuffers = 3 }
            elseif ($line.Contains('Patrick FSR view discontinuity') -and $line -match '\bcount=(\d{1,15})\b') {
                $continuity.LastReportedViewBreak = [long]$Matches[1]
            } elseif ($line.Contains('Patrick loading notice') -and $line -match '\bvisible=(true|false)\b') {
                if ($Matches[1] -eq 'true') { $continuity.LoadingNoticeShown = $true }
                else { $continuity.LoadingNoticeCleared = $true }
            } elseif ($line.Contains('dstorage zlib_cache:') -and $line -match 'dstorage zlib_cache: (initialized|loaded|disabled|cannot create directory|cannot be opened|write failed)\b') {
                $continuity.StreamingCache = $Matches[1]
            } elseif ($line.Contains('waited for its pipeline in play') -and $line -match '^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{1,9})?Z)\s.+?in play ms=(\d{1,12})\b') {
                try { $endUtc = [datetimeoffset]::Parse($Matches[1],$inv) }
                catch { $bad++; continue }
                $waits.Add([pscustomobject]@{ End=$endUtc; Ms=[long]$Matches[2] })
                $continuity.LoggedPipelineWaits++
                if ([long]$Matches[2] -gt $continuity.LongestLoggedWaitMs) {
                    $continuity.LongestLoggedWaitMs = [long]$Matches[2]
                    $continuity.LongestWaitEndUtc = $Matches[1]
                }
            } elseif ($line.Contains('Patrick lighting preflight')) {
                if ($line -match '\bmain=(true|false) aux=(true|false) emitters=(true|false) mirror=(true|false) ms=(\d{1,12})\b') {
                    $lighting.Preflight = [ordered]@{
                        Main=$Matches[1] -eq 'true'; Aux=$Matches[2] -eq 'true'
                        Emitters=$Matches[3] -eq 'true'; Mirror=$Matches[4] -eq 'true'
                        ElapsedMs=[long]$Matches[5]
                    }
                } else { $bad++ }
            } elseif ($line.Contains('Patrick ambient resolve uses the scene camera')) {
                if ($line -match '\bclip=(\d+(?:\.\d+)?(?:e[-+]?\d{1,2})?) tan_y=(\d+(?:\.\d+)?(?:e[-+]?\d{1,2})?)(?:\s|$)') {
                    $lighting.SceneProjection = [ordered]@{NearClip=[double]::Parse($Matches[1],$inv); TanHalfFovY=[double]::Parse($Matches[2],$inv)}
                } else { $bad++ }
            } elseif ($line.Contains('pipelines: draws and dispatches wait for every pipeline being made')) {
                if ($line -match '\bon=(true|false)\b') { $fullWait = $Matches[1] -eq 'true' } else { $bad++ }
            } elseif ($line.Contains('render phases go on while the queue is made beside it')) {
                $worldHeld = $false
            } elseif ($line.Contains('render phases are built, it was held until every queued pipeline was made')) {
                $worldHeld = $true
                if ($line -match '\bqueued_at_its_start=(\d{1,18}) loaded_with_blob=(\d{1,18}) created_without_blob=(\d{1,18}) host_failures=(\d{1,18})(?: quad_fallbacks=(?<quad>\d{1,18}))? resident_graphics=(\d{1,18}) resident_compute=(\d{1,18}) ms=(\d{1,12})\b') {
                    $world = [ordered]@{
                        QueuedAtStart=[long]$Matches[1]; LoadedWithBlob=[long]$Matches[2]
                        CreatedWithoutBlob=[long]$Matches[3]; HostFailures=[long]$Matches[4]
                        QuadFallbacks=if ($Matches.ContainsKey('quad')) { [long]$Matches['quad'] } else { $null }
                        ResidentGraphics=[long]$Matches[5]; ResidentCompute=[long]$Matches[6]
                        ElapsedMs=[long]$Matches[7]
                    }
                } else { $bad++ }
            } elseif ($line.Contains('automatic GPU compatibility profile') -and $line -match '\bmesh_emulation=(true|false)\b') {
                $mesh.Emulation = $Matches[1] -eq 'true'
            } elseif ($line.Contains('mesh emulation runtime buffers ready')) {
                $keys = @{pool_mb='PoolMiB';total_slots='Slots';arena_bank_mb='ArenaBankMiB';max_group_cap='MaxGroupCap'}
                foreach ($key in $keys.Keys) {
                    if ($line -match ("\b$key=(\d{1,10})\b")) { $mesh[$keys[$key]] = [long]$Matches[1] }
                }
            } elseif ($line.Contains('mesh emulation scratch capacity reduced')) {
                $mesh.ReducedCapacity = $true
            } elseif ($line.Contains('mesh_emu clip:')) {
                $mesh.ClipReports++
                if ($line -match '(?:arena_lost_groups=(\d{1,10}) arena_hit_draws=(\d{1,10}) cap_lost_groups=(\d{1,10})\b|arena lost (\d{1,10}) groups in (\d{1,10}) draws, cap lost (\d{1,10}) groups)') {
                    $i = if ($Matches[1]) { 1 } else { 4 }
                    $mesh.ArenaLostGroups += [long]$Matches[$i]
                    $mesh.ArenaHitDraws += [long]$Matches[($i+1)]
                    $mesh.CapLostGroups += [long]$Matches[($i+2)]
                } else { $mesh.UnparsedClips++ }
            } elseif ($line.Contains('draws/frame; dropped per frame:')) {
                $row = $null
                if ($line -notmatch '(\d+\.\d+) fps, (\d+\.\d+) ms/frame \((\d+\.\d+) ms preparing: copies [^)]{1,160}\), (\d+) draws/frame; dropped per frame: (\d+) without a host pipeline \((\d+) being made\), (\d+) indirect executions;') {
                    $bad++
                    $previous = $null
                    continue
                }
                $row = [pscustomobject][ordered]@{
                    StartUtc=$null; EndUtc=$null; Segments=$null
                    Fps=$Matches[1]; FrameMs=$Matches[2]; CpuPrepareMs=$Matches[3]
                    Draws=$Matches[4]; PipelineDrops=$Matches[5]; PipelinesBeingMade=$Matches[6]; IndirectExec=$Matches[7]
                    VramMiB=$null; BudgetMiB=$null; HeadroomMiB=$null; SharedMiB=$null
                    Direct=$null; Indirect=$null; Flushes=$null; RingFull=$null; ShadowSkip=$null
                    DirectGroups=$null; FastDirect=$null; FastIndirect=$null; Compacted=$null
                    Arena=$null; NoPipe=$null; CapSkip=$null
                    GfxSubmits=$null; GfxWaits=$null; ComputeSubmits=$null; ComputeWaits=$null
                }
                $end = [datetimeoffset]::MinValue
                if ($line -match '^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{1,9})?Z)\s' -and
                    [datetimeoffset]::TryParse($Matches[1],$inv,[Globalization.DateTimeStyles]::None,[ref]$end)) {
                    if ($previous -and $previous -lt $end) { $row.StartUtc = $previous.ToString('o') }
                    $row.EndUtc = $end.ToString('o')
                    $previous = $end
                } else { $previous = $null }
                $windows.Add($row)
            } elseif ($row -and $line.Contains('card memory, the system')) {
                if ($line -match 'own in use (\d+) MB of a budget of (\d+) MB, .+?shared with the card in use (\d+) MB of \d+ MB') {
                    $row.VramMiB = [long]$Matches[1]
                    $row.BudgetMiB = [long]$Matches[2]
                    $row.SharedMiB = [long]$Matches[3]
                    if ($row.BudgetMiB) { $row.HeadroomMiB = $row.BudgetMiB - $row.VramMiB }
                } else { $bad++ }
            } elseif ($row -and $line.Contains('mesh_emu/frame:')) {
                if ($line -match 'mesh_emu/frame: direct=(\d+) .+?indirect=(\d+) .+?flushes=(\d+) .+?ring_full=(\d+) .+?shadow_skip=(\d+), direct_groups=(\d+), .+?fast_direct=(\d+), fast_indirect=(\d+) \(compacted (\d+), arena (\d+), nopipe (\d+), capskip (\d+)\)') {
                    $i = 1
                    foreach ($key in 'Direct','Indirect','Flushes','RingFull','ShadowSkip','DirectGroups','FastDirect','FastIndirect','Compacted','Arena','NoPipe','CapSkip') {
                        $row.$key = [long]$Matches[$i]
                        $i++
                    }
                } else { $bad++ }
            } elseif ($row -and $line.Contains('queues/frame:')) {
                if ($line -match 'queues/frame: gfx submits=(\d+\.\d+) .+?waits=(\d+\.\d+) .+?cmp submits=(\d+\.\d+) .+?waits=(\d+\.\d+) ') {
                    $row.GfxSubmits = $Matches[1]
                    $row.GfxWaits = $Matches[2]
                    $row.ComputeSubmits = $Matches[3]
                    $row.ComputeWaits = $Matches[4]
                } else { $bad++ }
            }
        }
    }
    $resolution = if ([IO.File]::Exists("$Session\resolution.json")) {
        [IO.File]::ReadAllText("$Session\resolution.json") | ConvertFrom-Json
    }
    # The 1080p Native context on Navi can align the render height down
    # to 1072. Preserve the observed sizes and reject mixed or other scales.
    $single1080 = $resolution.Status -eq 'Observed' -and $resolution.Dimensions.Count -eq 1 -and
        $resolution.Dimensions[0].Output -ceq '1920x1080'
    $aligned = $single1080 -and $resolution.Dimensions[0].Input -ceq '1920x1072'
    $native = $single1080 -and ($aligned -or $resolution.Dimensions[0].Input -ceq '1920x1080')
    $scale = if ([IO.File]::Exists("$Session\scale.txt")) { [IO.File]::ReadAllText("$Session\scale.txt").Trim() } else { 'Native' }
    $matchesScale = if ($scale -ceq 'Quality') {
        $single1080 -and $resolution.Dimensions[0].Input -ceq '1280x720'
    } else { $scale -ceq 'Native' -and $native }
    $resources = @(if ([IO.File]::Exists("$Session\resources.csv")) { Import-Csv -LiteralPath "$Session\resources.csv" })
    $scenes = @(foreach ($part in $Segments) {
        $clock = Join-Path $part.FullName 'capture-clock.txt'
        $summary = Join-Path $part.FullName 'scene-summary.csv'
        if (![IO.File]::Exists($clock) -or ![IO.File]::Exists($summary)) { continue }
        try {
            $meta = Get-Content -LiteralPath $clock -Raw | ConvertFrom-StringData
            $start = [datetimeoffset]::Parse($meta.CaptureStartUTC,$inv)
            $stop = [datetimeoffset]::Parse($meta.CaptureEndUTC,$inv)
            $score = @(Import-Csv -LiteralPath $summary)
        } catch { continue }
        if ($score.Count -ne 1 -or $score[0].Scene -ne $meta.Scene -or $stop -le $start) { continue }
        $timing = $score[0]
        $obs = @($resources | Where-Object { $_.Scene -eq $part.Name -and $_.Metric -eq 'ObsOpenPct' })
        $local = @(foreach ($w in $windows) {
            if ($w.StartUtc -and [datetimeoffset]::Parse($w.StartUtc,$inv) -ge $start -and
                [datetimeoffset]::Parse($w.EndUtc,$inv) -le $stop) {
                $w.Segments = (@($w.Segments,$part.Name) | Where-Object { $_ }) -join '|'
                $w
            }
        })
        # Wait log timestamps are completion times. Parallel waits can overlap.
        $finished = @($waits | Where-Object { $_.End -ge $start -and $_.End -lt $stop })
        $reasons = @(
            if ($mode -ne 'Clean') { 'Diagnostic' }
            if ($failure) { $failure }
            if ($exitCode -cne '0') { 'Runtime exit unconfirmed' }
            if ($timing.Complete -ne 'True' -or $meta.MarkerOK -ne 'True' -or $meta.RecorderOK -ne 'True') { 'Incomplete capture' }
            if (!$matchesScale) { 'Check FSR samples' }
            if (!$hasLog -or !$local.Count) { 'Missing runtime intervals' }
            if ($obs.Count -ne 1) { 'OBS status unavailable' }
            elseif ($obs[0].Peak -ne '0') { 'OBS detected' }
        )
        [pscustomobject]@{
            Segment=$part.Name; ReviewReasons=$reasons; ReadyForRouteReview=(!$reasons.Count)
            RuntimeWindows=$local.Count
            LoggedWaitsEndingInSegment=if ($hasLog) { $finished.Count } else { $null }
            LongestWaitEndingInSegmentMs=if ($finished.Count) { ($finished | Measure-Object Ms -Maximum).Maximum } else { $null }
            PipelineDropWindows=@($local | Where-Object { [long]$_.PipelineDrops -gt 0 }).Count
            ShadowSkipWindows=@($local | Where-Object { [long]$_.ShadowSkip -gt 0 }).Count
            MinHeadroomMiB=($local | Where-Object { $null -ne $_.HeadroomMiB } | Measure-Object HeadroomMiB -Minimum).Minimum
            MeanGpuBusyMs=$timing.MeanGpuBusyMs; PresentWithin30FpsBudgetPct=$timing.PresentWithin30FpsBudgetPct
            MeanPresentMs=$timing.MeanPresentMs; UntilDisplayedSamples=$timing.UntilDisplayedSamples
            MeanUntilDisplayedMs=$timing.MeanUntilDisplayedMs; P95UntilDisplayedMs=$timing.P95UntilDisplayedMs
            DisplayIntervals=$timing.DisplayIntervals; DisplayP99ms=$timing.DisplayP99ms
            DisplayOver100ms=$timing.DisplayOver100ms; DisplayWithin30FpsBudgetPct=$timing.DisplayWithin30FpsBudgetPct
            AverageFPS=$timing.AverageFPS; Worst30sFPS=$timing.Worst30sFPS; P99ms=$timing.P99ms
        }
    })
    $geometry = if ($mode -eq 'Diagnostic' -and [IO.File]::Exists("$Session\geometry-summary.json")) {
        [IO.File]::ReadAllText("$Session\geometry-summary.json") | ConvertFrom-Json
    }
    $views = if ($mode -eq 'Diagnostic' -and [IO.File]::Exists("$Session\static-summary.json")) {
        [IO.File]::ReadAllText("$Session\static-summary.json") | ConvertFrom-Json
    }
    $topology = if ($mode -eq 'Diagnostic' -and [IO.File]::Exists("$Session\topology-summary.json")) {
        [IO.File]::ReadAllText("$Session\topology-summary.json") | ConvertFrom-Json
    }
    $last = if ([IO.File]::Exists("$Session\last-preload.json")) {
        [IO.File]::ReadAllText("$Session\last-preload.json") | ConvertFrom-Json
    }
    $cache = if ([IO.File]::Exists("$Session\cache-after.json")) {
        [IO.File]::ReadAllText("$Session\cache-after.json") | ConvertFrom-Json
    }
    if ($windows.Count) { $windows | Export-Csv -LiteralPath "$Session\workload-windows.csv" -Encoding UTF8 -NoTypeInformation }
    $lighting['ShadowWindows'] = @($windows | Where-Object { $null -ne $_.ShadowSkip }).Count
    $lighting['ShadowSkipWindows'] = @($windows | Where-Object { [long]$_.ShadowSkip -gt 0 }).Count
    [ordered]@{
        Mode=$mode; RuntimeExit=$exitCode; GpuFailure=$failure; GpuCode=$code; UnparsedReports=$bad
        Profile=$preset; ProfileLabel=$labels[$preset]; Console=$consoles[$preset]
        Render=[ordered]@{
            RuntimeWindows=$windows.Count; NativeFsrSamplesOnly=$native; AlignedNativeInput=$aligned
            Dimensions=$resolution.Dimensions; RequestedScale=$scale; ScaleMatchesSamples=$matchesScale; Segments=$scenes
        }
        Lighting=$lighting; Continuity=$continuity
        Cache=[ordered]@{
            LastPreload=$last.Result.Status; PreloadUtc=$last.Utc; PreloadWrites=$last.Result.BlobsWritten
            StartupListed=$cache.Startup.Listed; StartupQueued=$cache.Startup.Queued
            MissingShaders=$cache.Startup.MissingShaders; ManifestState=$cache.Startup.ManifestState
            ManifestEntries=$cache.Startup.ManifestEntries; CacheWarning=$cache.Startup.CacheWarning
            Menu=[ordered]@{
                Drained=$cache.Startup.Drained; LoadedWithBlob=$cache.Startup.LoadedWithBlob
                CreatedWithoutBlob=$cache.Startup.CreatedWithoutBlob; SkippedWithBlob=$cache.Startup.SkippedWithBlob
                ManifestSkipped=$cache.Startup.ManifestSkipped; ShaderCacheHits=$cache.Startup.ShaderCacheHits
                ShaderCacheMisses=$cache.Startup.ShaderCacheMisses
            }
            FullWait=$fullWait; WorldHeld=$worldHeld; World=$world
            Scope='Menu and world driver counters are cumulative snapshots of this launch. Do not add them. Missing observations remain null.'
        }
        Mesh=$mesh
        Compute=[ordered]@{
            QueueWindows=@($windows | Where-Object { $null -ne $_.ComputeSubmits }).Count
            BindingReturns=$geometry.ComputeAcross; BindingEvictions=$geometry.ComputeEvictions
        }
        Assets=[ordered]@{
            ProbeStatus=$(if ($mode -eq 'Clean') { 'Disabled' } elseif ($geometry) { $geometry.Status } else { 'Missing' })
            FullBindingReturns=$geometry.FullAcross; DroppedSamples=$geometry.DroppedDrawsTotal
            LayoutsSeenPreviously=$geometry.ClassesSeenBefore
            ViewStatus=$views.Status; RoadViews=$views.RoadViews; GuardrailViews=$views.GuardrailViews
            ReferenceViews=$views.ReferenceViews; CandidateLeads=$views.Leads; History=$views.History
            CompletedIndexPlans=$topology.Complete; VerifiedIndexReturns=$topology.VerifiedReturns
            TopologyStatus=$topology.Status; TopologyLeads=$topology.Candidates; LostBatches=$topology.LostBatches
            ReplacedDraws=0; OmittedGroups=0
        }
        Scope='Native window counts are rounded rates per frame except pipelines being made, memory and time fields. Queue waits count commands, not durations. Clip deltas are delayed. Binding returns do not establish asset identity or saved work. Review matched routes and settings before comparing timings.'
    } | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath "$Session\workload.json" -Encoding UTF8
}
