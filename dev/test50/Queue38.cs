// List timestamp envelopes. The QPC bracket estimates clock uncertainty
// at sampling time. It cannot bound driver latency, GPU clock drift, or
// execution inside a command list. No assignment to a Present by ownership.
using System;
using System.IO;
using System.Globalization;
using System.Collections.Generic;
using System.Text;
namespace Patrick.Test50 {
public sealed class Queue38 {
    const string Header="Queue,Submission,WaitBits,SentGpu,Frequency,BeforeQpc,AfterQpc,FirstGpu,LastGpu,RetiredEpoch,Sequence,Dropped";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static void Check(bool ok,string reason) { if(!ok) throw new InvalidDataException(reason); }
    static string Number(double x) { return x.ToString("0.######",Inv); }
    static double Delta(ulong a,ulong b) { return a>=b?(double)(a-b):-(double)(b-a); }
    sealed class Writer:IDisposable {
        readonly StreamWriter file;
        readonly int width;
        readonly string segment;
        public Writer(Queue38 src,string name,string columns) {
            string path=Path.Combine(src.dest,"test50-queue-"+name+".csv");
            bool append=File.Exists(path);
            file=new StreamWriter(path,true,new UTF8Encoding(true));
            segment=src.id;
            width=columns.Split(',').Length;
            if(!append) file.WriteLine("Segment,"+columns);
        }
        // Only fixed labels and numeric values.
        public void Put(string row) {
            Check(row.Split(',').Length==width,"Incorrect queue report width");
            file.WriteLine(segment+","+row);
        }
        public void Dispose() { file.Dispose(); }
    }
    sealed class Span {
        public ulong Id,Start,End,Epoch,Sequence;
        public int Wait,Block;
        public double A,B,Sent,Error,Earlier,Later,Bracket;
    }
    struct Edge {
        public double Time;
        public int Type,Delta;
        public Edge(double at,int kind,int delta) { Time=at;Type=kind;Delta=delta; }
    }
    // 0/1 central list envelopes, 2/3 inner, 4/5 outer, then disjoint gap
    // labels per queue. Wait labels refer to a submission, not to a duration.
    const int GapCount=7;
    const int Tracks=6+GapCount*2;
    const string TotalsHead="ElapsedMs,MainListMs,AsyncListMs,MainOnlyMs,AsyncOnlyMs,BothMs,OutsideListsMs,"+
        "InsideAnyInnerMs,InsideAnyOuterMs,BracketSensitiveMs,MainInnerMs,MainOuterMs,AsyncInnerMs,AsyncOuterMs,"+
        "MainNoWaitGapMs,MainCopyGapMs,MainOtherGapMs,MainRelayGapMs,MainMixedGapMs,MainIntraGapMs,MainBeforeSendMs,MainUnknownGapMs,"+
        "AsyncNoWaitGapMs,AsyncCopyGapMs,AsyncOtherGapMs,AsyncRelayGapMs,AsyncMixedGapMs,AsyncIntraGapMs,AsyncBeforeSendMs,AsyncUnknownGapMs";
    sealed class Totals {
        readonly double[] data=new double[14+2*(GapCount+1)];
        public double Wall { get { return data[0]; } }
        public void Accumulate(int[] live,double ms) {
            bool m=live[0]>0,a=live[1]>0;
            data[0]+=ms;
            if(m) data[1]+=ms;
            if(a) data[2]+=ms;
            data[m?(a?5:3):(a?4:6)]+=ms;
            bool inner=live[2]>0 || live[3]>0,outer=live[4]>0 || live[5]>0;
            if(inner) data[7]+=ms;
            if(outer) data[8]+=ms;
            if(outer && !inner) data[9]+=ms;
            for(int q=0;q<2;q++) {
                if(live[2+q]>0) data[10+q*2]+=ms;
                if(live[4+q]>0) data[11+q*2]+=ms;
                if(live[q]>0) continue;
                int tag=GapCount;
                for(int k=0;k<GapCount;k++) if(live[6+q*GapCount+k]>0) {
                    if(tag!=GapCount) { tag=GapCount;break; }
                    tag=k;
                }
                data[14+q*(GapCount+1)+tag]+=ms;
            }
        }
        public void Add(Totals part) {
            for(int j=0;j<data.Length;j++) data[j]+=part.data[j];
        }
        public string Values() {
            double ms=data[0];
            Check(Math.Abs(data[3]+data[4]+data[5]+data[6]-ms)<0.001,"Parallel list overlap counted twice");
            Check(data[7]<=ms-data[6]+0.001 && data[8]>=ms-data[6]-0.001,"Invalid clock envelopes");
            for(int q=0;q<2;q++) {
                double total=data[q+1];
                for(int j=0;j<=GapCount;j++) total+=data[14+q*(GapCount+1)+j];
                Check(Math.Abs(total-ms)<0.001,"Gap accounting mismatch");
            }
            return String.Join(",",Array.ConvertAll<double,string>(data,Number));
        }
    }
    sealed class Links {
        public ulong First,Last,StartEpoch,EndEpoch;
        public int Count;
        public void Touch(Span x) {
            if(Count++==0) { First=x.Id;StartEpoch=x.Epoch; }
            Last=x.Id;EndEpoch=x.Epoch;
        }
        public string Values() {
            return Count==0?"0,,,,":Count+","+First+","+Last+","+StartEpoch+","+EndEpoch;
        }
    }
    readonly List<Span>[] records={new List<Span>(),new List<Span>()};
    readonly List<Edge> events=new List<Edge>();
    readonly ulong[] frequency=new ulong[2];
    readonly int[] inWindow=new int[2];
    long[] qpcs;
    double[] points;
    Totals[] frames,slices;
    Links[,] links;
    readonly Totals total=new Totals();
    string id,dest;
    long start,rate;
    int malformed,backwards,duplicates,uncalibrated,breaks,empty,overlap,bracketWide,nonmonotone,mixedWait;
    ulong previousSequence,dropped,skipped;
    double maxBracket,maxChange;
    int jumps;
    int driverInside,driverOutside,bracketOnly;
    double maxDriverOffset;
    bool available;
    double Time(ulong t) { return Delta(t,(ulong)start)*1000.0/rate; }
    void Read(string path) {
        if(!File.Exists(path)) return;
        using(var input=new StreamReader(path)) {
            string head=input.ReadLine();
            bool driver=head==Header+",DriverQpc";
            if(!driver && head!=Header) { malformed++;return; }
            available=true;
            var v=new ulong[driver?13:12];
            string line;
            while((line=input.ReadLine())!=null) {
                if(line.Length==0) continue;
                if(line.Length>512) { malformed++;breaks++;continue; }
                var a=line.Split(',');
                bool ok=a.Length==v.Length;
                for(int k=0;ok && k<v.Length;k++) ok=UInt64.TryParse(a[k],NumberStyles.None,Inv,out v[k]);
                if(!ok || v[0]>1 || v[1]==0 || v[2]>7 || v[10]==0) { malformed++;breaks++;continue; }
                if(v[10]<=previousSequence) { duplicates++;breaks++;continue; }
                if(v[10]-previousSequence>1) { skipped+=v[10]-previousSequence-1;breaks++; }
                previousSequence=v[10];
                if(v[11]<dropped) { malformed++;breaks++;continue; }
                if(v[11]>dropped) { dropped=v[11];breaks++; }
                int q=(int)v[0];
                if(v[3]==0 || v[4]==0 || v[5]==0 || v[7]==0 ||
                    (frequency[q]!=0 && frequency[q]!=v[4])) { uncalibrated++;breaks++;continue; }
                if(v[6]<v[5] || v[8]<v[7]) { backwards++;breaks++;continue; }
                frequency[q]=v[4];
                double left=Time(v[5]),right=Time(v[6]),mid=(left+right)*.5;
                // A GetClockCalibration CPU timestamp pairs directly with
                // SentGpu. Keep both host reads and extend the uncertainty
                // interval if the driver sample lies outside those reads.
                if(driver && v[12]!=0) {
                    mid=Time(v[12]);
                    if(v[12]>=v[5] && v[12]<=v[6]) driverInside++;
                    else {
                        driverOutside++;
                        maxDriverOffset=Math.Max(maxDriverOffset,Math.Max(mid-right,left-mid));
                    }
                } else bracketOnly++;
                var s=new Span { Id=v[1],Start=v[7],End=v[8],Wait=(int)v[2],Epoch=v[9],Sequence=v[10],Block=breaks,
                    Sent=mid,A=mid+Delta(v[7],v[3])*1000.0/v[4],B=mid+Delta(v[8],v[3])*1000.0/v[4],
                    Error=Math.Max(mid-left,right-mid),Earlier=Math.Max(0,mid-left),Later=Math.Max(0,right-mid),Bracket=right-left };
                records[q].Add(s);
            }
        }
    }
    void Range(double a,double b,int kind) {
        a=Math.Max(0,a); b=Math.Min(180000,b);
        if(b<=a) return;
        events.Add(new Edge(a,kind,1));
        events.Add(new Edge(b,kind,-1));
    }
    static int Tag(int bits) {
        switch(bits) { case 0:return 0; case 1:return 1; case 2:return 2; case 4:return 3; default:return 4; }
    }
    void Plan(int q) {
        var spans=records[q];
        // Host retirement order can differ between queues. Compare raw GPU
        // tick order only within a single queue and clock frequency.
        spans.Sort(delegate(Span x,Span y) {
            int n=x.Start.CompareTo(y.Start);
            return n==0?x.Sequence.CompareTo(y.Sequence):n;
        });
        Span prev=null;
        var seen=new HashSet<ulong>();
        foreach(Span s in spans) {
            bool first=seen.Add(s.Id);
            if(s.B+s.Later>=0 && s.A-s.Earlier<180000) {
                inWindow[q]++;
                if(s.Start==s.End) empty++;
                maxBracket=Math.Max(maxBracket,s.Bracket);
                if(s.Bracket>1) bracketWide++;
                if(prev!=null && s.A<prev.B) overlap++;
                if(prev!=null && s.A<prev.A) nonmonotone++;
                if(first && Tag(s.Wait)==4) mixedWait++;
            }
            if(s.B>s.A) {
                Range(s.A,s.B,q);
                Range(s.A+s.Later,s.B-s.Earlier,q+2);
                Range(s.A-s.Earlier,s.B+s.Later,q+4);
                if(s.B>points[0] && s.A<points[points.Length-1]) {
                    int low=Array.BinarySearch(points,s.A);
                    int i=low<0?Math.Max(0,(~low)-1):low;
                    for(;i<frames.Length && points[i]<s.B;i++) links[i,q].Touch(s);
                }
            }
            if(prev!=null && prev.Block==s.Block && prev.B>=0 && s.A<=180000 && s.Start>=prev.End) {
                double predicted=Delta(s.Start,prev.End)*1000.0/frequency[q];
                double change=Math.Abs((s.A-prev.B)-predicted);
                maxChange=Math.Max(maxChange,change);
                bool jump=change>1+s.Error+prev.Error;
                if(jump) jumps++;
                // A wait applies once, before the first list in a submission.
                // Never bridge a missing raw event or a retired ID reappearing.
                if(!jump && first) {
                    // Never charge the part before the submission's sampled
                    // clock to a fence wait that precedes this submission.
                    Range(prev.B,Math.Min(s.Sent,s.A),6+q*GapCount+6);
                    Range(Math.Max(prev.B,s.Sent),s.A,6+q*GapCount+Tag(s.Wait));
                } else if(!jump && prev.Id==s.Id) Range(prev.B,s.A,6+q*GapCount+5);
            }
            prev=s;
        }
    }
    static Totals[] Make(int count) {
        var values=new Totals[count];
        for(int i=0;i<count;i++) values[i]=new Totals();
        return values;
    }
    void Sweep() {
        foreach(double t in points) events.Add(new Edge(t,-1,0));
        for(int i=0;i<=18;i++) events.Add(new Edge(i*10000,-1,0));
        events.Sort(delegate(Edge a,Edge b) { return a.Time.CompareTo(b.Time); });
        int frame=-1;
        int[] live=new int[Tracks];
        double at=0;
        foreach(Edge e in events) {
            if(e.Time>at) {
                double ms=e.Time-at;
                while(frame+1<points.Length && points[frame+1]<=at) frame++;
                if(frame>=0 && frame<frames.Length) frames[frame].Accumulate(live,ms);
                slices[(int)(at/10000)].Accumulate(live,ms);
                total.Accumulate(live,ms);
                at=e.Time;
            }
            if(e.Type>=0) live[e.Type]+=e.Delta;
        }
        Check(Math.Abs(total.Wall-180000)<0.001,"Incomplete queue sweep");
    }
    void Reports() {
        bool capped=previousSequence>=1000000;
        string status=!available?"MissingOrInvalid":(inWindow[0]+inWindow[1]==0)?"NoCoverage":
            (breaks!=0 || capped || bracketWide>0 || nonmonotone>0 || jumps>0 || driverOutside>0)?"Partial":"Observed";
        using(var h=new Writer(this,"health",
            "Status,MainListRows,AsyncListRows,ZeroDurationRows,MaxBracketMs,BracketsOver1ms,ProjectedOverlaps,"+
            "ProjectedOrderChanges,ClockJumpCandidates,MaxCalibrationChangeMs,MixedWaitSubmissions,MainFrequency,AsyncFrequency,"+
            "FileLastSequence,FileDropped,FileSequenceGaps,FileDuplicateOrUnordered,FileMalformed,FileBackwards,"+
            "FileUncalibrated,PossibleRowLimit,FileDriverInBracket,FileDriverOutsideBracket,FileBracketFallback,FileMaxOutsideMs,BlockingProof,Scope")) {
            h.Put(status+","+inWindow[0]+","+inWindow[1]+","+empty+","+Number(maxBracket)+","+bracketWide+","+
                overlap+","+nonmonotone+","+jumps+","+Number(maxChange)+","+mixedWait+","+frequency[0]+","+frequency[1]+","+
                previousSequence+","+dropped+","+skipped+","+duplicates+","+malformed+","+backwards+","+
                uncalibrated+","+capped+","+driverInside+","+driverOutside+","+bracketOnly+","+Number(maxDriverOffset)+
                ",Unavailable,List envelopes in host time. Wait bits precede lists. Clock brackets are estimates");
        }
        if(inWindow[0]+inWindow[1]==0) return;
        var ranks=new List<int>();
        for(int i=0;i<frames.Length;i++) ranks.Add(i);
        ranks.Sort(delegate(int i,int j) {
            int d=(qpcs[j+1]-qpcs[j]).CompareTo(qpcs[i+1]-qpcs[i]);
            return d!=0?d:i.CompareTo(j);
        });
        var slow=new bool[frames.Length];
        var typical=new bool[frames.Length];
        int tail=(frames.Length+99)/100;
        for(int j=0;j<ranks.Count;j++) {
            slow[ranks[j]]=j<tail;
            typical[ranks[j]]=j>=ranks.Count/4 && j<ranks.Count-ranks.Count/4;
        }
        Totals all=new Totals(),late=new Totals(),worst=new Totals(),middle=new Totals();
        int lateCount=0,middleCount=0;
        using(var f=new Writer(this,"frames",
            "Ordinal,PreviousQPC,PresentQPC,Slowest1Pct,AtLeast100ms,MainLists,MainFirstSubmission,MainLastSubmission,"+
            "MainFirstRetiredEpoch,MainLastRetiredEpoch,AsyncLists,AsyncFirstSubmission,AsyncLastSubmission,"+
            "AsyncFirstRetiredEpoch,AsyncLastRetiredEpoch,"+TotalsHead)) {
            for(int j=0;j<frames.Length;j++) {
                double elapsed=(qpcs[j+1]-qpcs[j])*1000.0/rate;
                Check(Math.Abs(frames[j].Wall-elapsed)<0.001,"Frame coverage does not match QPC");
                all.Add(frames[j]);
                if(slow[j]) worst.Add(frames[j]);
                if(typical[j]) { middle.Add(frames[j]);middleCount++; }
                if(elapsed>=100) { late.Add(frames[j]);lateCount++; }
                f.Put((j+1)+","+qpcs[j]+","+qpcs[j+1]+","+slow[j]+","+(elapsed>=100)+","+
                    links[j,0].Values()+","+links[j,1].Values()+","+frames[j].Values());
            }
        }
        using(var w=new Writer(this,"windows","Group,StartSecond,Frames,"+TotalsHead)) {
            w.Put("EntireMarker,0,,"+total.Values());
            w.Put("AllPresentIntervals,,"+frames.Length+","+all.Values());
            w.Put("TypicalMiddle50Pct,,"+middleCount+","+middle.Values());
            w.Put("Slowest1Pct,,"+tail+","+worst.Values());
            w.Put("AtLeast100ms,,"+lateCount+","+late.Values());
            for(int k=0;k<18;k++) {
                Check(Math.Abs(slices[k].Wall-10000)<0.001,"Incomplete ten-second window");
                w.Put("TenSeconds,"+(k*10)+",,"+slices[k].Values());
            }
        }
    }
    void Analyze(string path) {
        Check(rate>0 && start>0 && qpcs.Length>1,"Missing clock");
        points=new double[qpcs.Length];
        for(int i=0;i<qpcs.Length;i++) {
            points[i]=(qpcs[i]-start)*1000.0/rate;
            Check(points[i]>=0 && points[i]<180000 && (i==0||points[i]>points[i-1]),"Invalid Present sequence");
        }
        frames=Make(qpcs.Length-1);
        slices=Make(18);
        links=new Links[frames.Length,2];
        for(int j=0;j<frames.Length;j++) for(int q=0;q<2;q++) links[j,q]=new Links();
        Read(path);
        Plan(0);Plan(1);Sweep();Reports();
    }
    public static void Build(string path,string dest,string segment,long start,long rate,long[] boundaries) {
        new Queue38 { dest=dest,id=segment,start=start,rate=rate,qpcs=boundaries }.Analyze(path);
    }
}
}
