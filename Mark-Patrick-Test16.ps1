# One PresentMon process, exact QPC boundaries, and hotkeys scoped to this capture.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$Session,
    [string]$PresentMon, [int]$GameId, [int]$Seconds=120, [switch]$Split)
$ErrorActionPreference='Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$raw = Join-Path $Session 'continuous.csv'
$marks = Join-Path $Session 'markers.csv'
$freq = [Diagnostics.Stopwatch]::Frequency
if ($Split) {
    if (!(Test-Path $raw) -or !(Test-Path $marks)) { Write-Warning 'No marked data. Keeping raw logs.'; return }
    $events = @(Import-Csv $marks)
    $frames = @(Import-Csv $raw)
    if (!$frames.Count -or !$frames[0].PSObject.Properties['TimeInQPC']) { Write-Warning 'Missing PresentMon TimeInQPC. Keeping raw logs.'; return }
    foreach ($m in $events) {
        if ($m.Event -ne 'Start' -or $m.Scene -notin @('Indoor','FreeRoam','Demanding')) { continue }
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

if (!$PresentMon -or !$GameId) { throw 'Launch with Test16.ps1 Capture -Marked.' }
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
    public static int Register() {
        for (int k=0;k<=3;k++) {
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
    public static void Close() {
        for (int k=0;k<=3;k++) UnregisterHotKey(IntPtr.Zero,1400+k);
    }
}
'@
}
function Play-PatrickTone([int]$Pitch) {
    try { [Console]::Beep($Pitch,150) } catch { }
}
$conflict = [PatrickSceneKeys]::Register()
if ($conflict -ge 0) { throw "Ctrl+Shift+$conflict is unavailable. Close the conflicting app and retry." }
try {
    New-Item -Path $Session -ItemType Directory -ErrorAction Stop | Out-Null
    'Event,Scene,StartQPC,Frequency,Seconds,StartUTC' | Set-Content $marks -Encoding ASCII
    $pm = Start-Process -FilePath $PresentMon -ArgumentList @('--process_id',$GameId,'--output_file',('"' + $raw + '"'),
        '--qpc_time','--no_console_stats','--terminate_on_proc_exit','--timed','1800','--terminate_after_timed',
        '--session_name',("Patrick16-" + $GameId)) -NoNewWindow -PassThru
    $done = @{}
    if ($pm.HasExited) { throw 'PresentMon exited before capture.' }
    $record = $null
    $names = @('Cancel','Indoor','FreeRoam','Demanding')
    Write-Host "Ctrl+Shift+1 Indoor / 2 FreeRoam / 3 Demanding. Each lasts $Seconds seconds. Ctrl+Shift+0 cancels the current segment."
    Write-Host 'Ready. Exit the game after testing. Safety timeout is 30 minutes.'
    while (!$pm.HasExited) {
        $now = [Diagnostics.Stopwatch]::GetTimestamp()
        if ($record -and $now -ge $deadline) {
            $done[$name]=$true
            Add-Content -Path $marks -Value "End,$record" -Encoding ASCII
            $record=$null
            Write-Host "Finished $name"
            Play-PatrickTone 1100
            Play-PatrickTone 1400
        }
        $key = [PatrickSceneKeys]::Next()
        if ($key -lt 0 -or $key -gt 3) { Start-Sleep -Milliseconds 40; continue }
        if ($key -eq 0 -and $record) {
            Add-Content -Path $marks -Value "Cancel,$record" -Encoding ASCII
            $record=$null
            Write-Host 'Segment cancelled. Press its hotkey again to restart.'
            Play-PatrickTone 350
        } elseif ($key -eq 0 -or $record -or $done[$names[$key]]) {
            Play-PatrickTone 240
        } else {
            $name=$names[$key]
            $start=[Diagnostics.Stopwatch]::GetTimestamp()
            $utc=[datetime]::UtcNow.ToString('o')
            $deadline=$start+$freq*$Seconds
            $record="$name,$start,$freq,$Seconds,$utc"
            Add-Content -Path $marks -Value "Start,$record" -Encoding ASCII
            Write-Host "Measuring $name for $Seconds seconds"
            Play-PatrickTone 850
        }
    }
    if ($record) { Write-Warning 'Capture ended during a sample. Collect will retain the available frames.' }
    if ($pm.ExitCode -ne 0 -or !(Test-Path $raw)) { throw 'PresentMon did not finish normally. Run Collect for diagnostics.' }
    Write-Host 'PresentMon finished. Run Test16.ps1 Collect before relaunching.'
} finally { [PatrickSceneKeys]::Close() }
