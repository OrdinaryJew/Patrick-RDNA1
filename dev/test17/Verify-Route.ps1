# No game, device, saved capture or network required.
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:TEMP ('Patrick route ' + [guid]::NewGuid().ToString('N'))
try {
    [void][IO.Directory]::CreateDirectory($root)
    Copy-Item -LiteralPath "$PSScriptRoot\Compare-Route.ps1" -Destination $root
    Copy-Item -LiteralPath "$PSScriptRoot\runtime.patch" -Destination $root
    $program='39f0e9aeb156a61c'
    $mesh='mesh compute: [mesh ff2afa5e9a460ff0, pixel 3084ebdc38f9b9ec]'
    $subset='MainMs','MeshMs','ComputeMs',$program,$mesh,'8bbcbda6008eaa37','df11dcd012cd7382','2dc364df5d3278b8'
    # Exercise the shipped measurements without spending CI time generating
    # several thousand identical "T16 only" rows for the tiny synthetic drive.
    $reference=@(Import-Csv -LiteralPath "$PSScriptRoot\reference.csv")
    if ($reference.Count -ne 4746) { throw 'Unexpected Test 16 reference size' }
    $reference | Where-Object { $_.Program -in $subset } |
        Export-Csv -LiteralPath "$root\reference.csv" -NoTypeInformation -Encoding UTF8
    foreach ($mode in 'Diagnostic','AMD Profile') {
        $amd=($mode -eq 'AMD Profile')
        $trigger=if ($amd) { 4750 } else { 0 }
        $out=Join-Path $root $mode
        $dir=Join-Path $out 'Manual01-1'
        [void][IO.Directory]::CreateDirectory($dir)
        @('shader,dxil_bytes',"$program,100","$program,200") | Set-Content "$out\test17-compute-compilations.csv"
        $note=@('Generation=17','Trial=PatrickUnified','Scene=Driving','ProfileGpu=True','ManualSeconds=180',
            'CoarseGpu=False','FrameGeneration=Off','LayoutsEnabled=True','TopologyRequested=True',"Rgp=$amd","CaptureMode=$mode")
        $note + "TraceTriggerFrame=$trigger" | Set-Content -LiteralPath "$out\active-profile.txt"
        @('Internal,Output,Matched,FirstInternal,FirstQueryPin','1920x1080,1920x1080,True,1920x1080,True') |
            Set-Content -LiteralPath "$out\resolution.csv"
        if ($amd) { [IO.File]::WriteAllBytes("$out\Patrick T17 - AMD Profile.rgp",[byte[]]::new(64)) }
        $peaks=if ($amd) { 'test17-peaks.csv' } else { 'test16-peaks.csv' }
        @('Segment,Complete,CaptureMode,ProfileGpu',"Manual01-1,True,$mode,True","Manual02-2,False,$mode,True") |
            Set-Content -LiteralPath "$out\$peaks"
        'RequestedSeconds=180' | Set-Content -LiteralPath "$dir\capture-clock.txt"
        @('Checks','OK') | Set-Content -LiteralPath "$dir\workload-summary.csv"
        @('Frames,Windows,TimingStatus,MainMs,MeshMs,ComputeMs','2000,33,OK,85.0,20.0,40.0') |
            Set-Content -LiteralPath "$dir\gpu-summary.csv"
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
        & "$root\Compare-Route.ps1" -Output $out
        $records=@(Import-Csv -LiteralPath "$out\test17-program-comparison.csv")
        $rows=@{}
        foreach ($r in $records) {
            if ($r.Segment -eq 'Manual01-1') { $rows.Add($r.Program,$r) }
            elseif ($r.Segment -ne 'Manual02-2' -or $r.DeltaMs -or $r.ReviewOnlyDeltaMs) {
                throw 'Opening or incomplete capture was compared'
            }
        }
        if ($rows[$program].Compute17Target -ne 'True' -or $rows[$program].ObservedCompilations -ne '2' -or
            $rows[$mesh].Compute17Target -ne 'False') { throw 'Wrong compute target or compiler observations' }
        if ($rows['8bbcbda6008eaa37'].Status -ne 'Duplicate program' -or
            $rows['df11dcd012cd7382'].Status -ne 'T17 timing review' -or
            $rows['2dc364df5d3278b8'].Status -ne 'T16 only' -or
            $rows['1122334455667788'].Status -ne 'T17 only' -or
            $rows[$mesh].T17UsPerSpan -ne '31.25') { throw 'Program identity or coverage failure' }
        if ($amd) {
            if ($rows[$program].Status -ne 'Matched' -or [double]$rows[$program].DeltaMs -ne -0.28432 -or
                [double]$rows['MainMs'].DeltaMs -ne -5.3854 -or [double]$rows[$mesh].DeltaMs -ne -0.01903) {
                throw 'Wrong AMD reference or direction'
            }
            [IO.File]::WriteAllBytes("$out\Patrick T17 - AMD Profile.rgp",[byte[]]::new(0))
            & "$root\Compare-Route.ps1" -Output $out
            $missing=Import-Csv "$out\test17-program-comparison.csv" | Where-Object { $_.Segment -eq 'Manual01-1' -and $_.Program -eq 'MainMs' }
            if ($missing.Status -ne 'Profile mismatch' -or $missing.DeltaMs) { throw 'Scored a missing AMD trace' }
            [IO.File]::WriteAllBytes("$out\Patrick T17 - AMD Profile.rgp",[byte[]]::new(64))
            $note + 'TraceTriggerFrame=5000' | Set-Content -LiteralPath "$out\active-profile.txt"
            & "$root\Compare-Route.ps1" -Output $out
            $result=Import-Csv -LiteralPath "$out\test17-program-comparison.csv" |
                Where-Object { $_.Segment -eq 'Manual01-1' -and $_.Program -eq 'MainMs' }
            if ($result.Status -ne 'Profile mismatch' -or $result.DeltaMs -or $result.ReviewOnlyDeltaMs) {
                throw 'Compared a different trace trigger'
            }
        } elseif ($rows[$program].Status -ne 'T16 timing review' -or $rows[$program].DeltaMs -or
            [double]$rows[$program].ReviewOnlyDeltaMs -ne -0.28731 -or
            [double]$rows['MainMs'].ReviewOnlyDeltaMs -ne -3.4029) {
            throw 'Diagnostic review flag lost or mismatched reference'
        }
    }
    Write-Host 'Test 17 manual program comparison checks passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
