# Read only completed manual segments from the uncompressed Desktop reports.
[CmdletBinding()]
param([string]$Folder = [Environment]::GetFolderPath('Desktop'),
      [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving')
$ErrorActionPreference = 'Stop'
foreach ($run in (Get-ChildItem -LiteralPath $Folder -Directory -Filter 'Patrick 1.0.2 T2 - *' | Sort-Object Name)) {
    $path = $run.FullName
    if (!(Test-Path "$path/resolution.csv") -or !(Test-Path "$path/active-profile.txt")) { continue }
    $meta = Get-Content "$path/active-profile.txt" -Raw | ConvertFrom-StringData
    if ($meta.Scene -ne $Scene -or $meta.ProfileGpu -ne 'False' -or $meta.Trial -eq 'Trace') { continue }
    $res = Import-Csv "$path/resolution.csv"
    if ($res.Matched -ne 'True') { Write-Warning "Check output size in $path"; continue }
    foreach ($part in (Get-ChildItem -LiteralPath $path -Directory -Filter 'Manual*')) {
        $dir = $part.FullName
        if (!(Test-Path "$dir/scene-summary.csv") -or !(Test-Path "$dir/native-summary.csv")) { continue }
        $summary = Import-Csv "$dir/scene-summary.csv"
        $native = Import-Csv "$dir/native-summary.csv"
        if ($summary.Complete -ne 'True' -or !$summary.AverageFPS -or $native.generated_present_ok_delta -ne '0') { continue }
        [pscustomobject]@{
            Trial=$meta.Trial
            Scene=$Scene
            Internal=$res.Internal
            Output=$res.Output
            FPS=$summary.AverageFPS
            Worst30s=$summary.Worst30sFPS
            P95ms=$summary.P95ms
            Over100ms=$summary.Over100ms
            HeadroomMiB=$summary.MinHeadroomMiB
            PeakLocalMiB=$summary.PeakLocalMiB
            WorkingSetMiB=$native.PeakWorkingSetMiB
            PrivateMiB=$native.PeakPrivateMiB
            BatchesPerFrame=$native.mesh_batches_per_frame
            BarriersPerFrame=$native.mesh_scoped_barriers_per_frame
            Build=$meta.Native
            Segment=$part.Name
            Run=$run.Name
        }
    }
}
