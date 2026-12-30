[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test57-coverage.csv'
$details=Join-Path $Output 'test57-blockers.csv'
Assert-PlainPath $dest
Assert-PlainPath $details
[IO.File]::Delete($details)
[IO.File]::Delete($dest)

function Read-Text45([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 64KB) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
    }
}
$meta=Read-Text45 'active-profile.txt'
if ($meta.Generation -cne '57' -or $meta.Rendering57 -cne 'Candidate' -or $meta.CoarseGpu -ceq 'True' -or
    $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True') { return }

# Join completed, nonoverlapping 180-second diagnostics independently of the
# replay report. Missing command evidence cannot promote or hide a trial.
function Read-Small45([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$segments=@(Read-Small45 'test57-capture.csv')
$markers=@(Read-Small45 'markers.csv')
if (!$segments.Count -or $segments.Count -gt 16) { return }
$windows=[ordered]@{}
foreach ($row in $segments) {
    $id=$row.Segment
    if ($id -cnotmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z') { continue }
    $scene=$Matches[1]; $qpc=$Matches[2]
    if ($row.Mode -cne 'Diagnostic' -or $row.Status -cne 'Complete' -or $row.ManualEnded -cne 'True' -or
        $row.ManualComplete -cne 'True' -or $row.BenchmarkEligible -cne 'True' -or
        @($segments | Where-Object Segment -ceq $id).Count -ne 1) { continue }
    $marks=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($marks.Count -ne 1 -or $marks[0].Seconds -cne '180') { continue }
    $clock=Read-Text45 "$id\capture-clock.txt"
    if ($clock.Scene -cne $scene -or $clock.RequestedSeconds -cne '180' -or $clock.Marked -cne 'True') { continue }
    $inv=[Globalization.CultureInfo]::InvariantCulture
    try {
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        if ([DateTimeOffset]::Parse($marks[0].StartUTC,$inv) -ne $start -or
            ([DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
    } catch { continue }
    $ms=$start.ToUnixTimeMilliseconds()
    if ($ms -lt 1000000000000L -or $ms -gt 9999999999999L) { continue }
    foreach ($earlier in $windows.Values) { if ([Math]::Abs($earlier-$ms) -lt 180000) { return } }
    $windows[$id]=$ms
}
if (!$windows.Count) { return }

# Native logging is asynchronous and bounded. Each record represents one
# observation, even when several attempts have identical millisecond stamps.
# Stream the raw file here instead of retaining 131072 PowerShell objects.
if (!('Patrick.Test57.Coverage45' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;
namespace Patrick.Test57 {
    public sealed class Site45 {
        public int Window, Rows, Locators, Minute1, Minute2, Minute3;
        public ulong MinBytes = UInt64.MaxValue, MaxBytes;
        public string Mesh, Pixel, Result, Reason, Slot, Dword;
    }
    public sealed class Coverage45 {
        public readonly Dictionary<string,Site45> Sites = new Dictionary<string,Site45>();
        public int[] Observed, Sealed;
        public string Status;
        static ulong Number(string s) {
            return UInt64.Parse(s, System.Globalization.NumberStyles.None, System.Globalization.CultureInfo.InvariantCulture);
        }
        public static Coverage45 Load(string path, long[] starts) {
            var survey = new Coverage45 { Observed = new int[starts.Length], Sealed = new int[starts.Length] };
            var shape = new Regex(@"\A[1-9][0-9]{12},(?:[a-f0-9]{16},){2}[0-9]{1,20},(?:Sealed|Table|Root|Guarded|Limit|Risk),[A-Za-z][A-Za-z0-9_]{0,63},[0-9]{0,3},[0-9]{0,10},[0-9]{1,20},[01],[0-9]{1,20},[0-9]{1,20}\z");
            int count = 0; bool truncated = false;
            using (var stream = File.OpenRead(path)) {
                if (stream.Length == 0 || stream.Length > 48L*1024*1024) throw new InvalidDataException();
                stream.Seek(-1, SeekOrigin.End);
                truncated = stream.ReadByte() != 10;
                stream.Seek(0, SeekOrigin.Begin);
                using (var input = new StreamReader(stream)) {
                    if (input.ReadLine() != "UtcMs,Mesh,Pixel,Epoch,Result,Reason,Slot,Dword,Bytes,Locator,Tables,RootViews")
                        throw new InvalidDataException();
                    string line;
                    while ((line = input.ReadLine()) != null) {
                        // A terminated record with malformed data invalidates the
                        // file. Discard only a bounded final fragment after a valid row.
                        if (truncated && input.Peek() == -1) {
                            if (count == 0 || line.Length > 320) throw new InvalidDataException();
                            break;
                        }
                        if (++count > 131072 || line.Length > 320 || !shape.IsMatch(line)) throw new InvalidDataException();
                        string[] f = line.Split(',');
                        long time = (long)Number(f[0]);
                        Number(f[3]); Number(f[10]); Number(f[11]);
                        ulong bytes = Number(f[8]);
                        bool snapshot = f[4] == "Sealed";
                        if (snapshot != (f[5] == "PrivateSnapshot") ||
                            (f[6].Length != 0 && Number(f[6]) > 255) ||
                            (f[7].Length != 0 && Number(f[7]) >= UInt32.MaxValue)) throw new InvalidDataException();
                        for (int i = 0; i < starts.Length; i++) {
                            long offset = time - starts[i];
                            if (offset < 0 || offset >= 180000) continue;
                            survey.Observed[i]++;
                            if (snapshot) survey.Sealed[i]++;
                            string key = i+"/"+String.Join(",",f,1,2)+"/"+String.Join(",",f,4,4);
                            Site45 site;
                            if (!survey.Sites.TryGetValue(key, out site)) {
                                site = new Site45 { Window=i, Mesh=f[1], Pixel=f[2], Result=f[4], Reason=f[5], Slot=f[6], Dword=f[7] };
                                survey.Sites.Add(key, site);
                            }
                            site.Rows++;
                            if (f[9] == "1") site.Locators++;
                            if (offset < 60000) site.Minute1++;
                            else if (offset < 120000) site.Minute2++;
                            else site.Minute3++;
                            site.MinBytes = Math.Min(site.MinBytes, bytes);
                            site.MaxBytes = Math.Max(site.MaxBytes, bytes);
                            break;
                        }
                    }
                }
            }
            survey.Status = truncated ? "PartialTail" : count == 131072 ? "AtLimit" : count == 0 ? "Empty" : "Sampled";
            return survey;
        }
    }
}
'@
}

$path=Join-Path $Output 'patrick-coverage45.txt'
Assert-PlainPath $path
$names=[string[]]@($windows.Keys)
$survey=$null
$status='Missing'
if ([IO.File]::Exists($path)) {
    try {
        $survey=[Patrick.Test57.Coverage45]::Load($path,[long[]]@($windows.Values))
        $status=$survey.Status
    } catch { $status='Invalid'; $survey=$null }
}
$readiness=@(Read-Small45 'test57-readiness.csv')
$summary=for ($i=0;$i -lt $names.Length;$i++) {
    $id=$names[$i]
    $refRows=@($readiness | Where-Object Segment -ceq $id)
    $attempts=$null; $n=$null; $sealed=$null; $gap=$null
    $comparison='NoSample'
    if ($refRows.Count -eq 1 -and $refRows[0].Capture -ceq 'Diagnostic' -and
        $refRows[0].ReceiptsValid -ceq 'True' -and $refRows[0].SourceAttempts -cmatch '\A(0|[1-9][0-9]{0,16})\z') {
        $attempts=[long]$refRows[0].SourceAttempts
    }
    if ($null -ne $survey) {
        $n=$survey.Observed[$i]
        $sealed=$survey.Sealed[$i]
        $comparison='NoReference'
        if ($null -ne $attempts) {
            $gap=$attempts-$n
            $comparison=if ($gap -gt 0) { 'FewerRows' } elseif ($gap -lt 0) { 'MoreRows' } else { 'EqualCount' }
        }
    }
    [pscustomobject][ordered]@{
        Segment=$id; StartUtcMs=$windows[$id]; EndExclusiveUtcMs=($windows[$id]+180000)
        FileStatus=$status; ObservedRows=$n; SealedRows=$sealed; SourceAttempts=$attempts
        AttemptsMinusObserved=$gap; Comparison=$comparison; CompleteProven=$false; AuthorizesReplay=$false
    }
}
$summary | Export-Csv -LiteralPath $dest -NoTypeInformation
if ($null -ne $survey -and $survey.Sites.Count) {
    $survey.Sites.Values | Sort-Object Window,@{Expression='Rows';Descending=$true},Mesh,Pixel,Result,Reason,Slot,Dword |
        ForEach-Object {
            [pscustomobject][ordered]@{
                Segment=$names[$_.Window]; Mesh=$_.Mesh; Pixel=$_.Pixel; Result=$_.Result; Reason=$_.Reason
                Slot=$_.Slot; Dword=$_.Dword; ObservedRows=$_.Rows; LocatorRows=$_.Locators
                Minute1=$_.Minute1; Minute2=$_.Minute2; Minute3=$_.Minute3
                MinBytes=$_.MinBytes; MaxBytes=$_.MaxBytes
            }
        } | Export-Csv -LiteralPath $details -NoTypeInformation
}
