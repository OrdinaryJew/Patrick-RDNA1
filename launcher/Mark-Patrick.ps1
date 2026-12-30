# Single PresentMon trace scoped to the launched PID. Recovery reads only saved clock data.
[CmdletBinding(DefaultParameterSetName='Record')]
param(
    [Parameter(Mandatory)][string]$Session,
    [Parameter(ParameterSetName='Record',Mandatory)][string]$PresentMon,
    [Parameter(ParameterSetName='Record',Mandatory)][ValidateRange(1,2147483647)][int]$GameId,
    [Parameter(ParameterSetName='Record')][string]$AmdSampler,
    [Parameter(ParameterSetName='Record')][switch]$SoftwareTrace,
    [Parameter(ParameterSetName='Export',Mandatory)][switch]$Split
)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$Session = (Get-Item -LiteralPath $Session).FullName
$modeFile = Join-Path $Session 'mode.txt'
$external = [IO.File]::Exists($modeFile) -and [IO.File]::ReadAllText($modeFile).Trim() -ceq 'External'
$image = if ($external) { 'larp.exe' } else { 'PatrickRuntime.exe' }
$raw = Join-Path $Session 'continuous.csv'
$marks = Join-Path $Session 'markers.csv'
$anchor = Join-Path $Session 'opening-anchor.csv'
$status = Join-Path $Session 'capture-status.txt'
$stopFile = Join-Path $Session 'capture-stop.txt'
if ($Split) {
    foreach ($file in $raw,$marks,$anchor) {
        if (![IO.File]::Exists($file)) { Write-Warning "Missing $file. Keeping raw logs."; return }
    }
    $a = Import-Csv -LiteralPath $anchor | Select-Object -First 1
    if (!$a -or $a.ProcessID -notmatch '^[1-9][0-9]*$' -or [long]$a.Frequency -le 0) {
        Write-Warning 'Missing process or timing anchor. Keeping raw logs.'
        return
    }
    $events = @(Import-Csv -LiteralPath $marks)
    $frames = @(Import-Csv -LiteralPath $raw | Where-Object {
        $_.Application -eq $image -and $_.ProcessID -eq $a.ProcessID -and $_.TimeInQPC -match '^[0-9]+$'
    })
    if (!$frames.Count) { Write-Warning "No matching $image timestamps. Keeping raw logs."; return }
    $exitLines = @(if ([IO.File]::Exists($status)) { Get-Content -LiteralPath $status })
    $clean = $exitLines -contains 'PresentMonExit=0' -and $exitLines -contains 'ForcedStop=False' -and
        $exitLines -contains 'TargetExited=True' -and
        ($exitLines -contains 'StopMethod=Automatic' -or $exitLines -contains 'StopMethod=SessionClosed')
    if (!$clean) { Write-Warning 'Recorder exit unverified. Timing results will be marked incomplete.' }

    # The first observed present starts the opening clock. Never mix subsequent launches.
    $first = $frames | Sort-Object { [long]$_.TimeInQPC } | Select-Object -First 1
    $q = [long]$first.TimeInQPC
    $freq = [long]$a.Frequency
    $utc = [datetimeoffset]::Parse($a.UTC,$inv).AddSeconds(($q-[long]$a.QPC)/[double]$freq)
    $opening = [pscustomobject]@{Scene='Opening';StartQPC=$q;Seconds=480;StartUTC=$utc.ToString('o')}
    # An external process is already running when attached. Only time explicit manual drives.
    $segments = @($events | Where-Object {
        $_.Event -eq 'Start' -and $_.Scene -match '^Manual[0-9]+$' -and $_.StartQPC -match '^[0-9]+$' -and
        $_.Frequency -eq $a.Frequency -and $_.Seconds -eq '180'
    })
    if (!$external) { $segments = @($opening) + $segments }
    foreach ($m in $segments) {
        $closed = $m.Scene -eq 'Opening'
        if (!$closed) {
            $pair = @($events | Where-Object { $_.Scene -eq $m.Scene })
            if ($pair.Event -contains 'Cancel') { continue }
            $closed = $pair.Count -eq 2 -and $pair[1].Event -eq 'End' -and
                $pair[1].StartQPC -eq $m.StartQPC -and $pair[1].StartUTC -eq $m.StartUTC -and
                $pair[1].Frequency -eq $m.Frequency -and $pair[1].Seconds -eq $m.Seconds
        }
        $start = [long]$m.StartQPC
        $stop = $start + $freq * [long]$m.Seconds
        $begin = [datetimeoffset]::Parse($m.StartUTC,$inv)
        $part = Join-Path $Session ("{0}-{1}" -f $m.Scene,$start)
        [void][IO.Directory]::CreateDirectory($part)
        if ((Get-Item -LiteralPath $part).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected link $part" }
        $csv = Join-Path $part 'Patrick-PresentMon.csv'
        foreach ($derived in 'Patrick-PresentMon.csv','frame-summary.csv','scene-summary.csv','frame-windows.csv','per-second.csv','capture-validation.txt') {
            [IO.File]::Delete((Join-Path $part $derived))
        }
        @("CaptureStartUTC=$($begin.ToString('o'))","CaptureEndUTC=$($begin.AddSeconds([int]$m.Seconds).ToString('o'))",
          "RequestedSeconds=$($m.Seconds)","Scene=$($m.Scene)","RecorderOK=$clean","MarkerOK=$closed") |
            Set-Content -LiteralPath "$part\capture-clock.txt" -Encoding ASCII
        $slice = @(foreach ($row in $frames) {
            $q = [long]$row.TimeInQPC
            if ($q -lt $start -or $q -ge $stop) { continue }
            $ms = 1000.0*($q-$start)/$freq
            $dt = 0.0
            # Reject intervals straddling the start, even if their end is inside.
            if (![double]::TryParse($row.MsBetweenPresents,[Globalization.NumberStyles]::Float,$inv,[ref]$dt) -or
                [double]::IsNaN($dt) -or $dt -le 0 -or $dt -gt $ms) { continue }
            $row | Add-Member NoteProperty TimeInMs ($ms.ToString('F6',$inv)) -Force -PassThru
        })
        if ($slice.Count -lt 2) { Write-Warning "Insufficient frames for $($m.Scene)."; continue }
        $slice | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath $csv
        & "$PSScriptRoot\Measure-Patrick.ps1" -Csv $csv -Output $part -Application $image
    }
    return
}

foreach ($file in $raw,$marks,$anchor,$status,$stopFile) {
    if ([IO.File]::Exists($file)) { throw 'Use a fresh Patrick capture folder for each launch.' }
}
$game = [Diagnostics.Process]::GetProcessById($GameId)
if ($game.ProcessName -ne [IO.Path]::GetFileNameWithoutExtension($image)) { throw "Capture requires a running $image." }
$freq = [Diagnostics.Stopwatch]::Frequency
if (!( 'PatrickSceneKeys' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class PatrickSceneKeys {
    [StructLayout(LayoutKind.Sequential)]
    struct Msg {
        public IntPtr hwnd;
        public uint message;
        public UIntPtr key;
        public IntPtr data;
        public uint time;
        public int x, y;
        public uint reserved;
    }
    [DllImport("user32.dll", SetLastError=true)]
    static extern bool RegisterHotKey(IntPtr w, int id, uint modifiers, uint vk);
    [DllImport("user32.dll")]
    static extern bool UnregisterHotKey(IntPtr w, int id);
    [DllImport("user32.dll", EntryPoint="PeekMessageW")]
    static extern bool PeekMessage(out Msg msg, IntPtr w, uint lo, uint hi, uint remove);
    public static int Register(int last) {
        for (int k=0;k<=last;k++) {
            if (!RegisterHotKey(IntPtr.Zero, 1400+k, 0x4006, (uint)(0x30+k))) {
                for (int j=0;j<k;j++) UnregisterHotKey(IntPtr.Zero,1400+j);
                return k;
            }
        }
        return -1;
    }
    public static int Next() {
        Msg msg;
        if (!PeekMessage(out msg,IntPtr.Zero,0x312,0x312,1)) return -1;
        return (int)msg.key.ToUInt32()-1400;
    }
    // Additional scene labels are optional. A single shortcut conflict
    // must never interrupt the recorder or disable the other labels.
    public static bool RegisterMarker(int key) {
        return key>=2 && key<=9 && RegisterHotKey(IntPtr.Zero,1400+key,0x4006,(uint)(0x30+key));
    }
    public static void CloseMarker(int key) {
        if (key>=2 && key<=9) UnregisterHotKey(IntPtr.Zero,1400+key);
    }
    public static void Close(int last) {
        for (int k=0;k<=last;k++) UnregisterHotKey(IntPtr.Zero,1400+k);
    }
}
'@
}
function Play-PatrickTone([int]$Pitch) {
    try { [Console]::Beep($Pitch,150) } catch { }
}
$trace = 'Patrick63-' + [guid]::NewGuid().ToString('N')
$pm = $amd = $record = $null
$markerKeys = @()
$eventLabels = @('Focus','Lighting','Shadow','Geometry','Stutter','Road','Guardrail','Reference')
$serial = 0
$nextRam = 0L
$ramFile = Join-Path $Session 'process-memory.csv'
$conflict = [PatrickSceneKeys]::Register(1)
try {
    if ($external -and $conflict -ge 0) { throw "External comparison requires Ctrl+Shift+$conflict. Close the conflicting app and retry." }
    if ($conflict -ge 0) { Write-Warning "Ctrl+Shift+$conflict in use. Only the automatic benchmark will run." }
    $qpc = [Diagnostics.Stopwatch]::GetTimestamp()
    $utc = [datetime]::UtcNow.ToString('o')
    @('QPC,Frequency,UTC,ProcessID',"$qpc,$freq,$utc,$GameId") | Set-Content -LiteralPath $anchor -Encoding ASCII
    'Event,Scene,StartQPC,Frequency,Seconds,StartUTC' | Set-Content -LiteralPath $marks -Encoding ASCII
    if (!$external) {
        'utc_ms,pid,working_set_bytes,private_bytes,obs_open,process_cpu_ms' | Set-Content -LiteralPath $ramFile -Encoding ASCII
        'Event,QPC,UTC' | Set-Content -LiteralPath "$Session\events.csv" -Encoding ASCII
    }
    $arguments = @('--process_id',[string]$GameId,'--output_file',('"' + $raw + '"'),
        '--qpc_time','--no_console_stats','--terminate_on_proc_exit','--session_name',$trace)
    # The WARP test has no hardware display or GPU queues. Player captures always use full telemetry.
    if ($SoftwareTrace) { $arguments += @('--no_track_display','--no_track_gpu','--no_track_input') }
    $pm = Start-Process -FilePath $PresentMon -ArgumentList $arguments -NoNewWindow -PassThru -RedirectStandardError "$Session\presentmon-stderr.txt"
    $null = $pm.Handle
    if (!$external -and $AmdSampler) {
        try {
            $amd = Start-Process -FilePath $AmdSampler -WorkingDirectory $Session -ArgumentList ([string]$GameId) -NoNewWindow -PassThru
            $null = $amd.Handle
        } catch { Write-Warning "Optional AMD sensors unavailable. $_" }
    }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!$pm.HasExited -and $timer.Elapsed.TotalSeconds -lt 15) {
        & "$env:SystemRoot\System32\logman.exe" query $trace -ets *> $null
        if ($LASTEXITCODE -eq 0) { break }
        Start-Sleep -Milliseconds 150
    }
    if ($pm.HasExited -or $LASTEXITCODE -ne 0) { throw 'PresentMon failed to arm. Check presentmon-stderr.txt.' }
    Set-Content -LiteralPath "$Session\capture-ready.txt" -Value 'Ready' -Encoding ASCII
    if ($external) { Write-Host 'External Larp-Navi timing only. Exit Larp-Navi normally after the end tones.' }
    else { Write-Host 'Patrick is recording the first 8 minutes from the first observed frame.' }
    if ($conflict -lt 0) {
        Write-Host 'Ctrl+Shift+1 starts a 3-minute drive. Ctrl+Shift+0 cancels the current drive.'
        foreach ($key in 2..9) {
            if ($external) { break }
            if ([PatrickSceneKeys]::RegisterMarker($key)) { $markerKeys += $key }
        }
        if (!$external -and [IO.File]::ReadAllText($modeFile).Trim() -eq 'Diagnostic') {
            foreach ($key in 7..9) {
                if ($markerKeys -notcontains $key) {
                    Write-Warning "Ctrl+Shift+$key unavailable. The $($eventLabels[$key-2]) view cannot be marked."
                }
            }
        }
        if ($markerKeys.Count) {
            $keys = foreach ($k in $markerKeys) { "$k $($eventLabels[$k-2])" }
            Write-Host "Optional markers    Ctrl+Shift plus $($keys -join ' / ')"
        }
    }
    while (!$game.HasExited -and !$pm.HasExited -and ![IO.File]::Exists($stopFile)) {
        $now = [Diagnostics.Stopwatch]::GetTimestamp()
        if ($record -and $now -ge $deadline) {
            Add-Content -LiteralPath $marks -Value "End,$record" -Encoding ASCII
            $record = $null
            Write-Host "Finished $name"
            Play-PatrickTone 1100
            Play-PatrickTone 1400
        }
        $key = [PatrickSceneKeys]::Next()
        if ($key -eq 0 -and $record) {
            Add-Content -LiteralPath $marks -Value "Cancel,$record" -Encoding ASCII
            $record = $null
            if ($external) { Write-Host 'External drive cancelled.' }
            else { Write-Host 'Drive cancelled. The opening benchmark continues.' }
            Play-PatrickTone 350
        } elseif ($key -eq 1 -and !$record) {
            $serial++
            $name = 'Manual{0:D2}' -f $serial
            $start = [Diagnostics.Stopwatch]::GetTimestamp()
            $utc = [datetime]::UtcNow.ToString('o')
            $deadline = $start + $freq * 180L
            $record = "$name,$start,$freq,180,$utc"
            Add-Content -LiteralPath $marks -Value "Start,$record" -Encoding ASCII
            Write-Host "Measuring $name for 180 seconds"
            Play-PatrickTone 850
        } elseif ($key -in 0,1) {
            Play-PatrickTone 240
        } elseif ($key -in $markerKeys) {
            $q = [Diagnostics.Stopwatch]::GetTimestamp()
            $label = $eventLabels[$key-2]
            Add-Content -LiteralPath "$Session\events.csv" -Value "$label,$q,$([datetime]::UtcNow.ToString('o'))" -Encoding ASCII
            Play-PatrickTone 900
        }
        if (!$external -and $now -ge $nextRam) {
            $nextRam = $now + $freq
            try {
                $game.Refresh()
                $obs = $false
                foreach ($imageName in 'obs64','obs32') {
                    foreach ($recorder in [Diagnostics.Process]::GetProcessesByName($imageName)) {
                        $obs = $true
                        $recorder.Dispose()
                    }
                }
                $sample = "$([DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()),$GameId,$($game.WorkingSet64),$($game.PrivateMemorySize64),$([int]$obs),$([long]$game.TotalProcessorTime.TotalMilliseconds)"
                Add-Content -LiteralPath $ramFile -Value $sample -Encoding ASCII
            } catch { Write-Verbose "Skipped process memory sample. $_" }
        }
        Start-Sleep -Milliseconds 40
    }
    if ($record) { Write-Warning 'Manual drive ended early. Its timings will be marked incomplete.' }
    if ($pm.HasExited -and !$game.HasExited) { Write-Warning "PresentMon ended before $image. Check the timing coverage." }
} finally {
    if ($conflict -lt 0) { [PatrickSceneKeys]::Close(1) }
    foreach ($key in $markerKeys) { [PatrickSceneKeys]::CloseMarker($key) }
    $targetExited = $game.HasExited
    $game.Dispose()
    Set-Content -LiteralPath $stopFile -Value 'Stop' -Encoding ASCII
    if ($pm) {
        $forced = $false
        $method = 'Automatic'
        if (!$pm.WaitForExit(3000)) {
            # On a quiet desktop there may be no later present to advance
            # PresentMon's exit event. End only our named ETW session and let
            # the recorder flush its own CSV. A killed process is never valid.
            & $PresentMon --session_name $trace --terminate_existing_session | Out-Null
            $method = if ($LASTEXITCODE -eq 0) { 'SessionClosed' } else { 'SessionCloseFailed' }
            if (!$pm.WaitForExit(7000)) {
                $forced = $true
                $method = 'Killed'
                $pm.Kill()
            }
        }
        $pm.WaitForExit()
        $exitCode = $pm.ExitCode
        $pm.Dispose()
        @("PresentMonExit=$exitCode","ForcedStop=$forced","TargetExited=$targetExited","StopMethod=$method","EndedUTC=$([datetime]::UtcNow.ToString('o'))") |
            Set-Content -LiteralPath $status -Encoding ASCII
        if (![IO.File]::Exists($raw)) { Write-Warning 'PresentMon returned no frame CSV. See presentmon-stderr.txt in the report.' }
    }
    if ($amd) {
        if (!$amd.WaitForExit(3000)) { $amd.Kill(); $amd.WaitForExit() }
        $amdCode = $amd.ExitCode
        $amd.Dispose()
        "SamplerExit=$amdCode" | Set-Content -LiteralPath "$Session\amd-status.txt" -Encoding ASCII
        if ($null -eq $amdCode -or $amdCode -ne 0) { Write-Warning 'AMD sensor coverage may be missing.' }
    }
}
