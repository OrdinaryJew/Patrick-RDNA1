// Native command counts, sparse hardware results and sampled resource aliases.
// Keep all three separate. No command can be suppressed on these observations.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;

namespace Patrick.Test60 {
public sealed class Census38 {
    const string Census="Segment,Program,Queue,Kind,Variant,TX,TY,TZ,X,Y,Z,Calls,Submits,TotalGroups,ZeroCalls,UnknownCalls,MaxRecords,RecordCeiling,Counted,Gated,Clamped,Overflow,FirstEpoch,LastEpoch,FirstMs,LastMs,DetailLoss";
    const string Bindings="Segment,Epoch,Program,Queue,Kind,Binding,Slot,Dword,Write,Prior,Status,Dimension,Bytes,Width,Height,DepthOrArray,Levels,Format,FirstMip,MipCount,FirstSlice,SliceCount,Observed,SameResource,SameSample,BackingRemaining";
    const string Edges="Segment,Writer,WriterQueue,WriterKind,Reader,ReaderQueue,ReaderKind,Role,Scope,CrossEpoch,Hits,OverlapBytes,Images,Unresolved,Special,Truncated";
    const string Gpu="Segment,Epoch,Program,Indirect,CountGated,GroupThreads,Invocations";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static void Check(bool ok) { if (!ok) throw new InvalidDataException("Inconsistent native census record"); }
    static ulong Num(string s) {
        ulong n;
        if (s.Length>20 || !UInt64.TryParse(s,NumberStyles.None,Inv,out n)) throw new InvalidDataException("Missing unsigned integer");
        return n;
    }
    static bool Bit(string s) { Check(s=="0"||s=="1"); return s=="1"; }
    static void Word(string s) {
        Check(s.Length<=64);
        foreach(char c in s) Check((c>='A'&&c<='Z') || (c>='a'&&c<='z') || (c>='0'&&c<='9'));
    }
    static void ProgramAt(string[] r,int i,bool compute) {
        Check(r[i].Length==16);
        foreach(char c in r[i]) Check((c>='a'&&c<='f') || (c>='0'&&c<='9'));
        Check(r[i+1]=="Main" || r[i+1]=="Async");
        string kind=r[i+2];
        Check(kind=="Direct" || kind=="Indirect" || (!compute && (kind=="Mesh" || kind=="Pixel" || kind=="MeshArgs")));
    }
    static ulong Add(ulong a,ulong b) { return checked(a+b); }
    static string Csv(params object[] cells) {
        // Every string output is validated above or formed from literal labels.
        return String.Join(",",Array.ConvertAll(cells,x=>Convert.ToString(x,Inv)));
    }
    sealed class Record {
        public ulong First=UInt64.MaxValue,Last,Begin=UInt64.MaxValue,End,Calls,Submits,Groups,Zero,Unknown,Max,Bound,Peak;
        public string Shape="";
        public bool Overflow,Mixed;
    }
    sealed class Health {
        public ulong First=UInt64.MaxValue,Last,Begin=UInt64.MaxValue,End,Calls,Unknown,Loss,Overflow,Hardware,NotJoined;
        public HashSet<string> Programs=new HashSet<string>();
    }
    sealed class Count {
        public ulong N,Bytes,Images,Unknown,Special,Truncated;
    }
    sealed class Slot {
        public ulong N,Same,Changed,StableSamples,DifferentSamples,First=UInt64.MaxValue,Last;
    }
    sealed class Query {
        public ulong N,Empty,Threads,Groups,Unknown;
    }
    sealed class Source {
        public bool Found;
        public int Good,Bad,Outside;
        public string State {
            get {return !Found?"Unavailable":Bad>0?(Good>0?"Partial":"Rejected"):Good>0?"Observed":"NoRows";}
        }
        public override string ToString() { return Csv(State,Good,Bad,Outside); }
    }
    readonly Dictionary<string,string> ids=new Dictionary<string,string>();
    readonly Dictionary<string,Health> drives=new Dictionary<string,Health>();
    readonly Dictionary<string,Record> programs=new Dictionary<string,Record>();
    readonly Dictionary<string,Count> deps=new Dictionary<string,Count>();
    readonly Dictionary<string,Slot> slots=new Dictionary<string,Slot>();
    readonly Dictionary<string,Query> queries=new Dictionary<string,Query>();
    readonly HashSet<string> hardwareKeys=new HashSet<string>();
    string root;

