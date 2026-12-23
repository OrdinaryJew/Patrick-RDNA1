[CmdletBinding()]
param([switch]$Clean,[string]$Folder=[Environment]::GetFolderPath('Desktop'),
    [ValidateSet('Driving','Quiet','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving')
$ErrorActionPreference = 'Stop'
$pin = Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
& "$PSScriptRoot\..\test3\Compare.ps1" -Generation 7 -ProfileGpu:(!$Clean) -Folder $Folder -Scene $Scene |
    Where-Object { $_.Build -eq $pin.commit } |
    ForEach-Object {
        $fps = if ($Clean) { [double]$_.FPS } else { [double]$_.TimedFPS }
        if ($fps -le 0) { Write-Warning 'No usable frame rate'; return }
        $ms = 1000.0 / $fps
        $run = Join-Path $Folder $_.Run
        $segment = Join-Path $run $_.Segment
        $work = Import-Csv -LiteralPath "$segment\workload-summary.csv"
        $warm = if (Test-Path -LiteralPath "$run\shader-summary.csv") { Import-Csv -LiteralPath "$run\shader-summary.csv" }
        $sceneData = Import-Csv -LiteralPath "$segment\scene-summary.csv"
        $shaderMs = @{}
        if (!$Clean -and (Test-Path -LiteralPath "$segment\compute-pipelines.csv")) {
            foreach ($shader in (Import-Csv -LiteralPath "$segment\compute-pipelines.csv")) {
                if ($shader.TimingStatus -eq 'OK') { $shaderMs[$shader.Shader]=$shader.MsPerFrame }
            }
        }
        $_ | Select-Object *,@{n='WorldWaitMs';e={$warm.WorldWaitMs}},
            @{n='WorldMisses';e={$warm.World_shader_misses}},
            @{n='Pending';e={$work.mesh_pending}},@{n='Recovered';e={$work.mesh_recovered}},
            @{n='DroppedMesh';e={$work.missing_mesh_pso}},@{n='PollMsPerFrame';e={$work.MeshPollMsPerFrame}},
            @{n='Worst30sFPS';e={$sceneData.Worst30sFPS}},
            @{n='Low1PctFPS';e={$sceneData.SlowestOnePctFPS}},
            @{n='MinHeadroomMiB';e={$sceneData.MinHeadroomMiB}},
            @{n='Compute39Ms';e={$shaderMs['39f0e9aeb156a61c']}},
            @{n='Compute22Ms';e={$shaderMs['22f4971293b8fdcc']}},
            @{n='Compute8bbcMs';e={$shaderMs['8bbcbda6008eaa37']}},
            @{n='Compute2dc3Ms';e={$shaderMs['2dc364df5d3278b8']}},
            @{n='Compute191eMs';e={$shaderMs['191ecaed66eea3b1']}},
            @{n='MeanFrameMs';e={[math]::Round($ms,2)}},
            @{n='MsAbove50';e={[math]::Round([math]::Max(0.0,$ms-50.0),2)}},
            @{n='Timing';e={if ($Clean) { 'Clean' } else { 'Profiled' }}}
    }
