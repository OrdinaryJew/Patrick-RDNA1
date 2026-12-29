# Keep sampled commands and independent full-payload checks separate.
# Neither count says that the original mesh dispatch was avoided.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test45-replay-details.csv'
$byPair=Join-Path $Output 'test45-replay-pairs.csv'
foreach ($path in $dest,$byPair) { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
$profile=Join-Path $Output 'active-profile.txt'
$bank=Join-Path $Output 'patrick-bank37.txt'
$raw=Join-Path $Output 'patrick-replay37.txt'
if (![IO.File]::Exists($profile) -or ![IO.File]::Exists($bank) -or [IO.FileInfo]::new($bank).Length -gt 512) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '45' -or $meta.Rendering45 -cnotin 'Candidate','Control' -or
    $meta.CaptureMode -cnotin 'Diagnostic','Clean') { return }
$text=[IO.File]::ReadAllText($bank)
if (!($text -cmatch '\AMode,Rows,Snapshot\r?\n(Active|NoPages|NoTopology|Unavailable|Control),(0|[1-9][0-9]{0,3}),([0-9a-f]{16})\r?\n\z')) { return }
$mode=$Matches[1]; $pages=[int]$Matches[2]; $snapshot=$Matches[3]
if ($pages -gt 2048) { return }
$control=$meta.Rendering45 -ceq 'Control'
$bankOk=$snapshot -cne '0000000000000000' -and
    (($control -and $mode -ceq 'Control' -and $pages -eq 0) -or (!$control -and $mode -ceq 'Active' -and $pages -gt 0))

