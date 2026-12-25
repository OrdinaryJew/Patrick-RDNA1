# No game, driver or network required. Use only temporary synthetic captures.
$ErrorActionPreference='Stop'
$root=Join-Path $env:TEMP ('Patrick route ' + [guid]::NewGuid().ToString('N'))
try {
    $scripts=Join-Path $root 'test18'
    $inputPatch=Join-Path $root 'test17'
    [void][IO.Directory]::CreateDirectory($scripts)
    [void][IO.Directory]::CreateDirectory($inputPatch)
    Copy-Item -LiteralPath "$PSScriptRoot\Compare-Route.ps1" -Destination $scripts
    Copy-Item -LiteralPath "$PSScriptRoot\..\test17\runtime.patch" -Destination $inputPatch
    $program='39f0e9aeb156a61c'
    $mesh='mesh compute: [mesh ff2afa5e9a460ff0, pixel 3084ebdc38f9b9ec]'
    $subset='MainMs','MeshMs','ComputeMs',$program,$mesh,'8bbcbda6008eaa37','df11dcd012cd7382','2dc364df5d3278b8'

    # Verify the entire reference. Use a small subset in each scoring fixture.
    $reference=@(Import-Csv -LiteralPath "$PSScriptRoot\reference.csv")
    if ($reference.Count -ne 2372) { throw 'Unexpected Test 17 reference size' }
    $seen=@{}
    foreach ($entry in $reference) {
        if ($entry.Mode -ne 'Diagnostic' -or $entry.Windows -ne '33' -or $entry.Frames -ne '1913' -or
            $entry.TimingStatus -ne 'OK' -or !$entry.Program -or $seen.ContainsKey($entry.Program)) {
            throw 'Test 17 reference identity or coverage changed'
        }
        $seen[$entry.Program]=$true
    }
    $reference | Where-Object { $_.Program -in $subset } |
        Export-Csv -LiteralPath "$scripts\reference.csv" -NoTypeInformation -Encoding UTF8

    $out=Join-Path $root 'Capture'
    $dir=Join-Path $out 'Manual01-1'
    [void][IO.Directory]::CreateDirectory($dir)
    $report=Join-Path $out 'test18-program-comparison.csv'
    $profile=Join-Path $out 'active-profile.txt'
    $compiler=Join-Path $out 'test18-compute-compilations.csv'
    @('shader,generation,dxil_bytes,cbv_hits,wave_reused,byte_streams',
        "$program,18,100,3,2,0","$program,18,200,4,1,0",
        "$program,17,999,19,25,10","$program,18,0,99,99,99") |
        Set-Content -LiteralPath $compiler
    $note=@('Generation=18','Trial=PatrickUnified','Scene=Driving','ProfileGpu=True','ManualSeconds=180',
        'CoarseGpu=False','FrameGeneration=Off','LayoutsEnabled=True','TopologyRequested=True',
        'Rgp=False','TraceTriggerFrame=0')
    @('Internal,Output,Matched,FirstInternal,FirstQueryPin','1920x1080,1920x1080,True,1920x1080,True') |
        Set-Content -LiteralPath "$out\resolution.csv"
    @('Segment,Complete,CaptureMode,ProfileGpu','Manual01-1,True,Diagnostic,True','Manual02-2,False,Diagnostic,True') |
        Set-Content -LiteralPath "$out\test18-peaks.csv"
    'RequestedSeconds=180' | Set-Content -LiteralPath "$dir\capture-clock.txt"
    @('Checks','OK') | Set-Content -LiteralPath "$dir\workload-summary.csv"
    $gpu='Frames,Windows,TimingStatus,MainMs,MeshMs,ComputeMs,CoveragePct,LostMarks'
    @($gpu,'2000,33,OK,85.0,20.0,40.0,95.25,0') | Set-Content -LiteralPath "$dir\gpu-summary.csv"
    $header='Program,TimingStatus,Frames,Windows,ActiveWindows,MeanMs,SpansPerFrame,UsPerSpan'
    @($header,"$program,OK,2000,33,33,7.0,2.0,3500",
        '8bbcbda6008eaa37,OK,2000,33,33,3,1,3000',
        '8bbcbda6008eaa37,OK,2000,33,33,4,1,4000',
        'df11dcd012cd7382,OK,2000,33,29,,1,400',
        '1122334455667788,OK,2000,33,2,0.2,1,200') |
        Set-Content -LiteralPath "$dir\compute-sensitivity.csv"
    @($header,('"{0}",OK,2000,33,19,0.5,16,31.25' -f $mesh)) |
        Set-Content -LiteralPath "$dir\mesh-sensitivity.csv"
    foreach ($other in 'Manual02-2','Opening-3') {
        Copy-Item -LiteralPath $dir -Destination "$out\$other" -Recurse
    }
    foreach ($mode in 'Clean','AMD Profile') {
        'stale comparison' | Set-Content -LiteralPath $report
        $note + "CaptureMode=$mode" | Set-Content -LiteralPath $profile
        & "$scripts\Compare-Route.ps1" -Output $out
        if (Test-Path -LiteralPath $report) { throw 'A mode without a matching reference was compared' }
    }
    $note + 'CaptureMode=Diagnostic' | Set-Content -LiteralPath $profile
    & "$scripts\Compare-Route.ps1" -Output $out
    $records=@(Import-Csv -LiteralPath $report)
    $rows=@{}
    foreach ($r in $records) {
        if ($r.Segment -eq 'Manual01-1') { $rows.Add($r.Program,$r) }
        elseif ($r.Segment -ne 'Manual02-2' -or $r.DeltaMs -or $r.ReviewOnlyDeltaMs) {
            throw 'Opening or incomplete capture was compared'
        }
    }
    if ($rows[$program].Compute18Target -ne 'True' -or $rows[$program].ObservedCompilations -ne '2' -or
        $rows[$program].Max_cbv_hits -ne '4' -or $rows[$program].Max_wave_reused -ne '2' -or
        $rows[$program].Max_byte_streams -ne '0' -or $rows[$program].Max_full_fields -or
        $rows[$mesh].Compute18Target -ne 'False') { throw 'Wrong compute target or compiler observations' }
    if ($rows['8bbcbda6008eaa37'].Status -ne 'Duplicate program' -or
        $rows['df11dcd012cd7382'].Status -ne 'T18 timing review' -or
        $rows['2dc364df5d3278b8'].Status -ne 'T17 only' -or
        $rows['1122334455667788'].Status -ne 'T18 only' -or
        $rows[$mesh].T18UsPerSpan -ne '31.25') { throw 'Program identity or coverage failure' }
    if ($rows[$program].Status -ne 'Matched' -or [double]$rows[$program].DeltaMs -ne -0.31971 -or
        [double]$rows['MainMs'].DeltaMs -ne -5.776 -or [double]$rows[$mesh].DeltaMs -ne -0.03521) {
        throw 'Wrong diagnostic reference or direction'
    }
    Remove-Item -LiteralPath $compiler
    foreach ($stats in '89,0','95,1') {
        @($gpu,"2000,33,OK,85.0,20.0,40.0,$stats") | Set-Content -LiteralPath "$dir\gpu-summary.csv"
        & "$scripts\Compare-Route.ps1" -Output $out
        $row=Import-Csv -LiteralPath $report | Where-Object { $_.Segment -eq 'Manual01-1' -and $_.Program -eq $program }
        if ($row.Status -ne 'T18 timing review' -or $row.DeltaMs -or
            $row.ObservedCompilations -ne '0' -or $row.Max_cbv_hits) {
            throw 'Incomplete timings were scored or a warm hit invented compiler counts'
        }
    }
    Write-Host 'Test 18 manual program comparison checks passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
