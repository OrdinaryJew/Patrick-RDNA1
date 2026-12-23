param([string]$Folder=([Environment]::GetFolderPath('Desktop')),[switch]$PassThru)
$ErrorActionPreference='Stop'
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$results=foreach ($item in (Get-ChildItem -LiteralPath $Folder -Directory -Filter 'Patrick 1.0.2 T11 - *')) {
    $dir=$item.FullName
    if (!(Test-Path "$dir\test11-summary.csv") -or !(Test-Path "$dir\active-profile.txt")) { continue }
    $p=Get-Content "$dir\active-profile.txt" -Raw | ConvertFrom-StringData
    if ($p.Native -ne $pin.commit -or $p.RuntimeHash -ne $pin.exe_sha256 -or $p.Generation -ne '11') { continue }
    foreach ($r in (Import-Csv "$dir\test11-summary.csv")) {
        if ($r.Segment -notlike 'Manual*') { continue }
        $mode=if ($p.Rgp -eq 'True') { 'AMD trace' } elseif ($p.TraceBindings -eq 'True') { 'Trace' } elseif ($p.ProfileGpu -eq 'True') {
            if ($p.CoarseGpu -eq 'True') { 'Coarse' } else { 'Profiled' }
        } else { 'Clean' }
        [pscustomobject]@{ Scene=$p.Scene; Mode=$mode; Trial=$p.Trial; FPS=$r.AverageFPS; Low1=$r.Low1PctFPS
            MeanMs=$r.MeanFrameMs; PeakMs=$r.PeakFrameMs; Over60=$r.Over60ms; FreeMiB=$r.MinHeadroomMiB; Slow10s=$r.BelowTarget10sWindows
            Status=$r.Status; Segment=$r.Segment; Run=$item.Name }
    }
}
if ($PassThru) { return $results }
if (!$results) { Write-Host 'No manual results in Desktop folders for this build.'; return }
$results | Sort-Object Scene,Mode,Trial,Run | Format-Table -GroupBy Scene -Property Mode,Trial,FPS,Low1,MeanMs,PeakMs,Over60,FreeMiB,Slow10s,Status -AutoSize -Wrap
Write-Host 'FreeMiB is the worst local budget margin. Slow10s counts full windows below the scene target.'
Write-Host 'Compare only matching routes and modes. Verify status and visuals before choosing a winner.'
