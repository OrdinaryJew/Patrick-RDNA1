# The driver tool operates outside normal benchmark runs. No driver settings are changed here.
$ErrorActionPreference='Stop'
Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion | Format-Table -AutoSize
Write-Host 'Optional separate run only. Finish your regular drive first.'
Write-Host 'In Radeon Developer Panel enable profiling for vodka.exe before starting the game.'
Write-Host 'Use menu 5 for this separate run. Leave Ctrl+Shift+1 alone and exclude it from FPS comparisons.'
Write-Host 'Capture a single frame in traffic and another in a quiet area via the panel.'
Write-Host 'Save .rgp files separately. Review them for sensitive details before sharing.'
Write-Host 'Close the panel and turn off profiling before normal benchmarks.'
$pick=Read-Host 'D opens AMD download page, M opens the manual, L launches your installed panel, Enter returns'
if ($pick -eq 'D') { Start-Process 'https://gpuopen.com/rgp/' }
if ($pick -eq 'M') { Start-Process 'https://gpuopen.com/manuals/rdp_manual/' }
if ($pick -eq 'L') {
    $exe=(Read-Host 'Full path to RadeonDeveloperPanel.exe from your AMD installation').Trim('"')
    $file=Get-Item -LiteralPath $exe
    if ($file.PSIsContainer -or $file.Name -ne 'RadeonDeveloperPanel.exe') { throw 'Select RadeonDeveloperPanel.exe' }
    Start-Process -FilePath $file.FullName -WorkingDirectory $file.DirectoryName
}
