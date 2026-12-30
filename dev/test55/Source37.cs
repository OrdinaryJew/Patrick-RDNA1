// One manual drive, one exact indirect shader, one actual workgroup.
// IDs stay in memory. These are comparisons of observed inputs and
// live output signatures, never a dependency proof or a replay policy.
using System;
using System.IO;
using System.Collections.Generic;
using System.Globalization;
using System.Text.RegularExpressions;

namespace Patrick.Test55 {
public sealed class Source37 {
    const string Target="45f081396c2c59ba", Zero="0000000000000000";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static readonly Regex Hex=new Regex(@"\A[0-9a-f]{16}\z");
    static readonly int[] Sites={8,16,24,32,40};
    static int Num(string s,int max) {
        int n;
        if (!Int32.TryParse(s,NumberStyles.None,Inv,out n) || n<0 || n>max || n.ToString(Inv)!=s)
            throw new InvalidDataException();
        return n;
    }
    static bool Stored(string status) { return status=="Stored" || status=="Reused" || status=="Repeat"; }
    static IEnumerable<string[]> Read(string dir,string name,int mb,int limit,string header) {
        int n=0, cols=header.Split(',').Length;
        using (var r=File.OpenText(Path.Combine(dir,"patrick-"+name+".txt"))) {
            var f=r.BaseStream;
            if (f.Length<1 || f.Length>mb*1048576L) throw new InvalidDataException();
            f.Seek(-1,SeekOrigin.End);
            if (f.ReadByte()!=10) throw new InvalidDataException();
            f.Seek(0,SeekOrigin.Begin);
            if (r.ReadLine()!=header) throw new InvalidDataException();
            string line;
            while ((line=r.ReadLine())!=null) {
                if (line.Length>320 || ++n>limit) throw new InvalidDataException();
                var cells=line.Split(',');
                if (cells.Length!=cols) throw new InvalidDataException();
                yield return cells;
            }
        }
    }
    sealed class Draw {
        public string[] F, Lanes;
        public ulong Epoch;
        public bool Bad, Wide, DuplicateProof;
        public string Constants, Proof;
        public int[] Context;
        public readonly string[] Keys=new string[5];
        public readonly int[] Sizes=new int[5];
        public readonly bool[] Guarded=new bool[5];
        public readonly SortedDictionary<int,string> Roots=new SortedDictionary<int,string>();
        public int Seen;
        public void Manifest(string[] v) {
            int slot=Num(v[2],255), bytes=Num(v[4],65536);
            if (bytes==0 || !Hex.IsMatch(v[6]) || (Stored(v[5])!=(v[6]!=Zero)) ||
                (v[7]!="0" && v[7]!="1")) { Bad=true; return; }
            string key=Stored(v[5]) ? "C"+v[6]+"/"+v[4] : null;
            if (v[1]=="Root" && v[3]=="0") {
                if (Roots.ContainsKey(slot)) Bad=true;
                else Roots.Add(slot,key);
                return;
            }
            int i=Array.IndexOf(Sites,Num(v[3],Int32.MaxValue));
            if (v[1]!="Table" || slot!=1 || i<0 || Sizes[i]!=0) { Bad=true; return; }
            Seen++; Sizes[i]=bytes; Guarded[i]=v[5]=="Guarded"; Keys[i]=key;
        }
        public void Paired(int i,int size,string id) {
            if (i<0 || !Guarded[i] || size!=Sizes[i] || Keys[i]!=null) Bad=true;
            else Keys[i]=id+"/"+size.ToString(Inv);
        }
        public string BoundKey() {
            if (Context==null || Constants==null || Context[2]!=Roots.Count ||
                Context[3]!=Roots.Count || Roots.ContainsValue(null)) return null;
            var key=Constants;
            foreach (var r in Roots) key+=":"+r.Key.ToString(Inv)+"="+r.Value;
            return key;
        }
    }
    readonly Dictionary<string,Draw> draws=new Dictionary<string,Draw>();
    int single,missing,ambiguous;
    void Commands(string dir,long start) {
        var seen=new HashSet<string>();
        var repeated=new HashSet<string>();
        foreach (var f in Read(dir,"indirect27",12,32768,
            "UtcMs,Epoch,Mesh,Pixel,Direct,Groups,Cap,RawX,Check,Path,Row,Writer,Shape,LiveBody,InputId")) {
            string id=f[14];
            if (!Hex.IsMatch(id)) throw new InvalidDataException();
            if (id!=Zero && !seen.Add(id)) repeated.Add(id);
            long time=Int64.Parse(f[0],NumberStyles.None,Inv);
            if (time<start || time>=start+180000 || f[2]!=Target || f[4]!="0" ||
                f[5]!="1" || f[7]!="1" || f[8]!="Exact" || f[13]=="-") continue;
            if (!Hex.IsMatch(f[3]) || !Hex.IsMatch(f[11]) || !Hex.IsMatch(f[12]) || !Hex.IsMatch(f[13]) ||
                Num(f[6],4096)==0) throw new InvalidDataException();
            if (f[9]=="Local") Num(f[10],32767);
            else if ((f[9]!="Miss" && f[9]!="NoBank") || f[10]!="") throw new InvalidDataException();
            single++;
            if (id==Zero) missing++;
            else draws[id]=new Draw{F=f,Epoch=UInt64.Parse(f[1],NumberStyles.None,Inv)};
        }
        foreach (string k in repeated) draws.Remove(k);
        ambiguous=single-missing-draws.Count;
    }
    void Manifest(string dir) {
        Draw d;
        foreach(var v in Read(dir,"input27",24,196608,"InputId,Kind,Slot,Dword,Bytes,Status,RecordId,Piece,Dropped")) {
            if (v[8]!="0") throw new InvalidDataException();
            if (draws.TryGetValue(v[0],out d)) d.Manifest(v);
        }
        // Check the paired witness against the matching pre-bank row. A
        // session ordinal alone does not attest that the GPU tile retired.
        var gpu=Read(dir,"gpu31",2,16384,"InputId,Slot,Dword,Bytes,ContentId,Repeat");
        using (var raw=gpu.GetEnumerator()) {
            foreach (var v in Read(dir,"gpu32",2,16384,"InputId,Slot,Dword,Bytes,ContentId,Status,RecordId,Repeat")) {
                if (!raw.MoveNext() || String.Join(",",raw.Current)!=String.Join(",",v,0,5)+","+v[7])
                    throw new InvalidDataException();
                if (!draws.TryGetValue(v[0],out d) || !Stored(v[5])) continue;
                if (v[1]!="1" || !Hex.IsMatch(v[6]) || v[6]==Zero || Num(v[4],16384)==0) {
                    d.Bad=true; continue;
                }
                d.Paired(Array.IndexOf(Sites,Num(v[2],Int32.MaxValue)),Num(v[3],1024),"G"+v[6]);
            }
            if (raw.MoveNext()) throw new InvalidDataException();
        }
    }
    void Survey(string dir) {
        var sizes=new Dictionary<int,int>();
        var records=new Dictionary<string,string>();
        var lanes=new Dictionary<string,string>();
        foreach (var v in Read(dir,"source37",4,20480,"InputId,Kind,Bytes,Identity,Details")) {
            Draw d;
            int bytes=Num(v[2],32768), id=Num(v[3],16384);
            if (v[1]=="Wide") {
                int prior;
                if (bytes<=1024 || id==0 || v[4]!="0" ||
                    (sizes.TryGetValue(id,out prior) ? prior!=bytes : id!=sizes.Count+1))
                    throw new InvalidDataException();
                sizes[id]=bytes;
                if (draws.TryGetValue(v[0],out d)) { d.Paired(4,bytes,"W"+v[3]); d.Wide=true; }
                continue;
            }
            if (!draws.TryGetValue(v[0],out d)) continue;
            var parts=v[4].Split(':');
            if (v[1]=="Context" && parts.Length==7 && bytes==0 && d.Context==null) {
                d.Context=Array.ConvertAll(parts,s=>Num(s,65536));
                var c=d.Context;
                if (c[0]!=d.Seen || c[3]!=d.Roots.Count || c[3]>c[2] || c[5]>15 ||
                    (id!=0 && c[6]>64) || id>4096) d.Bad=true;
                if (id!=0) d.Constants=v[3]+"/"+parts[6];
            } else if (v[1]=="Blocks" && parts.Length==18 && id==0 && bytes==288 && d.Lanes==null) {
                if (d.Sizes[3]!=288 || !d.Guarded[3] || Array.Exists(parts,s=>Num(s,16384)==0)) d.Bad=true;
                // All 18 blocks span the full banked view. Contradictory
                // same-session identities would invalidate the correlations.
                string key=d.Keys[3], old;
                if (key!=null) {
                    if ((records.TryGetValue(key,out old) && old!=v[4]) ||
                        (lanes.TryGetValue(v[4],out old) && old!=key)) throw new InvalidDataException();
                    records[key]=v[4]; lanes[v[4]]=key;
                }
                d.Lanes=parts;
            } else d.Bad=true;
        }
    }
    void Proof(string dir) {
        if (!File.Exists(Path.Combine(dir,"patrick-proof36.txt"))) return;
        foreach (var v in Read(dir,"proof36",4,16384,
            "UtcMs,Epoch,Mesh,Pixel,Direct,InputId,Keyed,Stride,LiveFaces,LiveVertices,AttributeBytes,Class,MatchedAttributeBytes")) {
            Draw d;
            if (!draws.TryGetValue(v[5],out d)) continue;
            if (String.Join(",",v,0,5)!=String.Join(",",d.F,0,5) || d.Proof!=null) d.DuplicateProof=true;
            int stride=Num(v[7],65535), faces=Num(v[8],128), verts=Num(v[9],128);
            int attr=Num(v[10],999999), matched=Num(v[12],999999);
            if (stride<16 || stride%4!=0 || verts==0 || verts>3*faces || (stride-16)*verts!=attr ||
                (v[11]=="PositionChanged" ? matched==0 || matched!=attr : matched!=0)) d.DuplicateProof=true;
            d.Proof=v[11];
        }
    }
    sealed class Group {
        public Draw First;
        public int Samples;
        public bool CrossEpoch, ShapeChanged, BodyChanged;
    }
    sealed class Test {
        readonly Dictionary<string,Group> groups=new Dictionary<string,Group>();
        int samples;
        public Draw Add(Draw d,string key) {
            Group g;
            if (!groups.TryGetValue(key,out g)) groups.Add(key,g=new Group{First=d});
            g.Samples++; samples++;
            g.ShapeChanged |= g.First.F[12]!=d.F[12];
            g.BodyChanged |= g.First.F[13]!=d.F[13];
            if (d.Epoch==g.First.Epoch) return null;
            g.CrossEpoch=true;
            return g.First;
        }
        public string Format(string label) {
            int repeated=0, rows=0, stable=0, same=0;
            foreach (var g in groups.Values) if (g.CrossEpoch) {
                repeated++; rows+=g.Samples;
                if (!g.ShapeChanged) { stable++; if (!g.BodyChanged) same++; }
            }
            return String.Join(",",new object[]{label,samples,groups.Count,repeated,rows,stable,same,false});
        }
    }
    public const string CoverageHeader="Segment,ExactSingleVisible,MissingId,AmbiguousId,IncompleteOrInconsistent,WithContext,WithWiderDependencies,MissingConstants,MissingRootViews,FiveViews,Wide40Recovered,FiveWithWide40,WithBlocks,PriorProofRows,PriorPositionOnly,PriorExact,EarlierFourViewComparisons,Changed32,ComparableRootConstants,ChangedRootConstants,Changed32StableShapeChangedBody,AuthorizesReplay";
    public const string CompareHeader="Segment,ObservedInputs,Samples,DistinctSets,CrossEpochSets,CrossEpochSamples,StableShapeSets,StableShapeAndBodySets,AuthorizesReplay";
    public const string LaneHeader="Segment,Dword32ByteOffset,ComparedToEarlierEpoch,SameBlock,ChangedBlock,SameBlockChangedBody,AuthorizesReplay";
    public string Coverage;
    public readonly List<string> Comparisons=new List<string>(), Blocks=new List<string>();
    void Summarize() {
        var pair=new Test(); var four=new Test(); var five=new Test(); var bound=new Test();
        int invalid=0, contexts=0, other=0, constMissing=0, rootsMissing=0, complete=0, wide=0, completeWide=0;
        int blocks=0, proofs=0, position=0, exact=0, comparisons=0;
        int changed32=0, constants=0, changedConstants=0, moved=0;
        int[] same=new int[18], changedBody=new int[18];
        var sorted=new List<Draw>(draws.Values);
        sorted.Sort((a,b)=>a.Epoch.CompareTo(b.Epoch));
        foreach (Draw d in sorted) {
            if (d.Bad || d.Context==null) { invalid++; continue; }
            contexts++;
            if (d.Context[1]!=0 || d.Context[4]!=0 || d.Context[5]!=0) other++;
            if (d.Constants==null) constMissing++;
            if (d.Context[2]!=d.Roots.Count || d.Roots.ContainsValue(null)) rootsMissing++;
            if (d.Wide) wide++;
            if (d.Proof!=null && !d.DuplicateProof) {
                proofs++;
                if (d.Proof=="PositionChanged") position++;
                if (d.Proof=="Exact") exact++;
            }
            var k=d.Keys;
            string prefix=d.F[3]+":"+d.F[6]+":"+d.F[11]+":";
            if (k[1]==null || k[4]==null) continue;
            string side=prefix+k[1]+":"+k[4];
            pair.Add(d,side);
            if (k[0]==null || k[2]==null) continue;
            string core=side+":"+k[0]+":"+k[2];
            var prior=four.Add(d,core);
            if (k[3]==null) continue;
            complete++;
            if (d.Wide) completeWide++;
            string all=core+":"+k[3];
            five.Add(d,all);
            string extra=d.BoundKey();
            if (extra!=null) bound.Add(d,all+":"+extra);
            if (d.Lanes==null) continue;
            blocks++;
            // Compare with the first earlier epoch of the same four-view
            // subset. Never compare neighboring frames by proximity alone.
            if (prior==null || prior.Lanes==null || prior.Keys[3]==null) continue;
            comparisons++;
            if (d.Constants!=null && prior.Constants!=null) {
                constants++;
                if (d.Constants!=prior.Constants) changedConstants++;
            }
            if (k[3]!=prior.Keys[3]) {
                changed32++;
                if (d.F[12]==prior.F[12] && d.F[13]!=prior.F[13]) moved++;
            }
            for (int i=0;i<18;i++) if (d.Lanes[i]==prior.Lanes[i]) {
                same[i]++;
                if (d.F[13]!=prior.F[13]) changedBody[i]++;
            }
        }
        Coverage=String.Join(",",new object[]{single,missing,ambiguous,invalid,contexts,other,constMissing,
            rootsMissing,complete,wide,completeWide,blocks,proofs,position,exact,comparisons,changed32,
            constants,changedConstants,moved,false});
        Comparisons.Add(pair.Format("16+40"));
        Comparisons.Add(four.Format("8+16+24+40"));
        Comparisons.Add(five.Format("AllFive"));
        Comparisons.Add(bound.Format("AllFive+RootSrvs+RootConstants"));
        for (int i=0;i<18;i++) Blocks.Add(String.Join(",",new object[]{
            i*16,comparisons,same[i],comparisons-same[i],changedBody[i],false}));
    }
    public static Source37 Run(string dir,long start) {
        if (start<1000000000000L || start>9999999999999L) return null;
        var result=new Source37();
        result.Commands(dir,start);
        if (result.single==0) return null;
        result.Manifest(dir);
        result.Survey(dir);
        result.Proof(dir);
        result.Summarize();
        return result;
    }
}
}
