# Join only by a unique sampled submission ID. A captured view can be a
# lookup table or animation data. Even an identical set of observed views
# does not prove the shader read them, or that other dependencies were stable.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[string]$Cache)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test29-inputs.csv'
$stats=Join-Path $Output 'test29-input-status.csv'
$cross=Join-Path $Output 'test29-input-candidates.csv'
$bankStats=Join-Path $Output 'test29-input-drives.csv'
foreach ($p in $dest,$stats,$cross,$bankStats) { if ([IO.File]::Exists($p)) { [IO.File]::Delete($p) } }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '29' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic' -or
    $meta.CoarseGpu -eq 'True' -or $meta.LocalReuseRequested -eq 'False') { return }
$receipt=Join-Path $Output 'test29-capture.csv'
$raw=Join-Path $Output 'patrick-indirect27.txt'
$manifest=Join-Path $Output 'patrick-input27.txt'
if (![IO.File]::Exists($receipt) -or [IO.FileInfo]::new($receipt).Length -gt 1MB -or
    ![IO.File]::Exists($raw) -or [IO.FileInfo]::new($raw).Length -gt 12MB -or
    ![IO.File]::Exists($manifest) -or [IO.FileInfo]::new($manifest).Length -gt 24MB) { return }
$drives=@(Import-Csv -LiteralPath $receipt)
if (!$drives.Count -or $drives.Count -gt 16) { return }
if (!('Patrick.Test29.Indirect' -as [type])) { Add-Type -Path "$PSScriptRoot\Indirect.cs" -ErrorAction Stop }