# A separate launch bucket retains startup errors. Match the validated
# manual marker exactly and use its half-open 180-second interval.
$windows=[ordered]@{Session=0L}
function Read-Receipt37([string]$Name) {
    $path=Join-Path $Output $Name
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$captures=@(Read-Receipt37 'test45-capture.csv')
$markers=@(Read-Receipt37 'markers.csv')
if ($captures.Count -gt 16) { return }
foreach ($r in $captures) {
    $id=$r.Segment
    if (!($id -cmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z')) { continue }
    $scene=$Matches[1]; $qpc=$Matches[2]
    if ($r.Mode -cne $meta.CaptureMode -or $r.ManualEnded -ne 'True' -or $r.ManualComplete -ne 'True' -or
        $r.Status -cne 'Complete' -or $r.BenchmarkEligible -ne 'True' -or
        @($captures | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
    $mark=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($mark.Count -ne 1 -or $mark[0].Seconds -ne '180') { continue }
    $path=Join-Path $Output "$id\capture-clock.txt"
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 64KB) { continue }
    try {
        $clock=Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
        if ($clock.Scene -cne $scene -or $clock.Marked -ne 'True' -or $clock.RequestedSeconds -ne '180') { continue }
        $inv=[Globalization.CultureInfo]::InvariantCulture
        $when=[DateTimeOffset]::Parse($mark[0].StartUTC,$inv)
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)
        if ($start -ne $when -or ($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
        $ms=$when.ToUnixTimeMilliseconds()
        if ($ms -lt 1000000000000L -or $ms -gt 9999999999999L) { continue }
        $windows[$id]=$ms
    } catch { continue }
}

# The capped native log can contain 360,000 rows. Parse it once.
if (!('Patrick.Test45.ReplayStudy' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Globalization;
using System.Text.RegularExpressions;
using System.Collections.Generic;
namespace Patrick.Test45 {
public sealed class ReplayStudy {
    const int Limit=360000;
    public int ReadRows;
    public bool Complete;
    public readonly int[][] Totals;
    public readonly SortedDictionary<string,int[]>[] Pairs;
    public readonly int[][] ActiveByWindow;
    static int Slot(string sample,string result,uint n) {
        if (result=="Invalid") return sample=="Command" ? 5 : 8;
        if (sample=="Command" && result=="Empty" && n==0) return 4;
        if (n==0 || n%3!=0 || n>4096*384) throw new InvalidDataException();
        if (sample=="Command") {
            if (result=="Reference") return 3;
            if (result=="Live") return 2;
        }
        if (n>384 || (result!="Full" && result!="Attributes")) throw new InvalidDataException();
        return (sample=="Command" ? 0 : 6)+(result=="Full" ? 0 : 1);
    }
    public ReplayStudy(string path,long[] starts,bool control) {
        Totals=new int[starts.Length][];
        Pairs=new SortedDictionary<string,int[]>[starts.Length];
        ActiveByWindow=new int[starts.Length][];
        for (int i=0;i<starts.Length;i++) {
            Totals[i]=new int[9];
            Pairs[i]=new SortedDictionary<string,int[]>(StringComparer.Ordinal);
            ActiveByWindow[i]=new int[18];
        }
        if (!File.Exists(path)) return;
        var row=new Regex(@"\A[1-9][0-9]{12},[0-9a-f]{16},[0-9a-f]{16},(Command|Payload),(Live|Empty|Full|Attributes|Reference|Invalid),(0|[1-9][0-9]{0,9})\z");
        using (var reader=File.OpenText(path)) {
            var s=reader.BaseStream;
            if (s.Length<1 || s.Length>40*1048576) throw new InvalidDataException();
            s.Seek(-1,SeekOrigin.End);
            bool tail=s.ReadByte()!=10;
            s.Seek(0,SeekOrigin.Begin);
            if (reader.ReadLine()!="UtcMs,Mesh,Pixel,Sample,Result,Indices") throw new InvalidDataException();
            string line;
            while ((line=reader.ReadLine())!=null) {
                if (tail && reader.EndOfStream) break;
                if (++ReadRows>Limit || line.Length>100 || !row.IsMatch(line)) throw new InvalidDataException();
                var f=line.Split(',');
                long utc=Int64.Parse(f[0],CultureInfo.InvariantCulture);
                int pos=Slot(f[3],f[4],UInt32.Parse(f[5],CultureInfo.InvariantCulture));
                string key=f[1]+","+f[2];
                for (int i=0;i<starts.Length;i++) {
                    long elapsed=utc-starts[i];
                    if (i!=0 && (elapsed<0 || elapsed>=180000)) continue;
                    int[] bin;
                    if (!Pairs[i].TryGetValue(key,out bin)) {
                        if (Pairs[i].Count>=4096) throw new InvalidDataException();
                        Pairs[i].Add(key,bin=new int[9]);
                    }
                    Totals[i][pos]++; bin[pos]++;
                    if (i>0 && (control ? pos==3 : pos==0 || pos==1))
                        ActiveByWindow[i][(int)(elapsed/10000)]++;
                }
            }
            Complete=ReadRows>0 && ReadRows<Limit && !tail;
        }
    }
}
}
'@ -ErrorAction Stop
}
try { $study=[Patrick.Test45.ReplayStudy]::new($raw,[long[]]@($windows.Values),$control) }
catch { Write-Warning 'Malformed Patrick replay log. No timing comparison.'; return }
$all=$study.Totals[0]
$sessionInvalid=$all[5]+$all[8]
$wrongArm=if ($control) { $all[0]+$all[1]+$all[2]+$all[6]+$all[7] } else { $all[3] }
if (!$control -and $meta.CaptureMode -eq 'Clean') { $wrongArm+=$all[6]+$all[7] }
$good=$bankOk -and $study.Complete -and !$sessionInvalid -and !$wrongArm
$pairRows=[Collections.Generic.List[object]]::new()
function Get-Counters37([string]$Segment,[int[]]$Counts) {
    [ordered]@{
        Segment=$Segment; Arm=$meta.Rendering45; Capture=$meta.CaptureMode
        FullCommands=$Counts[0]; AttributeCommands=$Counts[1]; LiveCommands=$Counts[2]
        ReferenceCommands=$Counts[3]; EmptyCommands=$Counts[4]; InvalidCommands=$Counts[5]
        VerifiedFullPayloads=$Counts[6]; VerifiedAttributePayloads=$Counts[7]; InvalidPayloads=$Counts[8]
        SeparateSkipReport='test45-gates.csv'
    }
}
$names=@($windows.Keys)
$results=foreach ($i in 0..($names.Count-1)) {
    $segment=$names[$i]
    $v=$study.Totals[$i]
    $row=Get-Counters37 $segment $v
    $row.BankMode=$mode; $row.BankRows=$pages; $row.Snapshot=$snapshot
    $row.SessionRows=$study.ReadRows; $row.CompleteLog=$study.Complete
    $row.SessionInvalid=$sessionInvalid; $row.UnexpectedSessionRows=$wrongArm
    $row.Status=if (!$bankOk) { 'Bank inactive or incompatible' }
        elseif (!$study.Complete) { 'Missing or incomplete samples' }
        elseif ($sessionInvalid) { 'Invalid command or payload' }
        elseif ($wrongArm) { 'Unexpected sample type' }
        elseif ($control -and $v[3]) { 'Reference observed' }
        elseif (!$control -and ($v[0]+$v[1])) { 'Local geometry observed' }
        else { 'No qualifying commands observed' }
    $row.TimingEligible=($good -and $i -gt 0 -and $meta.CaptureMode -ceq 'Clean' -and
        ($v[0]+$v[1]+$v[3]) -gt 0)
    $row.EvidenceByWindow=if ($i) { $study.ActiveByWindow[$i] -join ':' } else { '' }
    $row.Scope='Sampled commands. Full uses stored vertices, Attributes keeps live positions. Independent diagnostic payload checks. No object classification or direct GPU time measurement.'
    foreach ($pair in $study.Pairs[$i].Keys) {
        $p=Get-Counters37 $segment ($study.Pairs[$i][$pair])
        $ids=$pair.Split(',')
        $p.Mesh=$ids[0]; $p.Pixel=$ids[1]
        $p.Label=if ($p.Mesh -ceq '45f081396c2c59ba') { 'Unclassified 45f0' } else { 'Unclassified' }
        $pairRows.Add([pscustomobject]$p)
    }
    if ($i) {
        Write-Host "Patrick Render    $segment    $($row.Status)    Invalid in session $sessionInvalid"
        Write-Host "  Draw samples    Stored vertices and indices $($v[0])    Live positions with stored attributes $($v[1])    Live $($v[2])    Control $($v[3])"
        if ($meta.CaptureMode -ceq 'Diagnostic') {
            Write-Host "  Independent buffer checks    Full $($v[6])    Attributes $($v[7])"
        }
        if (!$good) { Write-Warning 'No valid replay comparison. See test45-replay-details.csv.' }
        elseif (!$control -and !($v[0]+$v[1])) { Write-Host '  No stored draws sampled during the manual drive. No replay gain can be attributed.' }
    }
    [pscustomobject]$row
}
if ($pairRows.Count) { $pairRows | Export-Csv -LiteralPath $byPair -NoTypeInformation -Encoding UTF8 }
$results | Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
