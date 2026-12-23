[CmdletBinding()]
param([ValidateSet(3,4,5,6,7)][int]$Generation=3,[switch]$ProfileGpu,[string]$Folder = [Environment]::GetFolderPath('Desktop'),
      [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving')
$ErrorActionPreference = 'Stop'
if (!$ProfileGpu) {
    & "$PSScriptRoot\..\test2\Compare.ps1" -Generation $Generation -Folder $Folder -Scene $Scene
    return
}
# Never feed a profiled result to the FPS leaderboard.
foreach ($run in (Get-ChildItem -LiteralPath $Folder -Directory -Filter "Patrick 1.0.2 T$Generation - *" | Sort-Object Name)) {
    $path = $run.FullName
    if (!(Test-Path "$path/active-profile.txt") -or !(Test-Path "$path/resolution.csv")) { continue }
    $meta = Get-Content "$path/active-profile.txt" -Raw | ConvertFrom-StringData
    if ($meta.Scene -ne $Scene -or $meta.ProfileGpu -ne 'True' ) { continue }
    if ($Generation -eq 3 -and $meta.Trial -notin 'Anchor','Batch') { continue }
    if ($Generation -eq 4 -and ($meta.Generation -ne '4' -or $meta.Trial -notin 'Replay','Fusion' -or $meta.TraceBindings -ne 'False' -or $meta.ReportVersion -ne '2')) { continue }
    if ($Generation -eq 5 -and ($meta.Generation -ne '5' -or $meta.Trial -notin 'Foundation','Compute','Combined' -or $meta.TraceBindings -ne 'False' -or $meta.ReportVersion -ne '2')) { continue }
    if ($Generation -eq 6 -and ($meta.Generation -ne '6' -or $meta.Trial -notin 'Continuity','Geometry','Performance' -or $meta.TraceBindings -ne 'False' -or $meta.ReportVersion -ne '2')) { continue }
    if ($Generation -eq 7 -and ($meta.Generation -ne '7' -or $meta.Trial -notin 'NativeControl','PatrickMesh','PatrickRender' -or $meta.TraceBindings -ne 'False' -or $meta.ReportVersion -ne '2')) { continue }
    $res = Import-Csv "$path/resolution.csv"
    $wanted = if ($Generation -eq 7) { '1920x1080' } else { '1280x720' }
    if ($res.Matched -ne 'True' -or $res.Internal -ne $wanted -or $res.Output -ne '1920x1080') { continue }
    foreach ($segment in (Get-ChildItem -LiteralPath $path -Directory -Filter 'Manual*')) {
        $dir = $segment.FullName
        if (!(Test-Path "$dir/workload-summary.csv") -or !(Test-Path "$dir/gpu-summary.csv") -or
            !(Test-Path "$dir/scene-summary.csv")) { continue }
        $perf = Import-Csv "$dir/scene-summary.csv"
        $work = Import-Csv "$dir/workload-summary.csv"
        $gpu = Import-Csv "$dir/gpu-summary.csv"
        if ($work.DiagnosticCounters -ne 'True' -or $perf.Complete -ne 'True' -or
            $gpu.TimingStatus -ne 'OK' -or $work.Checks -ne 'OK' -or [int]$work.ObsKnownSamples -lt 250) {
            Write-Warning "Review $dir before comparing GPU times."
            continue
        }
        [pscustomobject]@{
            Trial=$meta.Trial; TimedFPS=$perf.AverageFPS; Mode=$(if ($meta.CoarseGpu -eq 'True') { 'Coarse' } else { 'Detailed' })
            MainMs=$gpu.MainMs; MeshMs=$gpu.MeshMs; RasterMs=$gpu.RasterMs; MeshCSMs=$gpu.MeshCSMs
            PrepareMs=$gpu.PrepareMs; CompactMs=$gpu.CompactMs; ComputeMs=$gpu.ComputeMs
            ItemsPerBatch=$work.ItemsPerBatch; FillPct=$work.FillPct; SpareRemapPct=$work.SpareRemapPct
            FullConflictsPerFrame=$work.ring_full_conflict_per_frame; SpareConflictsPerFrame=$work.spare_conflict_per_frame
            CoveragePct=$gpu.CoveragePct; Build=$meta.Native; Run=$run.Name; Segment=$segment.Name
        }
    }
}
