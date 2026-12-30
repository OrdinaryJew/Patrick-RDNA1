param([string]$Root=[IO.Path]::GetTempPath())
$ErrorActionPreference='Stop'
$folder=Join-Path $Root ('compact40-'+[guid]::NewGuid().ToString('N'))
$segment='Manual01-123'
$part=Join-Path $folder $segment
$script=Join-Path $PSScriptRoot 'Compact.ps1'
$profileFile=Join-Path $folder 'active-profile.txt'
$captures=Join-Path $folder 'test54-capture.csv'
$timeline=Join-Path $part 'bottleneck-windows.csv'
$raw=Join-Path $folder 'patrick-compact40.txt'
$report=Join-Path $folder 'test54-compact.csv'
[void][IO.Directory]::CreateDirectory($part)
try {
    @('Generation=54','CaptureMode=Clean') | Set-Content -LiteralPath $profileFile
    $capture=@('Segment,Mode,Status,ManualComplete,ManualEnded,BenchmarkEligible',
        "$segment,Clean,Complete,True,True,True")
    $capture | Set-Content -LiteralPath $captures
    $windows=@('StartSecond,UTCms,Complete,native_present_ok_delta,mesh_global_barriers_delta,immediate_indirect_delta,mesh_scoped_uavs_delta,raster36_commands_delta,mesh19_index_dispatches_delta',
        '0,1000.25,True,100,200,200,80,320,100','10,11000.25,False,300,400,400,200,400,120')
    $windows | Set-Content -LiteralPath $timeline
    $lines=@('UtcMs,Epoch,Grouped,UploadsSaved,HeadersOmitted,Unproven,Counted,Multi,Split,Other',
        '1000,4,12,3,12,1,2,3,4,5','1100,8,24,9,24,2,4,6,8,10',
        '180600,2008,324,109,324,12,24,36,48,60','181001,2012,330,111,330,14,27,39,51,63')
    $lines | Set-Content -LiteralPath $raw
    & $script -Output $folder
    $row=Import-Csv -LiteralPath $report
    if ($row.SnapshotStatus -ne 'Observed' -or $row.SamplePresents -ne '2000' -or
        $row.ImmediateBarriersSampled -ne '150' -or $row.Unproven -ne '10' -or
        $row.CompactCommands -ne '300' -or $row.HeaderWriteBytesAvoided -ne '7200' -or
        $row.RootUploadsAvoided -ne '100' -or $row.GlobalBarriersPerPresent -ne '2' -or
        $row.CompleteWindows -ne '1') { throw 'Compact 40 mixed native windows and sidecar samples.' }
    foreach ($bad in '181002,2016,1,112,333,20,30,40,55,64','181002,2012,335,112,333,20,30,40,55,64','bad') {
        $lines+$bad | Set-Content -LiteralPath $raw
        & $script -Output $folder -WarningAction SilentlyContinue
        $row=Import-Csv -LiteralPath $report
        if ($row.SnapshotStatus -ne 'Rejected' -or $row.RootUploadsAvoided -or $row.GlobalBarriers -ne '200') {
            throw 'Invalid snapshot accepted or independent frame evidence lost.'
        }
    }
    $capture -replace 'Clean','Diagnostic' | Set-Content -LiteralPath $captures
    @('Generation=54','CaptureMode=Diagnostic') | Set-Content -LiteralPath $profileFile
    $lines | Set-Content -LiteralPath $raw
    & $script -Output $folder -WarningAction SilentlyContinue
    if ((Import-Csv -LiteralPath $report).SnapshotStatus -ne 'Rejected') {
        throw 'Missing diagnostic headers accepted.'
    }
    [IO.File]::Delete($raw)
    & $script -Output $folder
    if ((Import-Csv -LiteralPath $report).SnapshotStatus -ne 'Unavailable') {
        throw 'Missing snapshot treated as evidence.'
    }
    $windows+$windows[1] | Set-Content -LiteralPath $timeline
    & $script -Output $folder
    if ([IO.File]::Exists($report)) { throw 'Duplicate windows or stale results retained.' }
} finally {
    foreach ($file in $report,$raw,$timeline,$captures,$profileFile) { [IO.File]::Delete($file) }
    [IO.Directory]::Delete($part)
    [IO.Directory]::Delete($folder)
}
