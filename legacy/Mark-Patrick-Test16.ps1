# One PresentMon process, exact QPC boundaries, and hotkeys scoped to this capture.
[CmdletBinding()]
param([switch]$AutomaticDiscovery,[switch]$MeshKeys,[switch]$MarkBindings,[switch]$SampleRam,[switch]$EventKeys,[switch]$AmdWindow,[switch]$WaitForTail,[switch]$ObjectKeys,[switch]$Guided,
      [Parameter(Mandatory=$true)][string]$Session,
    [string]$PresentMon, [int]$GameId, [int]$Seconds=300, [switch]$Split, [switch]$Prearm)
$ErrorActionPreference='Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$raw = Join-Path $Session 'continuous.csv'
$marks = Join-Path $Session 'markers.csv'
$freq = [Diagnostics.Stopwatch]::Frequency
$anchor = Join-Path $Session 'opening-anchor.csv'
$readyFile = Join-Path $Session 'capture-ready.txt'
$stopFile = Join-Path $Session 'capture-stop.txt'
if ($Split) {
    if (!(Test-Path $raw) -or !(Test-Path $marks)) { Write-Warning 'No marked data. Keeping raw logs.'; return }
    $events = @(Import-Csv $marks)
    $frames = @(Import-Csv $raw)
    if (!$frames.Count -or !$frames[0].PSObject.Properties['TimeInQPC']) { Write-Warning 'Missing PresentMon TimeInQPC. Keeping raw logs.'; return }
    # Anchor the opening benchmark to the first game present, not launcher/menu waiting
    # before any frame exists. QPC and UTC use the same clock anchor as manual markers.
    if (Test-Path $anchor) {
        $a = Import-Csv $anchor | Select-Object -First 1
        $first = $frames | Where-Object { $_.Application -eq 'vodka.exe' -and $_.TimeInQPC -match '^\d+$' } |
            Sort-Object { [long]$_.TimeInQPC } | Select-Object -First 1
        if ($first) {
            $q = [long]$first.TimeInQPC
            $utc = [datetimeoffset]::Parse($a.UTC,$inv).AddSeconds(($q-[long]$a.QPC)/[double]$a.Frequency)
            $events = @([pscustomobject]@{Event='Start';Scene='Opening';StartQPC=$q;Frequency=$a.Frequency;Seconds=480;StartUTC=$utc.ToString('o')}) + $events
        }
    }
    # Re-collection must not leave stale exported segments.
    foreach ($old in (Get-ChildItem -LiteralPath $Session -Directory | Where-Object Name -match '^(Opening|Manual[0-9]+|Indoor|FreeRoam|Demanding)-[0-9]+$')) {
        Remove-Item -LiteralPath $old.FullName -Recurse -Force
    }
    foreach ($m in $events) {
        if ($m.Event -ne 'Start' -or $m.Scene -notmatch '^(Opening|Manual[0-9]+|Indoor|FreeRoam|Demanding)$') { continue }
        if ($events | Where-Object { $_.Event -eq 'Cancel' -and $_.StartQPC -eq $m.StartQPC }) { continue }
        $hz = [long]$m.Frequency
        $start = [long]$m.StartQPC
        $stop = $start + $hz * [long]$m.Seconds
        $begin = [datetimeoffset]::Parse($m.StartUTC,$inv)
        $part = Join-Path $Session ("{0}-{1}" -f $m.Scene,$start)
        New-Item -ItemType Directory -Force -Path $part | Out-Null
        @("CaptureStartUTC=$($begin.ToString('o'))","CaptureEndUTC=$($begin.AddSeconds([int]$m.Seconds).ToString('o'))",
          "RequestedSeconds=$($m.Seconds)","Scene=$($m.Scene)",'Route=False','Marked=True') | Set-Content (Join-Path $part 'capture-clock.txt')
        $slice = foreach ($row in $frames) {
            $q = 0L
            if (![long]::TryParse($row.TimeInQPC,[ref]$q) -or $q -lt $start -or $q -ge $stop) { continue }
            $ms = 1000.0*($q-$start)/$hz
            $dt = 0.0
            # Reject intervals straddling a transition even if their end is inside.
            if (![double]::TryParse($row.MsBetweenPresents,[Globalization.NumberStyles]::Float,$inv,[ref]$dt) -or $dt -le 0 -or $dt -gt $ms) { continue }
            $row | Add-Member NoteProperty TimeInMs ($ms.ToString('F6',$inv)) -Force -PassThru
        }
        if ($slice) {
            $slice | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $part 'Patrick-Test16-PresentMon.csv')
        } else { Write-Warning "No valid frames for $($m.Scene)." }
    }
    return
}

