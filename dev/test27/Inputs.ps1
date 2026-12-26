# Join only by a unique sampled submission ID. A captured view can be a
# lookup table or animation data. Even an identical set of observed views
# does not prove the shader read them, or that other dependencies were stable.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test27-inputs.csv'
$stats=Join-Path $Output 'test27-input-status.csv'
foreach ($p in $dest,$stats) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '27' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.CoarseGpu -eq 'True' -or $meta.LocalReuseRequested -eq 'False') { return }
$receipt=Join-Path $Output 'test27-capture.csv'
$raw=Join-Path $Output 'patrick-indirect27.txt'
$manifest=Join-Path $Output 'patrick-input27.txt'
if (![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB -or
    ![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 12MB -or
    ![IO.File]::Exists($manifest) -or [IO.FileInfo]::new($manifest).Length -gt 24MB) { return }
$drives=@(Import-Csv -LiteralPath $receipt)
if (!$drives.Count -or $drives.Count -gt 16) { return }
if (!('Patrick.Test27.Indirect' -as [type])) { Add-Type -Path "$PSScriptRoot\Indirect.cs" -ErrorAction Stop }

# Keep up to 196608 manifest lines out of the PowerShell object pipeline.
# InputId and RecordId are opaque local keys, never exported in these reports.
if (!('Patrick.Test27.InputStudy' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
namespace Patrick.Test27 {
public sealed class InputStudy {
    const string Header="InputId,Kind,Slot,Dword,Bytes,Status,RecordId,Piece,Dropped";
    const string Zero="0000000000000000";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static readonly string[] States={"Stored","Reused","Repeat","Unsized","Oversize","Range","Guarded",
        "ReadFailed","Changed","Full","Unavailable","Collision"};
    static bool Hex(string s) {
        if (s.Length!=16) return false;
        foreach(char c in s) if (!(c>='0' && c<='9' || c>='a' && c<='f')) return false;
        return true;
    }
    static bool Number(string s,ulong max,out ulong n) {
        return UInt64.TryParse(s,NumberStyles.None,Inv,out n) && n<=max && s==n.ToString(Inv);
    }
    sealed class View {
        public string Site, Record;
        public int Status;
        public bool Root, Piece;
        public ulong Bytes;
        public bool Captured { get { return Status<3; } }
    }
    sealed class Totals {
        public int Views, Roots, Pieces;
        public decimal Declared;
        public long Payload, Unique;
        readonly HashSet<string> ids=new HashSet<string>(), records=new HashSet<string>();
        public void Add(string id,View v) {
            ids.Add(id); Views++; Declared+=v.Bytes;
            if (v.Root) Roots++;
            if (v.Piece) Pieces++;
            if (v.Captured) {
                Payload+=(long)v.Bytes;
                if (records.Add(v.Record)) Unique+=(long)v.Bytes;
            }
        }
        public string Format() {
            return String.Join(",",new object[]{Views,ids.Count,Roots,Views-Roots,Pieces,Declared.ToString(Inv),
                Payload,records.Count,Unique});
        }
    }
    sealed class Evidence {
        public string Epoch, Body;
        public bool CrossEpoch, Changed;
    }
    sealed class Mesh {
        public int Samples, Nonempty, Groups, MissingId, Ambiguous, WithoutViews, Matched, Active, ActiveGroups;
        public int WithBytes, ActiveBytes, ByteGroups, Captured, Observed, Stored, Reused, Repeat, Unsized, Oversize, Guarded;
        public int DuplicateSites, AllObserved, WithBody;
        public long Payload, Unique;
        readonly HashSet<string> records=new HashSet<string>();
        readonly Dictionary<string,Evidence> signatures=new Dictionary<string,Evidence>();
        public void Join(string[] command,int groups,List<View> views,Totals[] stats,bool allowSets) {
            Matched++;
            if (groups!=0) { Active++; ActiveGroups+=groups; }
            var sites=new HashSet<string>();
            var shape=new List<string>();
            bool duplicate=false;
            foreach (var v in views) {
                stats[v.Status].Add(command[14],v);
                Observed++;
                if (!sites.Add(v.Site)) duplicate=true;
                switch(v.Status) {
                    case 0: Stored++; break;
                    case 1: Reused++; break;
                    case 2: Repeat++; break;
                    case 3: Unsized++; break;
                    case 4: Oversize++; break;
                    case 6: Guarded++; break;
                }
                if (!v.Captured) continue;
                Captured++; Payload+=(long)v.Bytes;
                if (records.Add(v.Record)) Unique+=(long)v.Bytes;
                shape.Add(v.Site+"="+v.Record);
            }
            if (duplicate) DuplicateSites++;
            if (shape.Count==0) return;
            WithBytes++;
            if (groups==0) return;
            ActiveBytes++; ByteGroups+=groups;
            if (duplicate || shape.Count!=views.Count) return;
            AllObserved++;
            // The body comes from a sampled first meshlet. Restrict recurrence
            // to one group with an observed count and a complete live body.
            if (!allowSets || groups!=1 || command[13]=="-" || command[8]=="NoWitness") return;
            WithBody++;
            shape.Sort(StringComparer.Ordinal);
            string key=command[8]+":"+command[7]+":"+String.Join(";",shape.ToArray());
            Evidence prior;
            if (!signatures.TryGetValue(key,out prior))
                signatures.Add(key,new Evidence{Epoch=command[1],Body=command[13]});
            else {
                if (command[1]!=prior.Epoch) prior.CrossEpoch=true;
                if (command[13]!=prior.Body) prior.Changed=true;
            }
        }
        public string Format(string key,bool allowSets) {
            int same=0,changed=0;
            foreach (var e in signatures.Values) if (e.CrossEpoch) {
                if (e.Changed) changed++; else same++;
            }
            return key+","+String.Join(",",new object[]{Samples,Nonempty,Groups,MissingId,Ambiguous,WithoutViews,
                Matched,Active,ActiveGroups,WithBytes,ActiveBytes,ByteGroups,Observed,Captured,Payload,records.Count,
                Unique,Stored,Reused,Repeat,Unsized,Oversize,Guarded,Observed-Captured-Unsized-Oversize-Guarded,
                DuplicateSites,AllObserved,allowSets,WithBody,signatures.Count,same,changed,false});
        }
    }
    readonly Dictionary<string,List<View>> inputs=new Dictionary<string,List<View>>();
    readonly HashSet<string> ambiguous=new HashSet<string>();
    readonly List<string[]> draws=new List<string[]>();
    readonly List<string> report=new List<string>{
        "Segment,Mesh,Pixel,Kind,Samples,Nonempty,Groups,MissingId,AmbiguousId,WithoutViews,MatchedSamples,MatchedNonempty,MatchedGroups,SamplesWithPayload,NonemptyWithPayload,GroupsWithPayload,Views,CapturedViews,PayloadBytes,DistinctRecords,DistinctPayloadBytes,Stored,Reused,Repeat,Unsized,Oversize,Guarded,OtherFailures,DuplicateSites,NonemptyAllObservedCaptured,SetChecksEnabled,CheckedSingleBodySamples,DistinctCheckedSets,CrossEpochSameBodySets,CrossEpochChangedBodySets,AuthorizesReplay"};
    readonly List<string> status=new List<string>{
        "Scope,Status,Views,InputIds,RootViews,TableViews,PieceViews,DeclaredBytes,PayloadBytes,DistinctRecords,DistinctPayloadBytes,SessionRows,SessionDroppedThroughLastRow,SessionAtLimit,AuthorizesReplay"};
    int rows;
    ulong drops;
    static Totals[] Start() {
        var totals=new Totals[States.Length];
        for (int n=0;n<totals.Length;n++) totals[n]=new Totals();
        return totals;
    }
    void Finish(string scope,Totals[] values) {
        for (int i=0;i<values.Length;i++) if (values[i].Views!=0)
            status.Add(scope+","+States[i]+","+values[i].Format()+","+rows+","+drops+","+(rows==196608)+",False");
    }
    bool Read(string file) {
        var sizes=new Dictionary<string,ulong>();
        var totals=Start();
        using (var r=File.OpenText(file)) {
            if (r.ReadLine()!=Header) return false;
            string s;
            while ((s=r.ReadLine())!=null) {
                if (++rows>196608 || s.Length>160) return false;
                string[] f=s.Split(',');
                ulong slot,word,bytes,dropped;
                if (f.Length!=9 || !Hex(f[0]) || f[0]==Zero || (f[1]!="Root" && f[1]!="Table") ||
                    !Number(f[2],255,out slot) || !Number(f[3],UInt32.MaxValue,out word) ||
                    (f[1]=="Root" && word!=0) || !Number(f[4],UInt64.MaxValue,out bytes) ||
                    !Hex(f[6]) || (f[7]!="0" && f[7]!="1") || !Number(f[8],UInt64.MaxValue,out dropped) ||
                    dropped<drops) return false;
                int state=Array.IndexOf(States,f[5]);
                if (state<0 || (state<3)!=(f[6]!=Zero) || (state==3)!=(bytes==0) ||
                    (state==4)!=(bytes>65536) || (state>=3 && state<=6 && f[7]!="0")) return false;
                if (state<3) {
                    ulong previous;
                    bool known=sizes.TryGetValue(f[6],out previous);
                    if (known!=(state==2) || known && previous!=bytes) return false;
                    if (!known) sizes.Add(f[6],bytes);
                }
                drops=dropped;
                var v=new View { Site=f[1]+":"+f[2]+":"+f[3],Root=f[1]=="Root",Piece=f[7]=="1",
                    Status=state,Bytes=bytes,Record=f[6] };
                List<View> list;
                if (!inputs.TryGetValue(f[0],out list)) inputs.Add(f[0],list=new List<View>());
                list.Add(v);
                totals[state].Add(f[0],v);
            }
        }
        Finish("Session",totals);
        return rows>0;
    }
    public static InputStudy Open(string manifest,string source) {
        var study=new InputStudy();
        if (!study.Read(manifest)) return null;
        var seen=new HashSet<string>();
        using (var r=File.OpenText(source)) {
            r.ReadLine(); // Indirect.Run validates header and command fields before Join.
            string s;
            while ((s=r.ReadLine())!=null) {
                if (study.draws.Count>=32768 || s.Length>320) return null;
                var f=s.Split(',');
                ulong time;
                if (f.Length!=15 || !Number(f[0],9999999999999UL,out time) || time<1000000000000UL ||
                    !Hex(f[14])) return null;
                if (f[14]!=Zero && !seen.Add(f[14])) study.ambiguous.Add(f[14]);
                study.draws.Add(f);
            }
        }
        return study;
    }
    public string Join(string segment,long start) {
        var bins=new SortedDictionary<string,Mesh>(StringComparer.Ordinal);
        var totals=Start();
        bool allowSets=drops==0 && rows<196608;
        int matched=0,payload=0,active=0,checkedBodies=0,samples=0;
        foreach (var f in draws) {
            long time=Int64.Parse(f[0],Inv);
            if (time<start || time>=start+180000L) continue;
            string key=segment+","+f[2]+","+f[3]+","+(f[4]=="1" ? "Direct" : "Indirect");
            Mesh m;
            if (!bins.TryGetValue(key,out m)) bins.Add(key,m=new Mesh());
            int groups=Int32.Parse(f[5],Inv);
            m.Samples++; m.Groups+=groups;
            if (groups!=0) m.Nonempty++;
            if (f[14]==Zero) { m.MissingId++; continue; }
            if (ambiguous.Contains(f[14])) { m.Ambiguous++; continue; }
            List<View> list;
            if (!inputs.TryGetValue(f[14],out list)) { m.WithoutViews++; continue; }
            m.Join(f,groups,list,totals,allowSets);
        }
        foreach (var item in bins) {
            var m=item.Value;
            report.Add(m.Format(item.Key,allowSets));
            matched+=m.Matched; payload+=m.ActiveBytes; active+=m.Nonempty;
            checkedBodies+=m.WithBody; samples+=m.Samples;
        }
        Finish(segment,totals);
        return String.Format(Inv,"Views linked to {0}/{1} samples    Captured input on {2}/{3} nonempty    Single-body comparisons eligible {4}    Session drops {5}",
            matched,samples,payload,active,checkedBodies,drops);
    }
    public void Save(string dest,string stats) {
        if (report.Count==1) return;
        File.WriteAllLines(dest,report,new UTF8Encoding(false));
        File.WriteAllLines(stats,status,new UTF8Encoding(false));
    }
}
}
'@ -ErrorAction Stop
}

# Hold the command log read-only for both scans. Reuse the existing exact
# GPU witness validator before associating any views with a segment.
$lock=[IO.File]::Open($raw,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    $study=[Patrick.Test27.InputStudy]::Open($manifest,$raw)
    if (!$study) { Write-Warning 'Missing or inconsistent Patrick input evidence.'; return }
    foreach ($d in $drives) {
        $id=$d.Segment
        if ($id -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$' -or $d.Mode -ne 'Diagnostic' -or
            $d.Status -ne 'Complete' -or $d.ManualComplete -ne 'True' -or $d.BenchmarkEligible -ne 'True' -or
            @($drives | Where-Object Segment -CEQ $id).Count -ne 1) { continue }
        $file=Join-Path $Output "$id\capture-clock.txt"
        if (![IO.File]::Exists($file) -or [IO.FileInfo]::new($file).Length -gt 64KB) { continue }
        $clock=Get-Content -LiteralPath $file -Raw | ConvertFrom-StringData
        if ($clock.Marked -ne 'True' -or $clock.Scene -cne $id.Split('-')[0] -or $clock.RequestedSeconds -ne '180') { continue }
        try {
            $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture)
            $end=[DateTimeOffset]::Parse($clock.CaptureEndUTC,[Globalization.CultureInfo]::InvariantCulture)
        } catch { continue }
        if (($end-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
        $tmp=Join-Path $Output ([guid]::NewGuid().ToString('N'))
        try {
            $ms=$start.ToUnixTimeMilliseconds()
            if (![Patrick.Test27.Indirect]::Run($raw,$tmp,$id,$ms)) { continue }
            $note=$study.Join($id,$ms)
            Write-Host "Patrick Inputs    $id    $note"
        } finally { [IO.File]::Delete($tmp) }
    }
    $study.Save($dest,$stats)
} finally { $lock.Dispose() }