# Keep up to 196608 manifest lines out of the PowerShell object pipeline.
# InputId and RecordId are opaque local keys, never exported in these reports.
if (!('Patrick.Test29.InputStudy' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
namespace Patrick.Test29 {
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
    // Compare complete *observations* only. This never grants a command
    // permission to replay. Unobserved descriptors and transforms may vary.
    sealed class SetObservation {
        public string Shape, Body;
        public bool Changed, PriorBytes;
    }
    sealed class Pair {
        public int Single, Missing, Ambiguous, Unknown, Partial, Guarded, Full, Duplicate, Clamped, Complete;
        public int Seen, Same, Changed, CurrentConflict, NoPriorBytes;
        // Partial sets never enter the archive. Compare only within this
        // segment to measure whether the *visible subset* even predicts
        // a stable body across epochs, before investing in missing views.
        readonly Dictionary<string,Evidence> fragments=new Dictionary<string,Evidence>();
        public int ReadablePartial, PriorPartial;
        public void Fragment(string[] f,List<string> shape,List<string> gaps,bool known) {
            ReadablePartial++;
            if (known) PriorPartial++;
            shape.Sort(StringComparer.Ordinal);
            gaps.Sort(StringComparer.Ordinal);
            string id=f[6]+":"+f[7]+":"+f[8]+":"+f[11]+":"+
                String.Join(";",shape.ToArray())+"|"+String.Join(";",gaps.ToArray());
            string body=f[12]+":"+f[13];
            Evidence prior;
            if (!fragments.TryGetValue(id,out prior)) fragments.Add(id,new Evidence{Epoch=f[1],Body=body});
            else {
                if (prior.Epoch!=f[1]) prior.CrossEpoch=true;
                if (prior.Body!=body) prior.Changed=true;
            }
        }
        public long CompleteBytes;
        public readonly Dictionary<string,SetObservation> Sets=new Dictionary<string,SetObservation>();
        public string Format(string key,int rank) {
            int repeat=0, conflict=0;
            foreach (var e in fragments.Values) if (e.CrossEpoch) {
                if(e.Changed) conflict++; else repeat++;
            }
            return rank+","+key+","+String.Join(",",new object[]{Single,Missing,Ambiguous,Unknown,Partial,Guarded,Full,
                Duplicate,Clamped,Complete,CompleteBytes,Sets.Count,CurrentConflict,Seen,Same,Changed,NoPriorBytes,ReadablePartial,PriorPartial,fragments.Count,repeat,conflict,false});
        }
    }
    readonly Dictionary<string,Pair> pairs=new Dictionary<string,Pair>();
    readonly HashSet<string> reused=new HashSet<string>();
    // All eligible segments from a process use one launch stamp. Re-analysis
    // or a second hotkey in this process is never an independent drive.
    long sessionStamp=Int64.MaxValue;
    long currentBytes;
    int overflow;
    void Observe(string segment,string[] f,List<View> list,bool ambiguousId) {
        if (f[5]!="1" || f[13]=="-") return;
        string label=segment+","+f[2]+","+f[3]+","+(f[4]=="1"?"Direct":"Indirect");
        Pair pair;
        if (!pairs.TryGetValue(label,out pair)) pairs.Add(label,pair=new Pair());
        pair.Single++;
        if (f[8]!="Direct" && f[8]!="Exact") { pair.Clamped++; return; }
        if (f[14]==Zero) { pair.Missing++; return; }
        if (ambiguousId) { pair.Ambiguous++; return; }
        if (list==null || list.Count==0) { pair.Unknown++; return; }
        var names=new HashSet<string>();
        var shape=new List<string>();
        bool duplicate=false, guard=false, full=false, known=true;
        long bytes=0;
        foreach(var v in list) {
            if (!names.Add(v.Site)) duplicate=true;
            if (v.Status==6) guard=true;
            if (v.Status==9) full=true;
            if (!v.Captured) continue;
            if (!reused.Contains(v.Record)) known=false;
            bytes+=(long)v.Bytes;
            shape.Add(v.Site+":"+v.Bytes.ToString(Inv)+"="+v.Record);
        }
        if (guard) pair.Guarded++;
        if (full) pair.Full++;
        if (duplicate) pair.Duplicate++;
        if (duplicate || shape.Count!=list.Count || list.Count>128) {
            pair.Partial++;
            if (!duplicate && shape.Count>0 && list.Count<=128 && drops==0 && rows<196608 && draws.Count<32768) {
                var gaps=new List<string>();
                foreach (var v in list) if (!v.Captured)
                    gaps.Add(v.Site+":"+v.Bytes.ToString(Inv)+":"+v.Status.ToString(Inv));
                pair.Fragment(f,shape,gaps,known);
            }
            return;
        }
        pair.Complete++; pair.CompleteBytes+=bytes;
        if (drops!=0 || rows>=196608 || draws.Count>=32768) return;
        shape.Sort(StringComparer.Ordinal);
        // Do not identify a draw by the output it produced. A different
        // shape/body for the same input must be recorded as a conflict.
        string key=String.Join(":",new[]{f[2],f[3],f[4],f[6],f[7],f[8],f[11],String.Join(";",shape.ToArray())});
        SetObservation seen;
        if (!pair.Sets.TryGetValue(key,out seen))
            pair.Sets.Add(key,new SetObservation{Shape=f[12],Body=f[13],PriorBytes=known});
        else if (seen.Shape!=f[12] || seen.Body!=f[13]) seen.Changed=true;
    }
    static string BankTag(string bank,out long size) {
        size=0;
        if (!File.Exists(bank)) return null;
        using (var r=new BinaryReader(File.Open(bank,FileMode.Open,FileAccess.Read,FileShare.Read))) {
            size=r.BaseStream.Length;
            if (size<16 || size>201326592 || Encoding.ASCII.GetString(r.ReadBytes(8))!="P27INPUT") return null;
            ulong nonce=r.ReadUInt64();
            return nonce>>63==1 ? nonce.ToString("x16",Inv) : null;
        }
    }
    public string Compare(string bank,string index,string native,string reportPath,string summaryPath) {
        if (report.Count==1 || draws.Count==0) return null;
        long size;
        string tag=BankTag(bank,out size);
        string identity="P29V1,"+native+","+tag;
        string state="Baseline";
        var old=new Dictionary<string,string>();
        var next=new SortedDictionary<string,string>(StringComparer.Ordinal);
        bool rotate=tag!=null && drops==0 && rows<196608 && draws.Count<32768;
        if (tag==null) state="BankUnavailable";
        else if (!rotate) state="IncompleteEvidence";
        else if (File.Exists(index)) {
            if (new FileInfo(index).Length > 16*1024*1024) throw new InvalidDataException("Input history too large");
            using (var r=File.OpenText(index)) {
                string header=r.ReadLine();
                var parts=(header??"").Split(',');
                ulong stamp,count;
                if (parts.Length!=5 || parts[0]!="P29V1" || !Number(parts[3],9999999999999UL,out stamp)
                    || !Number(parts[4],32768,out count) || count==0) throw new InvalidDataException("Input history header");
                if (parts[1]!=native || parts[2]!=tag) state="NewBuildOrBank";
                else if ((long)stamp>=sessionStamp) { state="SameOrOlderLaunch"; rotate=false; }
                else {
                    string line;
                    while ((line=r.ReadLine())!=null) {
                        var row=line.Split(',');
                        if (row.Length!=4 || row[0].Length>8192 || !Hex(row[1]) || !Hex(row[2]) ||
                            (row[3]!="0" && row[3]!="1") || old.Count>=32768)
                            throw new InvalidDataException("Input history row");
                        old.Add(row[0],row[1]+","+row[2]+","+row[3]);
                    }
                    if ((ulong)old.Count!=count) throw new InvalidDataException("Incomplete input history");
                    state="Compared";
                }
            }
        }
        int matches=0,changes=0,total=0,eligible=0;
        foreach (var pair in pairs.Values) {
            total+=pair.Single; eligible+=pair.Complete;
            foreach (var kv in pair.Sets) {
                var set=kv.Value;
                string value=set.Shape+","+set.Body+","+(set.Changed?"1":"0");
                // Multiple segments share one launch. Preserve disagreement
                // across segments, including an earlier observed mismatch.
                string other;
                if (next.TryGetValue(kv.Key,out other) && other!=value)
                    value=set.Shape+","+set.Body+",1";
                next[kv.Key]=value;
            }
        }
        // Check all same-launch conflicts before scoring any one segment.
        // The drive totals count a key only once across manual segments.
        var counted=new HashSet<string>();
        foreach (var pair in pairs.Values) foreach (var kv in pair.Sets) {
            string previous;
            string value=next[kv.Key];
            bool conflict=value.EndsWith(",1",StringComparison.Ordinal);
            if (conflict) pair.CurrentConflict++;
            if (!kv.Value.PriorBytes) { pair.NoPriorBytes++; continue; }
            if (!old.TryGetValue(kv.Key,out previous)) continue;
            pair.Seen++;
            if (conflict || value!=previous) {
                pair.Changed++;
                if (counted.Add(kv.Key)) changes++;
            } else {
                pair.Same++;
                if (counted.Add(kv.Key)) matches++;
            }
        }
        var ranked=new List<KeyValuePair<string,Pair>>(pairs);
        ranked.Sort(delegate(KeyValuePair<string,Pair> a,KeyValuePair<string,Pair> b) {
            int order=b.Value.Same.CompareTo(a.Value.Same);
            if (order==0) order=b.Value.Complete.CompareTo(a.Value.Complete);
            if (order==0) order=b.Value.Single.CompareTo(a.Value.Single);
            return order!=0 ? order : String.CompareOrdinal(a.Key,b.Key);
        });
        using (var w=new StreamWriter(reportPath,false,new UTF8Encoding(false))) {
            w.WriteLine("Rank,Segment,Mesh,Pixel,Kind,SingleBodySamples,MissingInputId,AmbiguousId,MissingViews,IncompleteSets,GuardedSets,FullSets,DuplicateSites,UnverifiedCount,CompleteSamples,CompleteBytes,DistinctSets,CurrentConflicts,MatchedPriorSets,SameOutputSets,ChangedOrConflictingSets,WithoutPriorByteProof,ReadablePartialSamples,PartialWithPriorBytes,DistinctPartialSets,PartialSameAcrossEpochs,PartialConflictAcrossEpochs,AuthorizesReplay");
            int rank=0;
            foreach(var kv in ranked) w.WriteLine(kv.Value.Format(kv.Key,++rank));
        }
        bool updated=false;
        if (rotate && next.Count!=0) {
            string tmp=index+"."+Guid.NewGuid().ToString("N")+".tmp";
            try {
                using (var w=new StreamWriter(File.Open(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None),Encoding.ASCII)) {
                    w.WriteLine(identity+","+sessionStamp.ToString(Inv)+","+next.Count.ToString(Inv));
                    foreach (var kv in next) w.WriteLine(kv.Key+","+kv.Value);
                }
                if (new FileInfo(tmp).Length<=16*1024*1024) {
                    if (File.Exists(index)) File.Replace(tmp,index,null);
                    else File.Move(tmp,index);
                    updated=true;
                }
            } finally { if (File.Exists(tmp)) File.Delete(tmp); }
        }
        File.WriteAllLines(summaryPath,new[]{
            "Status,BankBytes,BankLimitBytes,NewPayloadBytes,FullViews,ManifestRows,Dropped,SingleBodySamples,CompleteObservedSamples,PriorSets,CurrentSets,SameOutputSets,ChangedOrConflictingSets,HistoryUpdated,AuthorizesReplay",
            String.Join(",",new object[]{state,size,201326592,currentBytes,overflow,rows,drops,total,eligible,old.Count,next.Count,matches,changes,updated,false})
        },new UTF8Encoding(false));
        return String.Format(Inv,"{0}    Complete observed inputs {1}/{2} single bodies    Same across drives {3}    Changed or conflicting {4}    Bank full views {5}",state,eligible,total,matches,changes,overflow);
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
                if (state==1) reused.Add(f[6]);
                if (state==0) currentBytes+=(long)bytes;
                if (state==9) overflow++;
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
                study.sessionStamp=Math.Min(study.sessionStamp,(long)time);
                study.draws.Add(f);
            }
        }
        return study;
    }
    public string Join(string segment,long start) {
        var bins=new SortedDictionary<string,Mesh>(StringComparer.Ordinal);
        var totals=Start();
        bool allowSets=drops==0 && rows<196608 && draws.Count<32768;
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
            List<View> list;
            inputs.TryGetValue(f[14],out list);
            Observe(segment,f,list,ambiguous.Contains(f[14]));
            if (f[14]==Zero) { m.MissingId++; continue; }
            if (ambiguous.Contains(f[14])) { m.Ambiguous++; continue; }
            if (list==null) { m.WithoutViews++; continue; }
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
    $study=[Patrick.Test29.InputStudy]::Open($manifest,$raw)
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
            if (![Patrick.Test29.Indirect]::Run($raw,$tmp,$id,$ms)) { continue }
            $note=$study.Join($id,$ms)
            Write-Host "Patrick Inputs    $id    $note"
        } finally { [IO.File]::Delete($tmp) }
    }
    $study.Save($dest,$stats)
    # Never derive a local path from the uploaded record IDs. Only the
    # launcher's selected cache can own the next comparison snapshot.
    if ($Cache -and [IO.Path]::IsPathRooted($Cache) -and
        (Split-Path $Cache -Leaf) -cmatch '\Alocal-[a-f0-9]{12}\z' -and
        $meta.CacheGeneration -ceq (Split-Path $Cache -Leaf) -and
        $meta.Native -cmatch '\A[a-f0-9]{40}\z' -and $meta.LocalReuseRequested -eq 'True' -and $meta.CoarseGpu -eq 'False') {
        . "$PSScriptRoot\..\test1\Storage.ps1"
        $dir=Join-Path $Cache 'PatrickGeometry24\Input27-v1'
        $bank=Join-Path $dir 'records.bin'
        $index=Join-Path $dir 'observations29.index'
        foreach ($path in $bank,$index,$cross,$bankStats) { Assert-PlainPath $path }
        $note=$study.Compare($bank,$index,$meta.Native,$cross,$bankStats)
        if ($note) { Write-Host "Patrick Inputs    $note" }
    }
} finally { $lock.Dispose() }
