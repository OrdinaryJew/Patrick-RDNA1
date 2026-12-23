# Read only completed manual segments from the uncompressed Desktop reports.
[CmdletBinding()]
param([ValidateSet(2,3,4,5,6,7)][int]$Generation=2,[string]$Folder = [Environment]::GetFolderPath('Desktop'),
      [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving')
$ErrorActionPreference = 'Stop'
foreach ($run in (Get-ChildItem -LiteralPath $Folder -Directory -Filter "Patrick 1.0.2 T$Generation - *" | Sort-Object Name)) {
    $path = $run.FullName
    if (!(Test-Path "$path/resolution.csv") -or !(Test-Path "$path/active-profile.txt")) { continue }
    $meta = Get-Content "$path/active-profile.txt" -Raw | ConvertFrom-StringData
    if ($meta.Scene -ne $Scene -or $meta.ProfileGpu -ne 'False' -or $meta.Trial -in 'Trace','Inspect','Surface') { continue }
    $res = Import-Csv "$path/resolution.csv"
    if ($res.Matched -ne 'True') { Write-Warning "Check output size in $path"; continue }
    if ($Generation -eq 4 -and ($meta.Generation -ne '4' -or $meta.ReportVersion -ne '2' -or $meta.TraceBindings -ne 'False' -or
        $res.Output -ne '1920x1080' -or $res.Internal -ne '1280x720' -or $meta.Trial -notin 'Replay','Fusion')) { continue }
    if ($Generation -eq 5 -and ($meta.Generation -ne '5' -or $meta.ReportVersion -ne '2' -or $meta.TraceBindings -ne 'False' -or
        $res.Output -ne '1920x1080' -or $res.Internal -ne '1280x720' -or $meta.Trial -notin 'Foundation','Compute','Combined')) { continue }
    if ($Generation -eq 6 -and ($meta.Generation -ne '6' -or $meta.ReportVersion -ne '2' -or $meta.TraceBindings -ne 'False' -or
        $res.Output -ne '1920x1080' -or $res.Internal -ne '1280x720' -or $meta.Trial -notin 'Continuity','Geometry','Performance')) { continue }
    if ($Generation -eq 7 -and ($meta.Generation -ne '7' -or $meta.ReportVersion -ne '2' -or $meta.TraceBindings -ne 'False' -or
        $res.Output -ne '1920x1080' -or $res.Internal -ne '1920x1080' -or $meta.Trial -notin 'NativeControl','PatrickMesh','PatrickRender')) { continue }
    if ($Generation -eq 3 -and ($meta.Generation -ne '3' -or $res.Output -ne '1920x1080' -or
        $res.Internal -ne '1280x720' -or $meta.Trial -notin 'Anchor','Batch','Steady','Cascade')) { continue }
    foreach ($part in (Get-ChildItem -LiteralPath $path -Directory -Filter 'Manual*')) {
        $dir = $part.FullName
        if (!(Test-Path "$dir/scene-summary.csv") -or !(Test-Path "$dir/native-summary.csv")) { continue }
        $summary = Import-Csv "$dir/scene-summary.csv"
        $native = Import-Csv "$dir/native-summary.csv"
        if ($summary.Complete -ne 'True' -or !$summary.AverageFPS -or $native.generated_present_ok_delta -ne '0') { continue }
        if ($Generation -ge 3 -and ([long]$native.native_present_ok_delta -le 0 -or
            [long]$native.NativeSpanMs -lt 297000 -or [long]$native.present_nonzero_delta -ne 0 -or
            [int]$native.ProcessSamples -lt 250 -or
            [double]$summary.SampledSeconds -lt 270 -or [double]$summary.ObservedSec -lt 299)) { continue }
        $work = $null
        if ($Generation -ge 3 -and $meta.ReportVersion -eq '2') {
            if (!(Test-Path "$dir/workload-summary.csv")) { continue }
            $work = Import-Csv "$dir/workload-summary.csv"
            if ($work.Checks -ne 'OK' -or ($work.DiagnosticCounters -eq 'True') -ne ($Generation -ge 4) -or [long]$work.ObsKnownSamples -lt 250) { continue }
        }
        [pscustomobject]@{
            Trial=$meta.Trial
            Scene=$Scene
            Internal=$res.Internal
            Output=$res.Output
            FPS=$summary.AverageFPS
            SlowestOnePctFPS=$summary.SlowestOnePctFPS
            HeavyFPS=$summary.GPUHeavyFPS
            P99ms=$summary.P99ms
            Worst30s=$summary.Worst30sFPS
            P95ms=$summary.P95ms
            Over100ms=$summary.Over100ms
            HeadroomMiB=$summary.MinHeadroomMiB
            PeakLocalMiB=$summary.PeakLocalMiB
            WorkingSetMiB=$native.PeakWorkingSetMiB
            PrivateMiB=$native.PeakPrivateMiB
            BatchesPerFrame=$native.mesh_batches_per_frame
            DroppedDrawsPerFrame=$native.dropped_draws_per_frame
            RemapsPerFrame=$native.slot_remaps_per_frame
            ReusedBindingsPerFrame=$native.cross_pso_skips_per_frame
            DepthFlushesPerFrame=$native.depth_flushes_per_frame
            BarriersPerFrame=$native.mesh_scoped_barriers_per_frame
            ItemsPerBatch=$work.ItemsPerBatch
            RemapPct=$work.RemapPct
            CaptureChecks=$(if ($work) { $work.Checks } else { 'Legacy' })
            Build=$meta.Native
            Segment=$part.Name
            Run=$run.Name
        }
    }
}
