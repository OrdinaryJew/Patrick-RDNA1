[CmdletBinding()]
param([switch]$Clean,[string]$Folder=[Environment]::GetFolderPath('Desktop'),
    [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene='Driving')
$ErrorActionPreference = 'Stop'
$pin = Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
& "$PSScriptRoot\..\test3\Compare.ps1" -Generation 5 -ProfileGpu:(!$Clean) -Folder $Folder -Scene $Scene |
    Where-Object { $_.Build -eq $pin.commit } |
    ForEach-Object {
        $fps = if ($Clean) { [double]$_.FPS } else { [double]$_.TimedFPS }
        if ($fps -le 0) { Write-Warning 'No usable frame rate'; return }
        $ms = 1000.0 / $fps
        $_ | Select-Object *,@{n='MeanFrameMs';e={[math]::Round($ms,2)}},
            @{n='MsAbove50';e={[math]::Round([math]::Max(0.0,$ms-50.0),2)}},
            @{n='Timing';e={if ($Clean) { 'Clean' } else { 'Profiled' }}}
    }
