using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test58 {
// Native writers commit rows with writeln!. An interrupted write can leave
// a plausible partial integer at EOF, even when the field count is correct.
// Check the same read-only handle before the first buffered ReadLine. Never
// modify the capture or skip a terminated row, even the last one.
static class RuntimeRows {
    public static bool HasTail(StreamReader reader) {
        var stream=reader.BaseStream;
        if (stream.Length==0) return false;
        stream.Seek(-1,SeekOrigin.End);
        int last=stream.ReadByte();
        stream.Seek(0,SeekOrigin.Begin);
        return last!='\n';
    }
}

// Arguments are observed before the grouped preparation shader clips them.
// Writer names denote overlapping candidate UAVs on the recording list.
// Neither the overlap nor a repeated dispatch size authorizes a replay.
public static class Indirect {
    internal const string Header="UtcMs,Epoch,Mesh,Pixel,Direct,Groups,Cap,RawX,Check,Path,Row,Writer,Shape,LiveBody,InputId";
    const string Output="Segment,Mesh,Pixel,Kind,Writer,Samples,Epochs,Nonempty,Groups,InputIdSamples,DistinctInputIds,VerifiedX,VerifiedNonemptyX,VerifiedGroups,ExactX,ClampedX,OversizeX,MissingX,RawGroups,DistinctRawX,Single,Multi,FixedWidth,NoBank,Miss,Local,DistinctRows,BeyondTop2,Visible,SessionCommands,TruncatedCommandTail,AuthorizesReplay";
    const string Absent="0000000000000000";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static readonly Regex Hex=new Regex(@"\A[0-9a-f]{16}\z");

    sealed class Bucket {
        public readonly HashSet<string> Epochs=new HashSet<string>(), Inputs=new HashSet<string>();
        public readonly HashSet<int> Original=new HashSet<int>(), Rows=new HashSet<int>();
        public int Samples, Nonempty, Groups, InputIdSamples, Verified, WithWork, VerifiedGroups;
        public int Exact, Clamped, Oversize, Missing, Single, Multi, Fixed, NoBank, Miss, Local, Beyond, Visible;
        public long RawGroups;
        public string Format(string key,int count,bool tail) {
            return key+","+String.Join(",",new object[]{Samples,Epochs.Count,Nonempty,Groups,InputIdSamples,
                Inputs.Count,Verified,WithWork,VerifiedGroups,Exact,Clamped,Oversize,Missing,
                Original.Count==0 ? "" : RawGroups.ToString(Inv),Original.Count,Single,Multi,Fixed,NoBank,
                Miss,Local,Rows.Count,Beyond,Visible,count,tail,"False"});
        }
    }
    static bool Number(string value,int limit,out int number) {
        return Int32.TryParse(value,NumberStyles.None,Inv,out number) && number>=0 &&
               number<=limit && value==number.ToString(Inv);
    }
    public static string Run(string source,string result,string segment,long start) {
        if (!Regex.IsMatch(segment,@"\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z") ||
            new FileInfo(source).Length>12*1024*1024 || start<1000000000000L || start>9999999999999L) return null;
        var bins=new SortedDictionary<string,Bucket>(StringComparer.Ordinal);
        int count=0, verified=0, active=0, writer=0, local=0, fixedCount=0, clipped=0;
        bool tail;
        using (var reader=File.OpenText(source)) {
            tail=RuntimeRows.HasTail(reader);
            if (reader.ReadLine()!=Header) return null;
            string line;
            while ((line=reader.ReadLine())!=null) {
                if (count>=32768 || line.Length>320) return null;
                if (tail && reader.EndOfStream) break;
                count++;
                var f=line.Split(',');
                long time;
                if (f.Length!=15 || f[0].Length!=13 || !Int64.TryParse(f[0],NumberStyles.None,Inv,out time)) return null;
                int groups,cap,raw=0,row=0;
                ulong epoch;
                if (!UInt64.TryParse(f[1],NumberStyles.None,Inv,out epoch) || f[1]!=epoch.ToString(Inv) ||
                    !Hex.IsMatch(f[2]) || !Hex.IsMatch(f[3]) || (f[4]!="1" && f[4]!="0") ||
                    !Number(f[5],4096,out groups) || !Number(f[6],4096,out cap) || cap==0 || groups>cap ||
                    !Hex.IsMatch(f[11]) || (f[12]!="-" && !Hex.IsMatch(f[12])) ||
                    (f[13]!="-" && (!Hex.IsMatch(f[13]) || f[12]=="-")) || !Hex.IsMatch(f[14])) return null;

                bool direct=f[4]=="1", visible=f[12]!="-", hasWriter=f[11]!=Absent;
                string check=f[8],path=f[9];
                if ((check=="Exact" || check=="Clamped") ? !Number(f[7],65535,out raw) : f[7]!="") return null;
                if (path=="Local" ? !Number(f[10],32767,out row) : f[10]!="") return null;
                if (groups==0 && visible) return null;
                if (direct) {
                    if (check!="Direct" || path!="Direct" || groups==0 || hasWriter) return null;
                } else if (check=="NoWitness") {
                    if (path!="FixedWidth") return null;
                } else {
                    if (check=="Oversize") {
                        if (groups!=0) return null;
                    } else if (check!=(raw>cap ? "Clamped" : "Exact") || Math.Min(raw,cap)!=groups) return null;
                    if (groups==0 ? path!="Empty" : groups>1 ? path!="Multi" :
                        path!="NoBank" && path!="Miss" && (path!="Local" || !visible)) return null;
                }

                if (time<start || time>=start+180000L) continue;
                string key=segment+","+f[2]+","+f[3]+","+(direct ? "Direct" : "Indirect")+","+f[11];
                Bucket b;
                if (!bins.TryGetValue(key,out b)) bins.Add(key,b=new Bucket());
                b.Samples++;
                b.Epochs.Add(f[1]);
                b.Groups+=groups;
                if (visible) b.Visible++;
                if (f[14]!=Absent) { b.InputIdSamples++; b.Inputs.Add(f[14]); }
                if (groups>0) { b.Nonempty++; if (groups==1) b.Single++; else b.Multi++; }
                if (direct) continue;
                if (check=="NoWitness") { b.Missing++; b.Fixed++; fixedCount++; continue; }
                verified++;
                b.Verified++;
                b.VerifiedGroups+=groups;
                if (groups!=0) {
                    active++; b.WithWork++;
                    if (hasWriter) writer++;
                }
                if (check=="Oversize") b.Oversize++;
                else {
                    b.RawGroups+=raw;
                    b.Original.Add(raw);
                    if (check=="Clamped") { b.Clamped++; clipped++; } else b.Exact++;
                }
                if (path=="NoBank") b.NoBank++;
                if (path=="Miss") b.Miss++;
                if (path=="Local") {
                    local++; b.Local++; b.Rows.Add(row);
                    if (row>=2) b.Beyond++;
                }
            }
        }
        if (bins.Count==0) return "";
        using (var w=new StreamWriter(result,false,new UTF8Encoding(false))) {
            w.WriteLine(Output);
            foreach (var item in bins) w.WriteLine(item.Value.Format(item.Key,count,tail));
        }
        return String.Format(Inv,
            "GPU X checks {0}    Nonempty {1}    With writer candidate {2}    Clamped {3}    Local index {4}    Fixed width without X {5}",
            verified,active,writer,clipped,local,fixedCount)
            + (tail ? "    Interrupted final command excluded. Complete session commands "+count.ToString(Inv) : "");
    }
}

// Keep scans of both native logs under the same parser and compilation.
// InputId and RecordId are opaque local keys, never exported in these reports.
public sealed class InputStudy {
    const string Header="InputId,Kind,Slot,Dword,Bytes,Status,RecordId,Piece,Dropped";
    const string Zero="0000000000000000";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static readonly string[] States={"Stored","Reused","Repeat","Unsized","Oversize","Range","Guarded",
        "ReadFailed","Changed","Full","Unavailable","Collision","Deferred"};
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
        public int StableShapeOnly, ChangedShape;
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
                Duplicate,Clamped,Complete,CompleteBytes,Sets.Count,CurrentConflict,Seen,Same,Changed,NoPriorBytes,ReadablePartial,PriorPartial,fragments.Count,repeat,conflict,StableShapeOnly,ChangedShape,false});
        }
    }
    readonly Dictionary<string,Pair> pairs=new Dictionary<string,Pair>();
    readonly Dictionary<string,Pair> joint33=new Dictionary<string,Pair>();
    readonly HashSet<string> reused=new HashSet<string>();
    // All eligible segments from a process use one launch stamp. Re-analysis
    // or a second hotkey in this process is never an independent drive.
    long sessionStamp=Int64.MaxValue;
    long currentBytes;
    int overflow;
    void Observe(string segment,string[] f,List<View> list,bool ambiguousId,bool joint=false) {
        if (f[5]!="1" || f[13]=="-") return;
        string label=segment+","+f[2]+","+f[3]+","+(f[4]=="1"?"Direct":"Indirect");
        Pair pair;
        var population=joint ? joint33 : pairs;
        if (!population.TryGetValue(label,out pair)) population.Add(label,pair=new Pair());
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
        bool incomplete=joint && Array.Exists(Sites33,site=>!names.Contains(site));
        if (duplicate || incomplete || shape.Count!=list.Count || list.Count>128) {
            pair.Partial++;
            if (!duplicate && shape.Count>0 && list.Count<=128 && CanCompare) {
                var gaps=new List<string>();
                foreach (var v in list) if (!v.Captured)
                    gaps.Add(v.Site+":"+v.Bytes.ToString(Inv)+":"+v.Status.ToString(Inv));
                pair.Fragment(f,shape,gaps,known);
            }
            return;
        }
        pair.Complete++; pair.CompleteBytes+=bytes;
        if (!CanCompare) return;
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
        return CompareCore(bank,null,index,native,reportPath,summaryPath,pairs);
    }
    public string CompareJoint33(string bank,string gpu,string index,string native,string reportPath,string summaryPath) {
        if (!bank33 || joint33.Count==0) return null;
        return CompareCore(bank,gpu,index,native,reportPath,summaryPath,joint33);
    }
    string CompareCore(string bank,string gpu,string index,string native,string reportPath,string summaryPath,
                       Dictionary<string,Pair> population) {
        if (report.Count==1 || draws.Count==0) return null;
        long size;
        string tag=BankTag(bank,out size);
        if (gpu!=null) {
            long bytes;
            string other=BankTag(gpu,out bytes);
            tag=tag==null || other==null || bytes>33554432L ? null : tag+"-"+other;
        }
        string schema=gpu==null ? "P29V1" : "P33V1";
        string identity=schema+","+native+","+tag;
        string state="Baseline";
        var old=new Dictionary<string,string>();
        var next=new SortedDictionary<string,string>(StringComparer.Ordinal);
        bool rotate=tag!=null && CanCompare;
        if (tag==null) state="BankUnavailable";
        else if (!rotate) state="IncompleteEvidence";
        else if (File.Exists(index)) {
            if (new FileInfo(index).Length > 16*1024*1024) throw new InvalidDataException("Input history too large");
            using (var r=File.OpenText(index)) {
                string header=r.ReadLine();
                var parts=(header??"").Split(',');
                ulong stamp,count;
                if (parts.Length!=5 || parts[0]!=schema || !Number(parts[3],9999999999999UL,out stamp)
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
        foreach (var pair in population.Values) {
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
        foreach (var pair in population.Values) foreach (var kv in pair.Sets) {
            string previous;
            string value=next[kv.Key];
            bool conflict=value.EndsWith(",1",StringComparison.Ordinal);
            if (conflict) pair.CurrentConflict++;
            if (!kv.Value.PriorBytes) { pair.NoPriorBytes++; continue; }
            if (!old.TryGetValue(kv.Key,out previous)) continue;
            pair.Seen++;
            if (conflict || value!=previous) {
                pair.Changed++;
                if (!conflict && previous.EndsWith(",0",StringComparison.Ordinal)) {
                    if (previous.StartsWith(kv.Value.Shape+",",StringComparison.Ordinal)) pair.StableShapeOnly++;
                    else pair.ChangedShape++;
                }
                if (counted.Add(kv.Key)) changes++;
            } else {
                pair.Same++;
                if (counted.Add(kv.Key)) matches++;
            }
        }
        var ranked=new List<KeyValuePair<string,Pair>>(population);
        ranked.Sort(delegate(KeyValuePair<string,Pair> a,KeyValuePair<string,Pair> b) {
            int order=b.Value.Same.CompareTo(a.Value.Same);
            if (order==0) order=b.Value.Complete.CompareTo(a.Value.Complete);
            if (order==0) order=b.Value.Single.CompareTo(a.Value.Single);
            return order!=0 ? order : String.CompareOrdinal(a.Key,b.Key);
        });
        using (var w=new StreamWriter(reportPath,false,new UTF8Encoding(false))) {
            w.WriteLine("Rank,Segment,Mesh,Pixel,Kind,SingleBodySamples,MissingInputId,AmbiguousId,MissingViews,IncompleteSets,GuardedSets,FullSets,DuplicateSites,UnverifiedCount,CompleteSamples,CompleteBytes,DistinctSets,CurrentConflicts,MatchedPriorSets,SameOutputSets,ChangedOrConflictingSets,WithoutPriorByteProof,ReadablePartialSamples,PartialWithPriorBytes,DistinctPartialSets,PartialSameAcrossEpochs,PartialConflictAcrossEpochs,PriorSameShapeDifferentBody,PriorDifferentShape,AuthorizesReplay");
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
            "Status,BankBytes,BankLimitBytes,NewPayloadBytes,FullViews,ManifestRows,Dropped,SingleBodySamples,CompleteObservedSamples,PriorSets,CurrentSets,SameOutputSets,ChangedOrConflictingSets,HistoryUpdated,SessionCommands,TruncatedCommandTail,TruncatedManifestTail,AuthorizesReplay",
            String.Join(",",new object[]{state,size,201326592,currentBytes,overflow,rows,drops,total,eligible,old.Count,next.Count,matches,changes,updated,draws.Count,commandTail,manifestTail,false})
        },new UTF8Encoding(false));
        return String.Format(Inv,"{0}    Complete observed inputs {1}/{2} single bodies    Same across drives {3}    Changed or conflicting {4}    Bank full views {5}",state,eligible,total,matches,changes,overflow);
    }
    readonly Dictionary<string,List<View>> inputs=new Dictionary<string,List<View>>();
    readonly HashSet<string> ambiguous=new HashSet<string>();
    readonly List<string[]> draws=new List<string[]>();
    readonly List<string> report=new List<string>{
        "Segment,Mesh,Pixel,Kind,Samples,Nonempty,Groups,MissingId,AmbiguousId,WithoutViews,MatchedSamples,MatchedNonempty,MatchedGroups,SamplesWithPayload,NonemptyWithPayload,GroupsWithPayload,Views,CapturedViews,PayloadBytes,DistinctRecords,DistinctPayloadBytes,Stored,Reused,Repeat,Unsized,Oversize,Guarded,OtherFailures,DuplicateSites,NonemptyAllObservedCaptured,SetChecksEnabled,CheckedSingleBodySamples,DistinctCheckedSets,CrossEpochSameBodySets,CrossEpochChangedBodySets,AuthorizesReplay"};
    readonly List<string> status=new List<string>{
        "Scope,Status,Views,InputIds,RootViews,TableViews,PieceViews,DeclaredBytes,PayloadBytes,DistinctRecords,DistinctPayloadBytes,SessionRows,SessionDroppedThroughLastRow,SessionAtLimit,SessionCommands,TruncatedCommandTail,TruncatedManifestTail,AuthorizesReplay"};
    int rows;
    ulong drops;
    bool commandTail,manifestTail;
    // An absent command can mask an ambiguous submission ID. A missing
    // manifest row can hide a dependency. Counts are useful, but neither
    // source may replace the comparison baseline in these cases.
    bool CanCompare {
        get { return !commandTail && !manifestTail && drops==0 && rows<196608 && draws.Count<32768; }
    }
    static Totals[] Start() {
        var totals=new Totals[States.Length];
        for (int n=0;n<totals.Length;n++) totals[n]=new Totals();
        return totals;
    }
    void Finish(string scope,Totals[] values) {
        for (int i=0;i<values.Length;i++) if (values[i].Views!=0)
            status.Add(scope+","+States[i]+","+values[i].Format()+","+rows+","+drops+","+(rows==196608)
                +","+draws.Count+","+commandTail+","+manifestTail+",False");
    }
    bool Read(string file) {
        var sizes=new Dictionary<string,ulong>();
        var totals=Start();
        using (var r=File.OpenText(file)) {
            manifestTail=RuntimeRows.HasTail(r);
            if (r.ReadLine()!=Header) return false;
            string s;
            while ((s=r.ReadLine())!=null) {
                if (rows>=196608 || s.Length>160) return false;
                if (manifestTail && r.EndOfStream) break;
                rows++;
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
        var seen=new HashSet<string>();
        using (var r=File.OpenText(source)) {
            study.commandTail=RuntimeRows.HasTail(r);
            if (r.ReadLine()!=Indirect.Header) return null;
            string s;
            while ((s=r.ReadLine())!=null) {
                if (study.draws.Count>=32768 || s.Length>320) return null;
                if (study.commandTail && r.EndOfStream) break;
                var f=s.Split(',');
                ulong time;
                if (f.Length!=15 || !Number(f[0],9999999999999UL,out time) || time<1000000000000UL ||
                    !Hex(f[14])) return null;
                if (f[14]!=Zero && !seen.Add(f[14])) study.ambiguous.Add(f[14]);
                study.sessionStamp=Math.Min(study.sessionStamp,(long)time);
                study.draws.Add(f);
            }
        }
        return study.draws.Count>0 && study.Read(manifest) ? study : null;
    }
    // GPU data stays out of the CPU bank and replay identity. Only the new
    // evidence index can reference both, with disjoint ID namespaces.
    sealed class DeviceView {
        public string Site, Content, Record;
        public ulong Bytes;
    }
    readonly Dictionary<string,List<DeviceView>> device=new Dictionary<string,List<DeviceView>>();
    readonly List<KeyValuePair<string,DeviceView>> witness33=new List<KeyValuePair<string,DeviceView>>();
    bool bank33;
    readonly HashSet<string> repeatedIds=new HashSet<string>();
    readonly List<string> deviceRows=new List<string>();
    public bool LoadGpu(string file) {
        if (device.Count!=0 || !File.Exists(file) || new FileInfo(file).Length>2*1024*1024) return false;
        var parsed=new Dictionary<string,List<DeviceView>>();
        var ordered=new List<KeyValuePair<string,DeviceView>>();
        var duplicates=new HashSet<string>();
        var sizes=new Dictionary<string,ulong>();
        int count=0;
        using (var r=File.OpenText(file)) {
            if (RuntimeRows.HasTail(r) || r.ReadLine()!="InputId,Slot,Dword,Bytes,ContentId,Repeat") return false;
            string line;
            while ((line=r.ReadLine())!=null) {
                if (line.Length>80 || ++count>16384) return false;
                var f=line.Split(',');
                ulong word,len,ord,old;
                if (f.Length!=6 || !Hex(f[0]) || f[0]==Zero || f[1]!="1" ||
                    !Number(f[2],UInt32.MaxValue,out word) || !Number(f[3],1024,out len) || len==0 ||
                    !Number(f[4],16384,out ord) || ord==0 || (f[5]!="0" && f[5]!="1")) return false;
                if (sizes.TryGetValue(f[4],out old)) {
                    if (old!=len || f[5]!="1") return false;
                } else {
                    if (ord!=(ulong)sizes.Count+1 || f[5]!="0") return false;
                    sizes.Add(f[4],len);
                }
                List<DeviceView> list;
                if (!parsed.TryGetValue(f[0],out list)) parsed.Add(f[0],list=new List<DeviceView>());
                var item=new DeviceView{Site="Table:1:"+f[2],Bytes=len,Content=f[4]};
                ordered.Add(new KeyValuePair<string,DeviceView>(line,item));
                if (list.Count>=5 || list.Exists(v=>v.Site==item.Site)) duplicates.Add(f[0]);
                else list.Add(item);
            }
        }
        foreach(var p in parsed) device.Add(p.Key,p.Value);
        witness33.AddRange(ordered);
        repeatedIds.UnionWith(duplicates);
        return count>0;
    }
    // Read the companion in exactly the same order as the validated session
    // observations. A repeat can have been unpaired on an earlier draw. Do
    // not infer a bank record from content alone or publish a partial join.
    public bool LoadBank33(string file,string destination) {
        if (bank33 || witness33.Count==0 || !File.Exists(file) ||
            new FileInfo(file).Length>2*1024*1024) return false;
        var names=new[]{"Stored","Reused","Repeat","Unpaired","Full","Collision","Unavailable"};
        var count=new int[names.Length];
        var bytes=new long[3];
        var byContent=new Dictionary<string,string>();
        var byRecord=new Dictionary<string,string>();
        var known=new HashSet<string>();
        var records=new string[witness33.Count];
        using (var r=File.OpenText(file)) {
            if (RuntimeRows.HasTail(r) || r.ReadLine()!="InputId,Slot,Dword,Bytes,ContentId,Status,RecordId,Repeat") return false;
            for(int i=0;i<records.Length;i++) {
                var line=r.ReadLine();
                if (line==null || line.Length>128) return false;
                var f=line.Split(',');
                if (f.Length!=8 || !Hex(f[6]) || String.Join(",",f,0,5)+","+f[7]!=witness33[i].Key) return false;
                int state=Array.IndexOf(names,f[5]);
                if (state<0) return false;
                count[state]++;
                if (state>=3) { if (f[6]!=Zero) return false; continue; }
                if (f[6][0]<'8') return false;
                string content=f[4], key="G"+f[6], prior;
                if (state==2) {
                    if (!byContent.TryGetValue(content,out prior) || prior!=key) return false;
                } else {
                    if (byContent.ContainsKey(content) || byRecord.ContainsKey(key)) return false;
                    byContent.Add(content,key);
                    byRecord.Add(key,content);
                    if (state==1) known.Add(key);
                }
                bytes[state]+=(long)witness33[i].Value.Bytes;
                records[i]=key;
            }
            if (!r.EndOfStream) return false;
        }
        File.WriteAllLines(destination,new[] {
            "Scope,Rows,PairedRows,UnpairedRows,DistinctRecords,NewlyStored,NewlyStoredBytes,PriorLaunchRecords,PriorLaunchBytes,SameLaunchRepeats,SameLaunchRepeatBytes,Full,Unavailable,Collisions,AuthorizesReplay",
            String.Join(",",new object[]{"Session",records.Length,records.Length-count[3],count[3],
                byRecord.Count,count[0],bytes[0],count[1],bytes[1],count[2],bytes[2],count[4],count[6],count[5],false})
        },new UTF8Encoding(false));
        for(int i=0;i<records.Length;i++) witness33[i].Value.Record=records[i];
        reused.UnionWith(known);
        bank33=true;
        return true;
    }
    sealed class GpuBucket {
        public int Matched, Singles, AllObserved;
        public long Bytes;
        public readonly HashSet<string> Content=new HashSet<string>();
        public readonly Dictionary<string,Evidence> Gpu=new Dictionary<string,Evidence>();
        public readonly Dictionary<string,Evidence> Combined=new Dictionary<string,Evidence>();
        static void Track(Dictionary<string,Evidence> map,string key,string[] f) {
            Evidence prior;
            string body=f[12]+":"+f[13];
            if (!map.TryGetValue(key,out prior)) map.Add(key,new Evidence{Epoch=f[1],Body=body});
            else {
                if (prior.Epoch!=f[1]) prior.CrossEpoch=true;
                if (prior.Body!=body) prior.Changed=true;
            }
        }
        public void Add(List<DeviceView> values,List<View> views,string[] f,bool checks) {
            var sites=new HashSet<string>();
            var parts=new List<string>();
            var guarded=new List<string>();
            foreach(var src in views) {
                if (!sites.Add(src.Site)) return;
                var v=values.Find(x=>x.Site==src.Site);
                if (v!=null) {
                    if (src.Status!=6 || src.Bytes!=v.Bytes) return;
                    guarded.Add(v.Site+"="+v.Content);
                } else if (src.Captured) parts.Add(src.Site+"="+src.Record);
            }
            if (guarded.Count!=values.Count) return;
            foreach(var v in values) { Matched++; Bytes+=(long)v.Bytes; Content.Add(v.Content); }
            if (!checks || f[5]!="1" || f[13]=="-" || (f[8]!="Exact" && f[8]!="Direct")) return;
            Singles++;
            guarded.Sort(StringComparer.Ordinal);
            string key=f[11]+":"+String.Join(";",guarded.ToArray());
            Track(Gpu,key,f);
            if (parts.Count+guarded.Count!=views.Count) return;
            AllObserved++;
            parts.Sort(StringComparer.Ordinal);
            Track(Combined,key+";"+String.Join(";",parts.ToArray()),f);
        }
        static string Stats(Dictionary<string,Evidence> map) {
            int same=0, change=0;
            foreach(var e in map.Values) if (e.CrossEpoch) {
                if (e.Changed) change++; else same++;
            }
            return same+","+change;
        }
        public string Format(string key,bool checks) {
            return key+","+Matched+","+Bytes+","+Content.Count+","+checks+","+Singles+","+Stats(Gpu)+","
                +AllObserved+","+Stats(Combined)+",False";
        }
    }
    public void SaveGpu(string path) {
        if (deviceRows.Count==0) return;
        using (var w=new StreamWriter(path,false,new UTF8Encoding(false))) {
            w.WriteLine("Segment,Mesh,Pixel,Kind,MatchedGuardedViews,MatchedBytes,DistinctGpuContents,ComparisonEnabled,CheckedSingles,SameOutputGpuSets,ChangedOutputGpuSets,AllObservedSingles,SameOutputCombinedSets,ChangedOutputCombinedSets,AuthorizesReplay");
            foreach (string row in deviceRows) w.WriteLine(row);
        }
    }
    // A recurring index shape with a changing live body is a candidate
    // for topology reuse, not a safe source for transformed vertices. Keep
    // the single-site and subset observations out of the drive history.
    static readonly string[] Sites33={"Table:1:8","Table:1:16","Table:1:24","Table:1:32","Table:1:40"};
    sealed class Pattern33 {
        public string Epoch, Shape, Body;
        public bool Again, ShapeChanged, BodyChanged;
    }
    sealed class Site33 {
        public int Samples, Complete, Prior, Local, Guarded, Oversize;
        public long Bytes;
        readonly Dictionary<string,Pattern33> patterns=new Dictionary<string,Pattern33>();
        public void Add(string[] f,List<View> views,bool enabled,HashSet<string> reused) {
            Samples++;
            if (views==null || views.Count==0) return;
            if (views.Exists(v=>v.Status==6)) Guarded++;
            if (views.Exists(v=>v.Status==6 && v.Bytes>1024)) Oversize++;
            if (views.Exists(v=>!v.Captured)) return;
            Complete++;
            if (f[9]=="Local") Local++;
            if (views.TrueForAll(v=>reused.Contains(v.Record))) Prior++;
            var parts=new List<string>();
            foreach (var v in views) {
                Bytes+=(long)v.Bytes;
                parts.Add(v.Site+":"+v.Bytes.ToString(Inv)+"="+v.Record);
            }
            if (!enabled) return;
            parts.Sort(StringComparer.Ordinal);
            string key=f[6]+":"+f[11]+":"+String.Join(";",parts.ToArray());
            Pattern33 prior;
            if (!patterns.TryGetValue(key,out prior))
                patterns.Add(key,new Pattern33{Epoch=f[1],Shape=f[12],Body=f[13]});
            else {
                if (prior.Epoch!=f[1]) prior.Again=true;
                if (prior.Shape!=f[12]) prior.ShapeChanged=true;
                if (prior.Body!=f[13]) prior.BodyChanged=true;
            }
        }
        public string Format(string key,bool checks) {
            int equal=0,moving=0,different=0;
            foreach(var p in patterns.Values) if (p.Again) {
                if (p.ShapeChanged) different++;
                else if (p.BodyChanged) moving++;
                else equal++;
            }
            return key+","+String.Join(",",new object[]{Samples,Complete,Prior,Local,Bytes,Guarded,
                Oversize,checks,patterns.Count,equal,moving,different,false});
        }
    }
    readonly SortedDictionary<string,Site33> sites33=new SortedDictionary<string,Site33>(StringComparer.Ordinal);
    void Observe33(string segment,string key,string[] f,List<View> cpu) {
        if (!bank33 || f[2]!="45f081396c2c59ba" || f[4]!="0" || f[5]!="1" ||
            f[7]!="1" || f[8]!="Exact" || f[13]=="-") return;
        bool bad=ambiguous.Contains(f[14]) || repeatedIds.Contains(f[14]);
        List<DeviceView> gpu;
        device.TryGetValue(f[14],out gpu);
        var observations=new List<View>();
        var names=new HashSet<string>();
        int matched=0;
        if (cpu!=null && cpu.Count<=8) foreach(var src in cpu) {
            if (!names.Add(src.Site)) bad=true;
            var hit=gpu==null ? null : gpu.Find(v=>v.Site==src.Site);
            if (hit!=null) {
                matched++;
                if (src.Status!=6 || src.Bytes!=hit.Bytes) bad=true;
                if (hit.Record!=null) {
                    observations.Add(new View{Site=src.Site,Bytes=hit.Bytes,Record=hit.Record,Status=0});
                    continue;
                }
            }
            observations.Add(src);
        }
        if (gpu!=null && matched!=gpu.Count) bad=true;
        Observe(segment,f,observations,bad,true);
        if (bad || f[14]==Zero) return;
        Collect34(f,observations);
        for(int i=0;i<7;i++) {
            string label=key+","+(i==6 ? "FiveAndObservedRoots" : i==5 ? "8+16+24" : Sites33[i].Substring(8));
            Site33 stat;
            if (!sites33.TryGetValue(label,out stat)) sites33.Add(label,stat=new Site33());
            int first=i<5 ? i : 0;
            int end=i<5 ? i+1 : i==5 ? 3 : 5;
            var group=new List<View>();
            for(int j=first;j<end;j++) {
                var v=observations.Find(x=>x.Site==Sites33[j]);
                if (v!=null) group.Add(v);
            }
            if (group.Count!=end-first) group=null;
            else if (i==6) group=observations;
            stat.Add(f,group,CanCompare,reused);
        }
    }
    // Test 33 found a changing 288-byte view even where 16+40 was a good
    // predictor of topology. Test subsets against the preceding launch,
    // independently of the complete five-site study. The private index
    // stores observations only and is never opened by the draw path.
    readonly List<string[]> examples34 = new List<string[]>();
    static readonly int[][] Keys34 = {
        new[]{0},new[]{1},new[]{2},new[]{3},new[]{4},new[]{1,4},
        new[]{0,1,2},new[]{0,1,2,4},new[]{0,1,2,3,4}
    };
    void Collect34(string[] f,List<View> observations) {
        if (!CanCompare || observations.Count==0 || examples34.Count>=32768) return;
        var row=new[]{f[2],f[3],f[6],f[11],f[12],f[13],f[9]=="Local"?"1":"0","-","-","-","-","-"};
        int linked=0;
        for(int i=0;i<Sites33.Length;i++) {
            var v=observations.Find(x=>x.Site==Sites33[i]);
            if (v!=null && v.Captured) { row[7+i]=v.Record; linked++; }
        }
        if (linked>0) examples34.Add(row);
    }
    sealed class Key34 {
        public string Shape,Body,Descriptor,DescriptorBody;
        public bool MixedShape,MixedBody,Local;
    }
    Dictionary<string,Key34> Group34(List<string[]> rows,int[] sites,bool requireReuse) {
        var map=new Dictionary<string,Key34>();
        foreach (var row in rows) {
            string key=String.Join(":",row,0,4);
            bool ok=true;
            foreach(int i in sites) {
                string id=row[7+i];
                if (id=="-" || (requireReuse && !reused.Contains(id))) { ok=false; break; }
                key+=":"+id;
            }
            if (!ok) continue;
            Key34 set;
            if (!map.TryGetValue(key,out set)) {
                set=new Key34{Shape=row[4],Body=row[5],Local=true};
                map.Add(key,set);
            }
            set.MixedShape|=set.Shape!=row[4];
            set.MixedBody|=set.Body!=row[5];
            set.Local&=row[6]=="1";
            // Only the first eligible 288-byte candidate per shared key.
            if (set.Descriptor==null && row[10].StartsWith("G",StringComparison.Ordinal))
                { set.Descriptor=row[10]; set.DescriptorBody=row[5]; }
        }
        return map;
    }

    // Check the GPU bank's private ordinal identity, bounds and FNV stamp
    // before touching a block. No record ID or content leaves this process.
    static Dictionary<string,byte[]> Blocks34(string file,string tag,HashSet<string> needed) {
        var result=new Dictionary<string,byte[]>();
        if (needed.Count==0) return result;
        using (var r=new BinaryReader(File.Open(file,FileMode.Open,FileAccess.Read,FileShare.Read))) {
            var src=r.BaseStream;
            if (src.Length<16 || src.Length>33554432 || Encoding.ASCII.GetString(r.ReadBytes(8))!="P27INPUT")
                throw new InvalidDataException("GPU bank header");
            ulong nonce=r.ReadUInt64(), order=0;
            if (nonce.ToString("x16",Inv)!=tag) throw new InvalidDataException("GPU bank changed");
            while (src.Position<src.Length) {
                if (order>=262144 || src.Length-src.Position<16 || r.ReadUInt32()!=0x31565253U)
                    throw new InvalidDataException("GPU record header");
                uint size=r.ReadUInt32();
                ulong stamp=r.ReadUInt64();
                if (size<1 || size>1024 || size>src.Length-src.Position) throw new InvalidDataException("GPU record length");
                string id="G"+(nonce^order).ToString("x16",Inv);
                order++;
                if (size!=288 || !needed.Contains(id)) { src.Seek(size,SeekOrigin.Current); continue; }
                var data=r.ReadBytes(288);
                ulong hash=14695981039346656037UL;
                foreach(byte b in data) hash=unchecked((hash^b)*1099511628211UL);
                if (data.Length!=288 || hash!=stamp) throw new InvalidDataException("GPU study record changed");
                result.Add(id,data);
            }
        }
        return result;
    }
    public string Compare34(string cpu,string gpu,string index,string native,string reportPath,string lanesPath) {
        if (!CanCompare || !bank33 || examples34.Count==0 || !Regex.IsMatch(native,@"\A[a-f0-9]{40}\z")) return null;
        long size;
        string left=BankTag(cpu,out size), right=BankTag(gpu,out size);
        if (left==null || right==null || size>33554432) return null;
        string tag=left+"-"+right;
        var prior=new List<string[]>();
        string status="Baseline";
        bool publish=true;
        if (File.Exists(index)) {
            if (new FileInfo(index).Length>8*1024*1024) throw new InvalidDataException("Oversize subset study");
            using (var r=File.OpenText(index)) {
                var h=(r.ReadLine()??"").Split(',');
                ulong stamp,n;
                if (h.Length!=5 || h[0]!="P34V1" || !Regex.IsMatch(h[1],@"\A[a-f0-9]{40}\z") ||
                    !Regex.IsMatch(h[2],@"\A[a-f0-9]{16}-[a-f0-9]{16}\z") ||
                    !Number(h[3],9999999999999UL,out stamp) || stamp<1000000000000UL ||
                    !Number(h[4],32768,out n) || n==0) throw new InvalidDataException("Invalid subset header");
                if (h[1]!=native || h[2]!=tag) status="NewBuildOrBank";
                else if ((long)stamp>=sessionStamp) { status="SameOrOlderLaunch"; publish=false; }
                else {
                    string line;
                    while ((line=r.ReadLine())!=null) {
                        var f=line.Split(',');
                        ulong cap;
                        if (prior.Count>=32768 || f.Length!=12 || f[0]!="45f081396c2c59ba" ||
                            !Hex(f[1]) || !Number(f[2],4096,out cap) || cap==0 || !Hex(f[3]) ||
                            !Hex(f[4]) || !Hex(f[5]) || (f[6]!="0" && f[6]!="1"))
                            throw new InvalidDataException("Invalid subset record");
                        for(int i=7;i<12;i++) if (f[i]!="-" && !Regex.IsMatch(f[i],@"\AG?[a-f0-9]{16}\z"))
                            throw new InvalidDataException("Invalid subset ID");
                        prior.Add(f);
                    }
                    if ((ulong)prior.Count!=n) throw new InvalidDataException("Short subset study");
                    status="Compared";
                }
            }
        }
        var needed=new HashSet<string>();
        if (prior.Count>0) foreach (var rows in new[]{prior,examples34})
            foreach(var r in rows) if (r[10]!="-") needed.Add(r[10]);
        var data=Blocks34(gpu,right,needed);
        var summaries=new List<string>{"Scope,Status,Slot1Dwords,CurrentKeys,PriorKeys,MatchedPriorKeys,PriorShapeConflict,ShapeChanged,StableShapeChangingBody,StableShapeAndBody,StableWithLocalIndices,BlockPairs,AuthorizesReplay"};
        var blocks=new List<string>{"Scope,Slot1Dwords,InputDword,ByteOffset,Length,ShapeStableBodyChangedPairs,IdenticalBlocks,ChangedBlocks,AuthorizesReplay"};
        foreach (var sites in Keys34) {
            string label=String.Join("+",Array.ConvertAll(sites,i=>Sites33[i].Substring(8)));
            var before=Group34(prior,sites,false);
            var now=Group34(examples34,sites,false);
            var eligible=Group34(examples34,sites,true);
            int matches=0,changed=0,conflicts=0,stable=0,moving=0,local=0,pairs=0;
            var same=new int[18];
            foreach (var item in eligible) {
                Key34 last;
                if (!before.TryGetValue(item.Key,out last)) continue;
                var current=item.Value;
                matches++;
                if (last.MixedShape) { conflicts++; continue; }
                if (current.MixedShape || current.Shape!=last.Shape) { changed++; continue; }
                if (current.Local && last.Local) local++;
                if (!current.MixedBody && !last.MixedBody && current.Body==last.Body) { stable++; continue; }
                moving++;
                byte[] a,b;
                if (last.Descriptor==null || current.Descriptor==null || last.DescriptorBody==current.DescriptorBody ||
                    !data.TryGetValue(last.Descriptor,out a) || !data.TryGetValue(current.Descriptor,out b)) continue;
                pairs++;
                for(int block=0;block<18;block++) {
                    int start=block*16;
                    bool equal=true;
                    for(int j=start;j<start+16;j++) if (a[j]!=b[j]) { equal=false; break; }
                    if (equal) same[block]++;
                }
            }
            summaries.Add(String.Join(",",new object[]{"Launch",status,label,now.Count,before.Count,matches,conflicts,
                changed,moving,stable,local,pairs,false}));
            if (pairs>0) for(int i=0;i<18;i++) blocks.Add(String.Join(",",new object[]{
                "Launch",label,32,i*16,16,pairs,same[i],pairs-same[i],false}));
        }
        if (publish) {
            string tmp=index+"."+Guid.NewGuid().ToString("N")+".tmp";
            try {
                using (var w=new StreamWriter(File.Open(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None),Encoding.ASCII)) {
                    w.WriteLine(String.Join(",",new object[]{"P34V1",native,tag,sessionStamp,examples34.Count}));
                    foreach(var row in examples34) w.WriteLine(String.Join(",",row));
                }
                if (File.Exists(index)) File.Replace(tmp,index,null);
                else File.Move(tmp,index);
            } finally { if (File.Exists(tmp)) File.Delete(tmp); }
        }
        File.WriteAllLines(reportPath,summaries.ToArray(),new UTF8Encoding(false));
        if (blocks.Count>1) File.WriteAllLines(lanesPath,blocks.ToArray(),new UTF8Encoding(false));
        return status;
    }

    public void SaveSites33(string path) {
        if (sites33.Count==0) return;
        using (var w=new StreamWriter(path,false,new UTF8Encoding(false))) {
            w.WriteLine("Segment,Mesh,Pixel,Kind,Slot1Dwords,UniqueIdSingles,ObservedSets,AllRecordsSeenBeforeLaunch,WithLocalIndex,Bytes,StillGuarded,GuardedOver1024,ChecksEnabled,DistinctSets,SameShapeAndBodyAcrossEpochs,SameShapeDifferentBodyAcrossEpochs,DifferentShapeAcrossEpochs,AuthorizesReplay");
            foreach(var p in sites33) w.WriteLine(p.Value.Format(p.Key,CanCompare));
        }
    }
    public string Join(string segment,long start) {
        var gpuBins=new SortedDictionary<string,GpuBucket>(StringComparer.Ordinal);
        var bins=new SortedDictionary<string,Mesh>(StringComparer.Ordinal);
        var totals=Start();
        bool allowSets=CanCompare;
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
            Observe33(segment,key,f,list);
            if (f[14]==Zero) { m.MissingId++; continue; }
            if (ambiguous.Contains(f[14])) { m.Ambiguous++; continue; }
            if (list==null) { m.WithoutViews++; continue; }
            m.Join(f,groups,list,totals,allowSets);
            List<DeviceView> gpu;
            if (!repeatedIds.Contains(f[14]) && device.TryGetValue(f[14],out gpu)) {
                GpuBucket group;
                if (!gpuBins.TryGetValue(key,out group)) gpuBins.Add(key,group=new GpuBucket());
                group.Add(gpu,list,f,allowSets);
            }
        }
        foreach (var item in bins) {
            var m=item.Value;
            report.Add(m.Format(item.Key,allowSets));
            matched+=m.Matched; payload+=m.ActiveBytes; active+=m.Nonempty;
            checkedBodies+=m.WithBody; samples+=m.Samples;
        }
        foreach(var p in gpuBins) if (p.Value.Matched>0)
            deviceRows.Add(p.Value.Format(p.Key,allowSets));
        Finish(segment,totals);
        return String.Format(Inv,"Views linked to {0}/{1} samples    Captured input on {2}/{3} nonempty    Single-body comparisons eligible {4}    Session drops {5}",
            matched,samples,payload,active,checkedBodies,drops)
            + (commandTail ? "    Interrupted final command excluded." : "")
            + (manifestTail ? "    Interrupted final input excluded." : "");
    }
    public void Save(string dest,string stats) {
        if (report.Count==1) return;
        File.WriteAllLines(dest,report,new UTF8Encoding(false));
        File.WriteAllLines(stats,status,new UTF8Encoding(false));
    }
}
}