    Source Read(string name,string header,Action<string[],Health> visit) {
        Source status=new Source();
        string path=Path.Combine(root,"patrick-"+name+".txt");
        if (!File.Exists(path)) return status;
        status.Found=true;
        if (new FileInfo(path).Length>268435456) {status.Bad++;return status;}
        int size=header.Split(',').Length;
        using (var f=new StreamReader(path)) {
            if(f.ReadLine()!=header) {status.Bad++;return status;}
            string line;
            while ((line=f.ReadLine())!=null) {
                if(line.Length==0) continue;
                if(line.Length>2048) {status.Bad++;continue;}
                string[] r=line.Split(',');
                if(r.Length!=size) {status.Bad++;continue;}
                string id;
                if(!ids.TryGetValue(r[0],out id)) {status.Outside++;continue;}
                r[0]=id;
                try {visit(r,drives[id]);status.Good++;}
                catch(InvalidDataException) {status.Bad++;}
                catch(OverflowException) {status.Bad++;}
            }
        }
        return status;
    }
    void Note(string[] r,Health h) {
        ProgramAt(r,1,true);
        bool direct=r[3]=="Direct";
        ulong[] n=new ulong[r.Length];
        for(int i=4;i<r.Length;i++) n[i]=Num(r[i]);
        for(int i=4;i<=10;i++) Check(n[i]<=UInt32.MaxValue);
        Check(n[4]<=31 && n[11]>0 && n[11]<=UInt32.MaxValue && n[16]<=UInt32.MaxValue);
        bool counted=Bit(r[18]), gated=Bit(r[19]), overflow=Bit(r[21]);
        Bit(r[20]);
        Check(n[22]<=n[23] && n[24]<=n[25] && n[25]-n[24]<=180000);
        Check(n[17]>=n[16] && n[17]<=n[16]*n[11]);
        ulong volume=0;
        if(direct) {
            Check(!counted && !gated && n[16]==1 && n[17]==n[11] && n[12]>=n[11] && n[15]==0);
            bool failed=false;
            try { volume=checked(n[8]*n[9]*n[10]); Check(n[13]==checked(volume*n[11])); }
            catch (OverflowException) { failed=true; }
            Check(overflow==failed && (!overflow || n[13]==UInt64.MaxValue));
            Check(n[14]==((n[8]==0 || n[9]==0 || n[10]==0)?n[11]:0UL));
        } else {
            Check(n[8]==0 && n[9]==0 && n[10]==0 && !overflow && n[13]==0 && n[14]==0 && n[15]==n[11]);
        }
        string tag=String.Join(",",r,0,8)+","+String.Join(",",r,18,3);
        Record a;
        if(!programs.TryGetValue(tag,out a)) programs.Add(tag,a=new Record());
        string shape=direct?r[8]+"x"+r[9]+"x"+r[10]:"Unknown";
        ulong calls=Add(a.Calls,n[11]),submits=Add(a.Submits,n[12]),records=Add(a.Bound,n[17]);
        if(a.Shape!="" && shape!=a.Shape) a.Mixed=true;
        if(a.Shape=="" || volume>a.Peak) {a.Shape=shape;a.Peak=volume;}
        a.First=Math.Min(a.First,n[22]);a.Last=Math.Max(a.Last,n[23]);
        a.Begin=Math.Min(a.Begin,n[24]);a.End=Math.Max(a.End,n[25]);
        a.Calls=calls;a.Submits=submits;a.Bound=records;a.Zero+=n[14];a.Unknown+=n[15];
        a.Overflow|=overflow || UInt64.MaxValue-a.Groups<n[13];
        a.Groups=a.Overflow?UInt64.MaxValue:a.Groups+n[13];a.Max=Math.Max(a.Max,n[16]);
        h.First=Math.Min(h.First,n[22]); h.Last=Math.Max(h.Last,n[23]);
        h.Begin=Math.Min(h.Begin,n[24]); h.End=Math.Max(h.End,n[25]);
        h.Calls+=n[11]; h.Unknown+=n[15]; h.Programs.Add(r[1]);h.Loss=Math.Max(h.Loss,n[26]);
        if(overflow) h.Overflow++;
        // Pipeline statistics are Main-only, sampled once per chosen epoch
        // and shader per thread. Variant and exact command identity are absent.
        if(r[2]=="Main" && n[5]<=1024 && n[6]<=1024 && n[7]<=1024)
            hardwareKeys.Add(Csv(r[0],r[1],r[3],r[19],n[5]*n[6]*n[7]));
    }
    void Hardware(string[] r,Health h) {
        ulong epoch=Num(r[1]),threads=Num(r[5]),invocations=Num(r[6]);
        string kind=Bit(r[3])?"Indirect":"Direct";
        Bit(r[4]);
        string key=Csv(r[0],r[2],kind,r[4],threads);
        if(epoch<h.First || epoch>h.Last || !hardwareKeys.Contains(key)) {h.NotJoined++;return;}
        Query q;
        if(!queries.TryGetValue(key,out q)) queries.Add(key,q=new Query());
        q.Threads=Add(q.Threads,invocations);q.N++;
        if(invocations==0) q.Empty++;
        if(threads==0 || invocations%threads!=0) q.Unknown++;
        else q.Groups+=invocations/threads;
        h.Hardware++;
    }
    void Binding(string[] r,Health h) {
        ProgramAt(r,2,true);
        ulong epoch=Num(r[1]);
        Bit(r[8]);
        foreach(int i in new int[]{5,9,10,11,22,23,24}) Word(r[i]);
        for(int i=6;i<=7;i++) Num(r[i]);
        for(int i=12;i<=17;i++) Num(r[i]);
        for(int i=18;i<=21;i++) if(r[i]!="") Num(r[i]);
        if(r[25]!="") Num(r[25]);
        for(int i=23;i<=24;i++) Check(r[i]=="Same"||r[i]=="Changed"||r[i]=="Unknown");
        string tag=r[0]+","+String.Join(",",r,2,21)+","+r[25];
        Slot slot;
        if(!slots.TryGetValue(tag,out slot)) slots.Add(tag,slot=new Slot());
        slot.N++;slot.First=Math.Min(slot.First,epoch);slot.Last=Math.Max(slot.Last,epoch);
        if(r[23]=="Same") slot.Same++; if(r[23]=="Changed") slot.Changed++;
        if(r[24]=="Same") slot.StableSamples++; if(r[24]=="Changed") slot.DifferentSamples++;
    }
    void Edge(string[] r,Health h) {
        ProgramAt(r,1,false);ProgramAt(r,4,false);
        Bit(r[9]);
        Check(r[7]=="Read" || r[7]=="Arguments" || r[7]=="Counter" || r[7]=="Overwrite" || r[7]=="Survey");
        Check(r[8]=="Sample" || r[8]=="SameList" || r[8]=="OtherList" || r[8]=="OtherEpoch" || r[8]=="OtherQueue");
        bool survey=r[7]=="Survey";
        Check(survey==(r[8]=="Sample"));
        ulong n=Num(r[10]),bytes=Num(r[11]),images=Num(r[12]),unknown=Num(r[13]),special=Num(r[14]),cut=Num(r[15]);
        Check(n>0 && images<=n && special<=n);
        if(survey) Check(r[1]=="0000000000000000" && images==0 && bytes==0 && r[9]=="0");
        else Check(unknown==0 && special==0 && cut==0 && (bytes>0 || images>0));
        string tag=String.Join(",",r,0,10);
        Count a;
        if(!deps.TryGetValue(tag,out a)) deps.Add(tag,a=new Count());
        ulong hits=Add(a.N,n),total=Add(a.Bytes,bytes),miss=Add(a.Unknown,unknown),limited=Add(a.Truncated,cut);
        a.N=hits;a.Bytes=total;a.Images+=images;a.Unknown=miss;a.Special+=special;a.Truncated=limited;
    }
    void Output<T>(string report,string header,Dictionary<string,T> rows,Func<T,string> fields) {
        string file=Path.Combine(root,"test60-"+report+".csv");
        if(rows.Count==0) return;
        var names=new List<string>(rows.Keys);
        names.Sort(StringComparer.Ordinal);
        using(var w=new StreamWriter(file,false)) {
            w.WriteLine(header);
            foreach(string name in names) w.WriteLine(name+","+fields(rows[name]));
        }
    }
    public void Build(string folder,string[] segments) {
        root=folder;
        foreach(string id in segments) {
            int cut=id.LastIndexOf('-');
            string raw=id.Substring(cut+1);
            Check(Num(raw)>0);
            ids.Add(raw,id);drives.Add(id,new Health());
        }
        Source primary=Read("census38",Census,Note);
        Source gpu=Read("dispatch36",Gpu,Hardware);
        Source bindings=Read("bindings38",Bindings,Binding);
        Source edges=Read("edges38",Edges,Edge);
        Output("census","Segment,Program,Queue,Kind,Variant,TX,TY,TZ,Counted,Gated,Clamped,Calls,Submits,TotalGroups,ZeroCalls,UnknownCalls,MaxRecords,RecordCeiling,PeakShape,MultipleShapes,Overflow,FirstEpoch,LastEpoch,FirstMs,LastMs",
            programs,a=>Csv(a.Calls,a.Submits,a.Overflow?"":a.Groups.ToString(Inv),a.Zero,a.Unknown,a.Max,a.Bound,a.Shape,a.Mixed,a.Overflow,a.First,a.Last,a.Begin,a.End));
        Output("dispatch-evidence","Segment,Program,Kind,Gated,GroupThreads,Queue,GpuSamples,EmptySamples,Invocations,ExactGroupsInSamples,UnknownSamples,Scope",
            queries,q=>Csv("Main",q.N,q.Empty,q.Threads,q.Groups,q.Unknown,"Sampled pipeline statistics. Queue and program match only"));
        Output("compute-bindings","Segment,Program,Queue,Kind,Binding,Slot,Dword,Write,Prior,Status,Dimension,Bytes,Width,Height,DepthOrArray,Levels,Format,FirstMip,MipCount,FirstSlice,SliceCount,Observed,BackingRemaining,Samples,FirstEpoch,LastEpoch,SameResource,ChangedResource,SameSample,ChangedSample",
            slots,s=>Csv(s.N,s.First,s.Last,s.Same,s.Changed,s.StableSamples,s.DifferentSamples));
        Output("dependencies","Segment,Writer,WriterQueue,WriterKind,Reader,ReaderQueue,ReaderKind,Role,Scope,CrossEpoch,Hits,OverlapBytes,Images,Unresolved,Special,Truncated,Evidence",
            deps,d=>Csv(d.N,d.Bytes,d.Images,d.Unknown,d.Special,d.Truncated,
                d.Images!=0||d.Bytes!=0?"Possible alias in recording order":"Sampled commands only"));
        const string HealthHeader="Segment,Programs,RecordedCalls,UnknownCalls,FirstMs,LastMs,RecordedSpanMs,DetailLossCumulative,OverflowRows,HardwareJoined,HardwareUnmatched,";
        Output("census-health",HealthHeader+
            "CommandStatus,CommandRows,BadCommandRows,OtherCommandRows,HardwareStatus,HardwareRows,BadHardwareRows,OtherHardwareRows,"+
            "BindingStatus,BindingRows,BadBindingRows,OtherBindingRows,DependencyStatus,DependencyRows,BadDependencyRows,OtherDependencyRows,Scope",
            drives,h=>Csv(h.Programs.Count,h.Calls,h.Unknown,h.Calls>0?h.Begin.ToString(Inv):"",h.Calls>0?h.End.ToString(Inv):"",
                h.Calls>0?(h.End-h.Begin).ToString(Inv):"",h.Loss,h.Overflow,h.Hardware,h.NotJoined,
                primary,gpu,bindings,edges,"Recording span only. Source row and error counts are file-wide. No dependency or frame-time proof"));
    }
}
}
