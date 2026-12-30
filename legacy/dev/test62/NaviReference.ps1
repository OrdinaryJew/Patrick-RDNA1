# External timing only. The user launches and closes Larp-Navi independently.
[CmdletBinding()]
param()
$ErrorActionPreference='Stop'

function Export-NaviReference62([string]$Session,[int]$GameId,[string]$Desktop) {
    $repo=(Resolve-Path "$PSScriptRoot\..\..").Path
    $status=@(if (Test-Path -LiteralPath "$Session\capture-status.txt") { Get-Content -LiteralPath "$Session\capture-status.txt" })
    $normal=$status -contains 'PresentMonExit=0' -and $status -contains 'ForcedStop=False'
    if (!$normal) { Write-Warning 'PresentMon did not confirm a clean exit. Any timings are for review only.' }
    $report=Join-Path $Session 'Timings'
    [void](New-Item -ItemType Directory -Path $report)
    & "$repo\Mark-Patrick-Test16.ps1" -Session $Session -Split
    $events=@(Import-Csv -LiteralPath "$Session\markers.csv")
    $saved=0
    foreach ($start in ($events | Where-Object Event -eq 'Start')) {
        if ($start.Scene -notmatch '^Manual\d+$' -or $start.StartQPC -notmatch '^\d+$' -or $start.Seconds -ne '180') { continue }
        $pair=@($events | Where-Object Scene -eq $start.Scene)
        if ($pair.Count -ne 2 -or $pair[0].Event -ne 'Start' -or $pair[1].Event -ne 'End' -or
            $pair[1].StartQPC -ne $start.StartQPC -or $pair[1].StartUTC -ne $start.StartUTC -or
            $pair[1].Frequency -ne $start.Frequency -or $pair[1].Seconds -ne $start.Seconds) { continue }
        $part=Join-Path $Session "$($start.Scene)-$($start.StartQPC)"
        $csv=Join-Path $part 'Patrick-Test16-PresentMon.csv'
        if (!(Test-Path -LiteralPath $csv)) { continue }
        # Keep the selected PID and executable. The standard scorer selects the primary swap chain.
        $rows=@(Import-Csv -LiteralPath $csv | Where-Object { $_.ProcessID -eq "$GameId" -and $_.Application -eq 'larp.exe' })
        if ($rows.Count -lt 2) { continue }
        $rows | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath "$part\selected.csv"
        & "$repo\Measure-Patrick-Test16.ps1" -Csv "$part\selected.csv" -Output $part -Application 'larp.exe'
        $summary=Import-Csv -LiteralPath "$part\scene-summary.csv"
        if ($summary.Complete -ne 'True') { Write-Warning "$($start.Scene) has incomplete frame coverage. Skipping it."; continue }
        $dest=Join-Path $report $start.Scene
        [void](New-Item -ItemType Directory -Path $dest)
        $summary.Complete=$normal
        $summary | Add-Member NoteProperty Source 'External Larp-Navi (larp.exe)'
        $summary | Add-Member NoteProperty Settings 'User reported. Build, resolution and frame generation unverified.'
        $summary | Add-Member NoteProperty RecorderStatus $(if ($normal) { 'Clean exit' } else { 'Unverified. Review only.' })
        $summary | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath "$dest\scene-summary.csv"
        foreach ($file in 'capture-clock.txt','frame-summary.csv','frame-windows.csv','per-second.csv') {
            Copy-Item -LiteralPath "$part\$file" -Destination $dest
        }
        $saved++
    }
    if (!$saved) { Write-Warning 'No complete three-minute drive to save. Cancelled and interrupted drives were excluded.'; return }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip=Join-Path $Desktop ("Patrick 1.0.2 T62 - External Larp-Navi - {0}-{1}.zip" -f (Get-Date -Format 'yyyyMMdd-HHmmss'),[guid]::NewGuid().ToString('N').Substring(0,8))
    try {
        [IO.Compression.ZipFile]::CreateFromDirectory($report,"$zip.partial")
        [IO.File]::Move("$zip.partial",$zip)
    } finally { [IO.File]::Delete("$zip.partial") }
    return $zip
}

# The offline fixture imports only the reporting function.
if ($MyInvocation.InvocationName -eq '.') { return }
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
. "$PSScriptRoot\..\test1\Storage.ps1"
$games=@(Get-Process -Name larp -ErrorAction SilentlyContinue)
if ($games.Count -ne 1) { throw 'Start exactly one Larp-Navi instance (larp.exe), then choose 8 again.' }
$desktop=[Environment]::GetFolderPath('Desktop')
if (!(Test-Path -LiteralPath $desktop -PathType Container)) { throw 'Desktop folder unavailable.' }
$pm=& "$repo\Get-Patrick-Test16.ps1" -Package PresentMon -PackageDirectory (New-TestCache 'Packages' -Generation 62)
if ($games[0].HasExited) { throw 'Larp-Navi exited while preparing PresentMon.' }
$work=Join-Path ([IO.Path]::GetTempPath()) ('Patrick-Navi62-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)
try {
    $session=Join-Path $work 'Capture'
    Write-Host 'External timing only. Use the same checkpoint and route. Exit Larp-Navi normally after the end tones.'
    & "$repo\Mark-Patrick-Test16.ps1" -Session $session -PresentMon $pm -GameId $games[0].Id -Seconds 180
    $zip=Export-NaviReference62 -Session $session -GameId $games[0].Id -Desktop $desktop
    if ($zip) { Write-Host "External present timing saved to $zip. Include your Larp-Navi settings when sharing it." }
} finally { Remove-Item -LiteralPath $work -Recurse -Force }
