param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test62 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\NaviReference.ps1"
$work=Join-Path $Root ('navi-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)
try {
    $records=@('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents')
    $records+=@(foreach ($i in 1..1799) {
        $q=1000+100*$i
        "larp.exe,42,0x1,$q,100"
        "vodka.exe,42,0x1,$q,20"
        "larp.exe,81,0x2,$q,20"
    })
    $records+='larp.exe,81,0x2,180950,20'
    foreach ($normal in $true,$false) {
        $session=Join-Path $work "Capture-$normal"
        [void](New-Item -ItemType Directory -Path $session)
        $records | Set-Content "$session\continuous.csv" -Encoding ASCII
        @('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
            'Start,Manual01,1000,1000,180,2026-01-01T00:00:00Z','End,Manual01,1000,1000,180,2026-01-01T00:00:00Z',
            'Start,Manual02,1010,1000,180,2026-01-01T00:00:01Z','Cancel,Manual02,1010,1000,180,2026-01-01T00:00:01Z',
            'Start,Manual03,1020,1000,180,2026-01-01T00:00:02Z') | Set-Content "$session\markers.csv" -Encoding ASCII
        $exitValue=if ($normal) { '0' } else { '' }
        @("PresentMonExit=$exitValue",'ForcedStop=False') | Set-Content "$session\capture-status.txt"
        $zip=Export-NaviReference62 -Session $session -GameId 42 -Desktop $work
        $out=Join-Path $work "Results-$normal"
        [IO.Compression.ZipFile]::ExtractToDirectory($zip,$out)
        $files=@(Get-ChildItem -File -Recurse -LiteralPath $out)
        $expected='capture-clock.txt','scene-summary.csv','frame-windows.csv','frame-summary.csv','per-second.csv'
        if ($files.Count -ne 5 -or @(Compare-Object $expected $files.Name).Count -or
            @($files | Where-Object { $_.Directory.Name -ne 'Manual01' }).Count) { throw 'Unexpected file or incomplete segment in external timing ZIP' }
        $summary=Import-Csv -LiteralPath "$out\Manual01\scene-summary.csv"
        if ($summary.Complete -ne "$normal" -or $summary.Frames -ne '1799' -or [double]$summary.AverageFPS -ne 10 -or
            $summary.Settings -notlike '*unverified*' -or $summary.Source -notlike 'External*' -or
            (!$normal -and $summary.RecorderStatus -notlike '*review only*')) { throw "Invalid external timing result $summary" }
    }
    Write-Host 'Verified Larp-Navi timing isolation, markers, recorder status and ZIP contents.'
} finally { Remove-Item -LiteralPath $work -Recurse -Force }