if (!$PresentMon -or (!$GameId -and !$Prearm)) { throw 'Enable benchmarking in Patrick Settings before launching.' }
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
    public static bool RegisterGuide(uint vk) {
        return (vk==0x78 || vk==0x77) && RegisterHotKey(IntPtr.Zero,1410,0x4006,vk);
    }
    public static void CloseGuide() {
        UnregisterHotKey(IntPtr.Zero,1410);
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
function Write-PatrickMarker([string]$Label) {
    $qpc=[Diagnostics.Stopwatch]::GetTimestamp()
    $markedAt=[datetimeoffset]::UtcNow
    Add-Content -LiteralPath (Join-Path $Session 'events.csv') -Value "$Label,$qpc,$($markedAt.UtcDateTime.ToString('o'))" -Encoding ASCII
    if ($MarkBindings) {
        Add-Content -LiteralPath (Join-Path $Session 'trace-ms.txt') -Value $markedAt.ToUnixTimeMilliseconds() -Encoding ASCII
    }
}
if ($Guided) {
    if (!$ObjectKeys -or !$EventKeys -or $AmdWindow) { throw 'Guided mode requires diagnostic object markers.' }
    . "$PSScriptRoot\dev\test24\Guide.ps1"
}
# Only the timer controls are required on builds with optional view markers.
# A conflict with any marker must not prevent automatic discovery.
$lastKey = if ($ObjectKeys -or $AutomaticDiscovery) { 1 } elseif ($EventKeys -and $MeshKeys) { 6 } elseif ($EventKeys) { 4 } else { 1 }
$conflict = [PatrickSceneKeys]::Register($lastKey)
if ($lastKey -eq 6 -and $conflict -ge 5) {
    Write-Warning 'Optional mesh or hitch shortcut is in use. Continuing with Ctrl+Shift+0 through 4.'
    $lastKey = 4
    $conflict = [PatrickSceneKeys]::Register($lastKey)
}
if ($conflict -ge 0) { throw "Ctrl+Shift+$conflict is unavailable. Close the conflicting app and retry." }
$pm = $null
$profileWindow = $null
$profileNext = 0L
$profileUntil = 0L
$lastDisplaySec = -1
$tailTicks = if ($WaitForTail) { 3L*$freq } else { 0L }
$profileTrigger = 0L
$profileManual = $null
$trace = 'Patrick16-' + [guid]::NewGuid().ToString('N')
$markerKeys=@()
$guideKey=$false
$guide=$null
$eventLabels=@('Focus','Lighting','Shadow','Geometry','Stutter','Road','Guardrail','Reference')
try {
    if (($ObjectKeys -or $AutomaticDiscovery) -and $EventKeys) {
        $lastMarker=if ($AutomaticDiscovery) { 6 } else { 9 }
        foreach ($key in 2..$lastMarker) {
            if (!$MeshKeys -and $key -in 5,6) { continue }
            if ([PatrickSceneKeys]::RegisterMarker($key)) { $markerKeys+=$key }
            else { Write-Warning "Ctrl+Shift+$key is unavailable. Skipping the $($eventLabels[$key-2]) marker." }
        }
    }
    if ($Guided) {
        $guideKey=Register-PatrickGuide24 { param($vk) [PatrickSceneKeys]::RegisterGuide($vk) }
        if (!$guideKey) {
            Write-Warning 'Guide shortcuts are busy. Automatic discovery continues. Use any available view markers below.'
        }
    }
    New-Item -Path $Session -ItemType Directory -ErrorAction Stop | Out-Null
    'Event,Scene,StartQPC,Frequency,Seconds,StartUTC' | Set-Content $marks -Encoding ASCII
    $target = if ($Prearm) { @('--process_name','vodka.exe') } else { @('--process_id',[string]$GameId) }
    if ($Prearm) {
        $qpc = [Diagnostics.Stopwatch]::GetTimestamp()
        $utc = [datetime]::UtcNow.ToString('o')
        @('QPC,Frequency,UTC',"$qpc,$freq,$utc") | Set-Content $anchor -Encoding ASCII
    }
    $pm = Start-Process -FilePath $PresentMon -ArgumentList ($target + @('--output_file',('"' + $raw + '"'),
        '--qpc_time','--no_console_stats','--terminate_on_proc_exit',
        '--session_name',$trace)) -NoNewWindow -PassThru -RedirectStandardError (Join-Path $Session 'presentmon-stderr.txt')
    $null = $pm.Handle
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (!$pm.HasExited -and $timer.Elapsed.TotalSeconds -lt 15) {
        & "$env:SystemRoot\System32\logman.exe" query $trace -ets *> $null
        if ($LASTEXITCODE -eq 0) { break }
        Start-Sleep -Milliseconds 150
    }
    if ($pm.HasExited -or $LASTEXITCODE -ne 0) { throw 'PresentMon failed to arm; check presentmon-stderr.txt.' }
    if ($AmdWindow) {
        try {
            if (!('Patrick.Test19.ProfileWindow' -as [type])) { Add-Type -Path "$PSScriptRoot\dev\test19\ProfileWindow.cs" }
            $nativePath=Join-Path (Split-Path $Session -Parent) 'Runtime\logs\native.csv'
            $profileWindow=[Patrick.Test19.ProfileWindow]::new($nativePath)
            if ($AutomaticDiscovery) { Write-Host 'Five-minute diagnostic window armed. AMD readings are optional.' }
            else { Write-Host 'AMD sensors armed. The five-minute window starts on sustained world geometry.' }
        } catch { Write-Warning "Live geometry detection unavailable. Keeping continuous data for report recovery. $_" }
    }
    if ($Prearm) { Set-Content $readyFile 'Ready' -Encoding ASCII }
    if ($EventKeys) {
        'Event,QPC,UTC' | Set-Content (Join-Path $Session 'events.csv') -Encoding ASCII
        if ($lastKey -eq 6) { Write-Host 'Ctrl+Shift+5 Geometry / 6 Stutter. Mark as soon as you notice it.' }
        if ($lastKey -ge 4) { Write-Host 'Ctrl+Shift+2 Focus / 3 Lighting / 4 Shadow. Press once per glitch.' }
        if ($markerKeys.Count) {
            $keys=foreach ($k in $markerKeys) { "$k $($eventLabels[$k-2])" }
            Write-Host "Optional markers    Ctrl+Shift plus $($keys -join ' / ')"
        }
    }
    $record = $null
    $serial = 0
    if ($Prearm) { Write-Host 'Opening: first 8 minutes of presents will be scored automatically.' }
    Write-Host "Ctrl+Shift+1 starts a $Seconds-second manual segment. Ctrl+Shift+0 cancels only the active manual segment."
    if ($AutomaticDiscovery) {
        Write-Host 'Use one manual drive per launch for the full discovery comparison. Exit the game to save.'
    } else { Write-Host 'Repeat the start shortcut for additional segments. Exit the game to save.' }
    if ($guideKey) {
        Write-Host "Park with the road in view. $guideKey starts the 18-second guide. Ctrl+Shift+0 stops the guide." -ForegroundColor Cyan
        Write-Host 'High tones cue each view for 6 seconds. 1 road, 2 guardrail, 3 reference looking away. Stay still after each low marker tone.'
    }
    $nextRam = 0L
    if ($SampleRam) {
        $ramFile = Join-Path $Session 'process-memory.csv'
        $gamePath = Join-Path (Split-Path $Session -Parent) 'Runtime\vodka.exe'
        $header = 'utc_ms,pid,working_set_bytes,private_bytes'
        if ($MeshKeys) { $header += ',obs_open,process_cpu_ms' }
        $header | Set-Content $ramFile -Encoding ASCII
    }
    while (!$pm.HasExited -and !(Test-Path $stopFile)) {
        if ($SampleRam -and [Diagnostics.Stopwatch]::GetTimestamp() -ge $nextRam) {
            $nextRam = [Diagnostics.Stopwatch]::GetTimestamp() + $freq
            try {
                foreach ($proc in [Diagnostics.Process]::GetProcessesByName('vodka')) {
                    try {
                        if ($proc.MainModule.FileName -eq $gamePath) {
                            $stampMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
                            $sample = "$stampMs,$($proc.Id),$($proc.WorkingSet64),$($proc.PrivateMemorySize64)"
                            if ($MeshKeys) {
                                $obs = $false
                                foreach ($imageName in 'obs64','obs32') {
                                    foreach ($recorder in [Diagnostics.Process]::GetProcessesByName($imageName)) {
                                        $obs = $true
                                        $recorder.Dispose()
                                    }
                                }
                                $sample += ",$([int]$obs),$([long]$proc.TotalProcessorTime.TotalMilliseconds)"
                            }
                            Add-Content $ramFile $sample -Encoding ASCII
                        }
                    } finally { $proc.Dispose() }
                }
            } catch { Write-Verbose "Skipped process memory sample: $_" }
        }
        $now = [Diagnostics.Stopwatch]::GetTimestamp()
        if ($profileWindow -and $now -ge $profileNext) {
            $profileNext=$now+[long]($freq/4)
            try {
                $profileTrigger=$profileWindow.Poll($false)
                if ($profileTrigger) {
                    $profileWindow.Dispose()
                    $profileWindow=$null
                    $ageMs=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()-$profileTrigger
                    if (!$profileManual) {
                        $profileUntil=$now+[long](($freq/1000.0)*(300000L-$ageMs))
                        Write-Host 'AMD sensor window started. Press Ctrl+Shift+1 at the usual checkpoint.' -ForegroundColor Cyan
                    }
                    Set-Content -LiteralPath "$Session\amd-trigger.txt" -Value $profileTrigger -Encoding Ascii
                }
            } catch {
                if ($profileWindow) { $profileWindow.Dispose(); $profileWindow=$null }
                Write-Warning "Live trigger unavailable. Keeping continuous data for the AMD report. $_"
            }
        }
        if ($WaitForTail -and $AmdWindow -and $profileManual -and $profileUntil -and !$record) {
            $secondsLeft=[math]::Ceiling(($profileUntil+$tailTicks-$now)/[double]$freq)
            if ($secondsLeft -gt 0 -and $secondsLeft -le 60 -and $secondsLeft -ne $lastDisplaySec -and
                ($secondsLeft -le 10 -or $secondsLeft % 10 -eq 0)) {
                Write-Host "AMD recording    $secondsLeft seconds remaining" -ForegroundColor Yellow
                $lastDisplaySec=$secondsLeft
            }
        }
        # The AMD analysis may slide its window forward for a late checkpoint.
        # Do not signal completion ahead of the manual end or the sensor tail.
        if ($AmdWindow -and $profileUntil -and $now -ge ($profileUntil+$tailTicks) -and
            (!$WaitForTail -or ($profileManual -and !$record))) {
            $profileUntil=0L
            if ($WaitForTail) {
                Write-Host 'Manual and AMD timers finished. You can exit the game. Coverage will be checked on save.' -ForegroundColor Green
            } else { Write-Host 'Five-minute AMD sensor window elapsed. Recording helpers close on game exit.' -ForegroundColor Green }
            Play-PatrickTone 650
            Play-PatrickTone 650
            Play-PatrickTone 650
        }
        if ($record -and $now -ge $deadline) {
            Add-Content -Path $marks -Value "End,$record" -Encoding ASCII
            $record=$null
            Write-Host "Finished $name"
            if ($AmdWindow -and $profileUntil -and ($profileUntil+$tailTicks) -gt $now) {
                $left=[math]::Ceiling(($profileUntil+$tailTicks-$now)/[double]$freq)
                Write-Host "AMD Profile is still recording. Keep driving about $left more seconds until the three low tones." -ForegroundColor Yellow
            }
            Play-PatrickTone 1100
            Play-PatrickTone 1400
        }
        $key = [PatrickSceneKeys]::Next()
        if ($guideKey -and $key -eq 10) {
            if ($record) {
                Write-Warning 'Finish the manual drive before starting the guide.'
                Play-PatrickTone 240
            } elseif (!$guide) {
                $guide=New-PatrickGuide24 ([Diagnostics.Stopwatch]::GetTimestamp())
            }
        }
        if ($guide) {
            if ($key -eq 0) {
                $guide=$null
                Write-Host "Guide cancelled. Recorded markers are retained. $guideKey starts a fresh sequence."
                Play-PatrickTone 350
                continue
            }
            $cue=Update-PatrickGuide24 $guide ([Diagnostics.Stopwatch]::GetTimestamp()) $freq
            if ($cue -is [string]) {
                $guide=$null
                if ($cue -eq 'Missed') {
                    Write-Warning "Cue timing interrupted. Earlier markers retained. Press $guideKey to repeat."
                    Play-PatrickTone 350
                } else {
                    Write-Host "Recorded Road, Guardrail and Reference. $guideKey repeats at another location." -ForegroundColor Green
                    Play-PatrickTone 900
                    Play-PatrickTone 1200
                }
            } elseif ($cue) {
                if ($cue.Mark) {
                    Write-PatrickMarker $cue.Label
                    Write-Host "$($cue.Label) marked. Hold for 2 more seconds." -ForegroundColor Green
                    Play-PatrickTone 500
                } else {
                    Write-Host "$($cue.Label)    $($cue.SecondsLeft) seconds remaining" -ForegroundColor Cyan
                    for ($i=0; $i -lt $cue.CueCount; $i++) {
                        if ($i) { Start-Sleep -Milliseconds 70 }
                        Play-PatrickTone 1250
                    }
                }
            }
            # Never mix the guided hold into a manual performance score.
            if ($key -eq 1) { Write-Warning 'Finish the guide before starting a manual drive.'; continue }
        }
        if ($EventKeys -and $key -ge 2 -and ($key -le $lastKey -or $key -in $markerKeys)) {
            $label=$eventLabels[$key-2]
            Write-PatrickMarker $label
            if ($key -ge 7) { Write-Host "$label marked." -ForegroundColor Green }
            Play-PatrickTone 900
            continue
        }
        if ($key -lt 0 -or $key -gt 1) { Start-Sleep -Milliseconds 40; continue }
        if ($key -eq 0 -and $record) {
            Add-Content -Path $marks -Value "Cancel,$record" -Encoding ASCII
            $record=$null
            if ($AmdWindow -and $name -eq $profileManual) {
                $profileManual=$null
                $profileUntil=0L
                if ($profileTrigger) {
                    $remaining=$profileTrigger+300000L-[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
                    if ($remaining -gt 0) { $profileUntil=$now+[long](($freq/1000.0)*$remaining) }
                }
            }
            Write-Host 'Manual segment cancelled. Opening benchmark is unaffected.'
            Play-PatrickTone 350
        } elseif ($key -eq 0 -or $record) {
            Play-PatrickTone 240
        } else {
            $serial++
            $name='Manual{0:D2}' -f $serial
            $start=[Diagnostics.Stopwatch]::GetTimestamp()
            $utc=[datetime]::UtcNow.ToString('o')
            $deadline=$start+$freq*$Seconds
            $record="$name,$start,$freq,$Seconds,$utc"
            Add-Content -Path $marks -Value "Start,$record" -Encoding ASCII
            if ($AmdWindow -and !$profileManual) {
                $profileManual=$name
                $lastDisplaySec=-1
                if (!$profileTrigger) { $profileUntil=$start+300L*$freq }
                if ($deadline -gt $profileUntil) {
                    $profileUntil=$deadline
                    Write-Host 'AMD window shifted to include the full manual drive.' -ForegroundColor Cyan
                } else {
                    Write-Host 'AMD window includes this manual drive. Wait for both timers.' -ForegroundColor Cyan
                }
            }
            Write-Host "Measuring $name for $Seconds seconds"
            Play-PatrickTone 850
        }
    }
    if ($WaitForTail -and $profileManual -and $profileUntil) {
        Write-Warning 'Game exited before the AMD timer finished. Check sensor and frame coverage in the ZIP.'
    }
    if ($guide) { Write-Warning 'Guide ended early. Only confirmed view markers were saved.' }
    if ($record) { Write-Warning 'Capture ended during a sample. Collect retains partial data, not a complete score.' }
} finally {
    if ($profileWindow) { $profileWindow.Dispose() }
    if ($guideKey) { [PatrickSceneKeys]::CloseGuide() }
    [PatrickSceneKeys]::Close($lastKey)
    foreach ($key in $markerKeys) { [PatrickSceneKeys]::CloseMarker($key) }
    if ($pm) {
        $forced=$false
        if (!$pm.WaitForExit(3000)) {
            & $PresentMon --session_name $trace --terminate_existing_session | Out-Null
            if (!$pm.WaitForExit(7000)) { $forced=$true; $pm.Kill() }
        }
        $pm.WaitForExit()
        # Start-Process may return before .NET retains the process handle.
        # A missing exit code should remain unknown, never an invented zero.
        $exitCode=$pm.ExitCode
        $pm.Dispose()
        @("PresentMonExit=$exitCode","ForcedStop=$forced","EndedUTC=$([datetime]::UtcNow.ToString('o'))") | Set-Content (Join-Path $Session 'capture-status.txt') -Encoding ASCII
        if ($null -eq $exitCode) { Write-Warning 'PresentMon exit status unavailable. Check timestamp coverage.' }
        elseif ($exitCode -ne 0 -or $forced) { Write-Warning "PresentMon exited with code $exitCode. Retaining data." }
    }
}
