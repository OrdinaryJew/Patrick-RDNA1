# Synthetic examples of pinned Navi host::Meter, mesh_emu and queues reports.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Workload.ps1"
$root = Join-Path ([IO.Path]::GetTempPath()) ('Patrick workload ' + [guid]::NewGuid().ToString('N'))
try {
    $part = [IO.Directory]::CreateDirectory("$root\Manual01-100")
    @('CaptureStartUTC=2026-12-30T12:00:00.000Z','CaptureEndUTC=2026-12-30T12:03:00.000Z',
      'Scene=Manual01','RecorderOK=True','MarkerOK=True') | Set-Content -LiteralPath "$($part.FullName)\capture-clock.txt"
    @('Scene,Complete,AverageFPS,Worst30sFPS,P99ms','Manual01,True,20,15,88') | Set-Content -LiteralPath "$($part.FullName)\scene-summary.csv"
    'Diagnostic' | Set-Content -LiteralPath "$root\mode.txt"
    'rdna1' | Set-Content -LiteralPath "$root\profile.txt"
    '{"Startup":{"Drained":60619,"LoadedWithBlob":59000,"CreatedWithoutBlob":1619,"ManifestSkipped":0,"ShaderCacheHits":8573}}' |
        Set-Content -LiteralPath "$root\cache-after.json"
    '0' | Set-Content -LiteralPath "$root\exit.txt"
    '{"Status":"Observed","Dimensions":[{"Input":"1920x1080","Output":"1920x1080"}]}' | Set-Content -LiteralPath "$root\resolution.json"
    '{"Status":"Valid","ComputeAcross":19,"FullAcross":13,"ClassesSeenBefore":1}' | Set-Content -LiteralPath "$root\geometry-summary.json"
    '{"Status":"Compared","RoadViews":1,"GuardrailViews":2,"ReferenceViews":1,"Leads":3}' | Set-Content -LiteralPath "$root\static-summary.json"
    @('Scene,Metric,Peak','Manual01-100,ObsOpenPct,0') | Set-Content -LiteralPath "$root\resources.csv"
    $headline = 'INFO larp_gpu::host: 20.0 fps, 50.0 ms/frame (8.0 ms preparing: copies 0.2 ms 4.5 MB; 40.0 ms on the GPU; 1.0 ms copying back 2.3 MB), 433 draws/frame; dropped per frame: 1 without a host pipeline (5 being made), 322 indirect executions; the card about 85% busy'
    @('automatic GPU compatibility profile mesh_emulation=true no_barycentrics=true',
      'INFO Patrick tiled lighting active size=[1920, 1072]',
      'INFO Patrick AMD presentation uses three back buffers',
      'INFO Patrick FSR view discontinuity count=7',
      'INFO Patrick loading notice visible=true frames=8 draws=16',
      'INFO Patrick loading notice visible=false frames=8 draws=99',
      'INFO dstorage zlib_cache: loaded (LARP_ZLIB_CACHE_GB)',
      '2027-01-02T08:43:44.952429Z INFO pipeline: a draw or dispatch waited for its pipeline in play ms=1411 made_by_this_thread=false',
      '2026-12-30T12:00:08Z INFO pipeline: a draw or dispatch waited for its pipeline in play ms=299 made_by_this_thread=true',
      'INFO larp_gpu::ambient: Patrick lighting preflight main=true aux=true emitters=false mirror=true ms=1715',
      "pipelines: the title's render phases are built, it was held until every queued pipeline was made queued_at_its_start=19700 loaded_with_blob=60800 created_without_blob=19519 host_failures=0 resident_graphics=2100 resident_compute=3200 ms=43210",
      "pipelines: draws and dispatches wait for every pipeline being made, however long (where the title's watchdog is fed) on=true",
      'INFO larp_gpu::ambient: Patrick ambient resolve uses the scene camera clip=0.05 tan_y=0.57735026',
      'mesh emulation runtime buffers ready total_slots=50 pool_mb=32 arena_bank_mb=2 max_group_cap=128',
      "2026-12-30T11:59:59Z $headline",
      "2026-12-30T12:00:04Z $headline",
      "2026-12-30T12:00:09.001234Z $headline",
      "card memory, the system's count: the card's own in use 7123 MB of a budget of 7100 MB, the PC's shared with the card in use 345 MB of 15678 MB",
      'mesh_emu/frame: direct=10 (batch 1, imm 9), indirect=24 (batch 24, imm 0), flushes=12 (avg_batch=2.1, ring_full=1 [arena 1, jumbo 0, reg 0]), shadow_skip=2, direct_groups=33, direct_Mverts=0.02, fast_direct=4, fast_indirect=18 (compacted 5, arena 6, nopipe 4, capskip 2)',
      'mesh_emu clip: FIRST arena/cap overflow detected arena_lost_groups=5 arena_hit_draws=1 cap_lost_groups=0',
      'mesh_emu clip: arena lost 2 groups in 3 draws, cap lost 4 groups',
      'queues/frame: gfx submits=32.1 (+groups=0.2), waits=1.0 [title=1.0]; cmp submits=22.7 (+groups=1.3), waits=2.2 [title=2.2]',
      "2026-12-30T12:03:02Z $headline") | Set-Content -LiteralPath "$root\play.err"
    Export-PatrickWorkload $root @($part)
    $w = @(Import-Csv -LiteralPath "$root\workload-windows.csv")
    $r = Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json
    $c = $r.Continuity
    if (!$c.TiledLighting -or $c.BackBuffers -ne 3 -or $c.LastReportedViewBreak -ne 7 -or !$c.LoadingNoticeShown -or
        !$c.LoadingNoticeCleared -or $c.StreamingCache -ne 'loaded' -or $c.LoggedPipelineWaits -ne 2 -or
        $c.LongestLoggedWaitMs -ne 1411) { throw 'Incorrect lighting, loading or pacing observations.' }
    $s = $r.Render.Segments[0]
    if ($r.Profile -cne 'rdna1' -or $r.Console -cne 'series-s' -or $r.Render.AlignedNativeInput -or
        $r.Lighting.ShadowWindows -ne 1 -or $r.Lighting.ShadowSkipWindows -ne 1 -or $s.ShadowSkipWindows -ne 1 -or
        !$r.Lighting.Preflight.Main -or $r.Lighting.Preflight.Emitters -ne $false -or
        $r.Lighting.Preflight.ElapsedMs -ne 1715 -or $r.Lighting.SceneProjection.NearClip -ne 0.05 -or
        $r.Cache.Menu.Drained -ne 60619 -or $r.Cache.Menu.LoadedWithBlob -ne 59000 -or
        !$r.Cache.WorldHeld -or !$r.Cache.FullWait -or $r.Cache.World.QueuedAtStart -ne 19700 -or
        $r.Cache.World.LoadedWithBlob -ne 60800 -or $r.Cache.World.CreatedWithoutBlob -ne 19519 -or
        $r.Cache.World.ElapsedMs -ne 43210 -or $r.Cache.World.HostFailures -ne 0) { throw 'Profile, lighting or pipeline evidence incorrect.' }
    if ($null -ne $r.Cache.World.QuadFallbacks -or $s.LoggedWaitsEndingInSegment -ne 1 -or
        $s.LongestWaitEndingInSegmentMs -ne 299) { throw 'Optional fallback count or pipeline wait interval incorrect.' }
    if ($r.UnparsedReports -or $w.Count -ne 4 -or $w[1].Segments -or $w[3].Segments -or $w[2].Segments -ne $part.Name -or
        $w[2].FastIndirect -ne '18' -or $w[2].CapSkip -ne '2' -or $w[2].ComputeWaits -ne '2.2' -or $w[1].ComputeWaits -or
        $s.RuntimeWindows -ne 1 -or $s.MinHeadroomMiB -ne -23 -or $s.PipelineDropWindows -ne 1 -or $s.ReadyForRouteReview -or
        $r.Mesh.PoolMiB -ne 32 -or !$r.Mesh.Emulation -or $r.Mesh.ArenaLostGroups -ne 7 -or $r.Mesh.CapLostGroups -ne 4 -or
        $r.Mesh.ArenaHitDraws -ne 4 -or $r.Compute.QueueWindows -ne 1 -or $r.Compute.BindingReturns -ne 19 -or
        $r.Assets.FullBindingReturns -ne 13 -or $r.Assets.GuardrailViews -ne 2 -or
        $r.Assets.CandidateLeads -ne 3) { throw "Navi counters or window attribution incorrect. $($r | ConvertTo-Json -Depth 6)" }
    "pipelines: the title's render phases are built, it was held until every queued pipeline was made queued_at_its_start=0 loaded_with_blob=159404 created_without_blob=0 host_failures=0 quad_fallbacks=20 resident_graphics=4122 resident_compute=2682 ms=1" |
        Set-Content -LiteralPath "$root\play.err"
    Export-PatrickWorkload $root @($part)
    $world = (Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json).Cache.World
    if ($world.QuadFallbacks -ne 20 -or $world.HostFailures -ne 0 -or $world.ResidentGraphics -ne 4122 -or
        $world.ResidentCompute -ne 2682 -or $world.ElapsedMs -ne 1) { throw 'World load counters incorrect.' }
    'Clean' | Set-Content -LiteralPath "$root\mode.txt"
    [IO.File]::Delete("$root\profile.txt")
    [IO.File]::Delete("$root\cache-after.json")
    @("2026-12-30T12:00:04Z $headline","2026-12-30T12:00:09Z $headline") | Set-Content -LiteralPath "$root\play.err"
    Export-PatrickWorkload $root @($part)
    $r = Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json
    if (!$r.Render.Segments[0].ReadyForRouteReview -or $r.Assets.ProbeStatus -ne 'Disabled' -or
        $r.Profile -ne 'Unknown' -or $null -ne $r.Lighting.Preflight -or $null -ne $r.Cache.WorldHeld -or
        $null -ne $r.Cache.Menu.Drained -or $null -ne $r.Cache.World -or
        $r.Assets.FullBindingReturns -or $r.Assets.CandidateLeads) {
        throw 'Clean review rejected or carried Diagnostic evidence.'
    }
    'stock_s' | Set-Content -LiteralPath "$root\profile.txt"
    '{"Status":"Observed","Dimensions":[{"Input":"1920x1072","Output":"1920x1080","Samples":15}]}' |
        Set-Content -LiteralPath "$root\resolution.json"
    "pipelines (LARP_PIPELINE_NO_HOLD): the title's render phases go on while the queue is made beside it queued=19700" |
        Add-Content -LiteralPath "$root\play.err"
    Export-PatrickWorkload $root @($part)
    $r = Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json
    if ($r.Profile -ne 'stock_s' -or $r.Console -ne 'series-s' -or $r.ProfileLabel -ne 'Series S Native' -or
        !$r.Render.ScaleMatchesSamples -or !$r.Render.AlignedNativeInput -or !$r.Render.NativeFsrSamplesOnly -or
        $r.Render.Dimensions[0].Input -ne '1920x1072' -or $r.Render.Dimensions[0].Samples -ne 15 -or
        $r.Cache.WorldHeld -ne $false -or $null -ne $r.Cache.World) { throw 'Aligned Native input or unheld world load misreported.' }
    'Quality' | Set-Content -LiteralPath "$root\scale.txt"
    Export-PatrickWorkload $root @($part)
    $r = Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json
    if ($r.Render.Segments[0].ReadyForRouteReview -or $r.Render.ScaleMatchesSamples) { throw 'Accepted a mismatched scale.' }
    '{"Status":"Observed","Dimensions":[{"Input":"1280x720","Output":"1920x1080"}]}' | Set-Content -LiteralPath "$root\resolution.json"
    Export-PatrickWorkload $root @($part)
    $r = Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json
    if (!$r.Render.Segments[0].ReadyForRouteReview -or $r.Render.NativeFsrSamplesOnly) { throw 'Quality validation failed.' }
    'host GPU device removed: 0x887A0006' | Add-Content -LiteralPath "$root\play.err"
    @('Scene,Metric,Peak','Manual01-100,ObsOpenPct,100') | Set-Content -LiteralPath "$root\resources.csv"
    Export-PatrickWorkload $root @($part)
    $r = Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json
    if ($r.Render.Segments[0].ReadyForRouteReview -or $r.GpuCode -ne '0x887a0006' -or
        $r.Render.Segments[0].ReviewReasons -notcontains 'OBS detected') { throw 'Accepted GPU failure or OBS.' }
    [IO.File]::Delete("$root\play.err")
    Export-PatrickWorkload $root @($part)
    $r = Get-Content -LiteralPath "$root\workload.json" -Raw | ConvertFrom-Json
    if ($r.Render.RuntimeWindows -or [IO.File]::Exists("$root\workload-windows.csv")) { throw 'Stale windows after recovery.' }
    Write-Host 'Passed Navi workload, GPU failure, clipping, missing logs and route review checks.'
} finally {
    if ([IO.Directory]::Exists($root)) { [IO.Directory]::Delete($root,$true) }
}
