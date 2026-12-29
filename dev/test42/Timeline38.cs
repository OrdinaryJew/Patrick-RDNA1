// Test 42. CPU, presentation and GPU lifetimes overlap. Native phase
// measurements describe timestamp windows and cannot be charged to a
// particular Present without submission IDs and calibrated frame fences.
using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test42 {
    public sealed class Timeline38 {
        static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
        const double NA=double.NaN;
        static bool Valid(double n) { return !Double.IsNaN(n) && !Double.IsInfinity(n); }
        static double Parse(string s) {
            double n;
            return Double.TryParse(s,NumberStyles.Float,Inv,out n) && Valid(n) ? n : NA;
        }
        static void Check(bool ok,string msg) { if(!ok) throw new InvalidDataException(msg); }
        static string Cell(object o) {
            if(o is double) {
                double n=(double)o;
                return Valid(n)? n.ToString("0.######",Inv):"";
            }
            string s=Convert.ToString(o,Inv) ?? "";
            if(s.Length>0 && "=+-@\t\r".IndexOf(s[0])>=0 && o is string) s="'"+s;
            if(s.IndexOfAny(new char[]{',','"','\r','\n'})>=0) return "\""+s.Replace("\"","\"\"")+"\"";
            return s;
        }
        // Streaming line-oriented CSV for the runtime and PresentMon formats.
        // Retain quoted commas in phase names. Reject incomplete records.
        static string[] Fields(string line) {
            Check(line!=null && line.Length<1048576,"Invalid CSV line");
            if(line.IndexOf('"')<0) return line.Split(',');
            var a=new List<string>();
            int i=0;
            for(;;) {
                if(i<line.Length && line[i]=='"') {
                    i++;
                    int from=i, to;
                    StringBuilder b=null;
                    for(;;) {
                        to=line.IndexOf('"',i);
                        Check(to>=0,"Truncated quoted field");
                        i=to+1;
                        if(i==line.Length || line[i]!='"') break;
                        if(b==null) b=new StringBuilder();
                        b.Append(line,from,i-from);
                        from=++i;
                    }
                    a.Add(b==null?line.Substring(from,to-from):b.Append(line,from,to-from).ToString());
                } else {
                    int to=line.IndexOf(',',i);
                    if(to<0) to=line.Length;
                    a.Add(line.Substring(i,to-i));
                    i=to;
                }
                if(i==line.Length) return a.ToArray();
                Check(line[i++]==',',"Invalid CSV quoting");
            }
        }
        sealed class Row {
            readonly Dictionary<string,int> columns;
            readonly string[] fields;
            public Row(Dictionary<string,int> c,string[] f) { columns=c; fields=f; }
            public string S(string k) { int i; return columns.TryGetValue(k,out i)?fields[i]:""; }
            public double N(string k) { return Parse(S(k)); }
            public int I(string k) {
                int n;
                Check(Int32.TryParse(S(k),NumberStyles.None,Inv,out n),"Missing integer "+k);
                return n;
            }
            public long L(string k) {
                long n;
                Check(Int64.TryParse(S(k),NumberStyles.None,Inv,out n),"Missing timestamp "+k);
                return n;
            }
        }
        static IEnumerable<Row> Read(string path) {
            if(!File.Exists(path)) yield break;
            using(var f=new StreamReader(path)) {
                if(f.EndOfStream) yield break;
                var h=Fields(f.ReadLine());
                var c=new Dictionary<string,int>(StringComparer.Ordinal);
                for(int i=0;i<h.Length;i++) c.Add(h[i],i);
                string s;
                while((s=f.ReadLine())!=null) {
                    if(s.Length==0) continue;
                    var a=Fields(s);
                    Check(a.Length==h.Length,"Incomplete "+Path.GetFileName(path));
                    yield return new Row(c,a);
                }
            }
        }
        sealed class Table : IDisposable {
            readonly StreamWriter file;
            readonly int fields;
            readonly string prefix;
            public Table(Timeline38 t,string name,string columns) {
                string path=Path.Combine(t.dest,"test42-"+name+".csv");
                bool add=File.Exists(path);
                file=new StreamWriter(path,true,new UTF8Encoding(true));
                if(!add) file.WriteLine("Segment,"+columns);
                prefix=t.id+",";
                fields=columns.Split(',').Length;
            }
            public void Add(params object[] values) {
                Check(values.Length==fields,"Invalid report width");
                file.Write(prefix);
                for(int i=0;i<fields;i++) {
                    if(i>0) file.Write(',');
                    file.Write(Cell(values[i]));
                }
                file.WriteLine();
            }
            public void Dispose() { file.Dispose(); }
        }
        string root,folder,id,dest;
        double utc;
        long qpc,hz;
        int expected;
        bool diagnostic;
        readonly List<Frame> frames=new List<Frame>();
        readonly List<Window> wins=new List<Window>();
        readonly Dictionary<string,Program> programs=new Dictionary<string,Program>();
        readonly Dictionary<string,DrawBudget> drawGroups=new Dictionary<string,DrawBudget>();
        readonly Dictionary<string,Charge> charges=new Dictionary<string,Charge>();
        int timed, missingGpu, missingCpu, aligned, gapWindows;
        double mainMs,asyncMs,computeMs,asyncComputeMs,coverage=NA,drift=NA,maxError,unmappedCompute;
        Row censusHealth;
        static double Sum(IEnumerable<double> x) { return x.Where(Valid).Sum(); }
        static double Avg(IEnumerable<double> x) { return x.Where(Valid).DefaultIfEmpty(NA).Average(); }
        static double Quant(double[] sorted,double p) {
            return sorted.Length==0 ? NA:sorted[(int)Math.Ceiling(p*sorted.Length)-1];
        }
        sealed class Frame {
            public long Tick,PriorTick;
            public string Key;
            public double Time,Start,App,Api,GPULo,GPUHi,Busy,Wait,Display,DisplayGap,Duration,ReportedMs;
            public double AppOnly,ApiOnly,GpuOnly,AppGpu,ApiGpu,Unassigned;
            public double Prep=NA,SubmitWait=NA,Upload=NA,Pso=NA,Placed=NA,Mesh=NA;
            public string Native="Missing",Cue="Unresolved";
            public bool Slow;
            public int Window=-1;
            public string Ordinal="";
        }
        // Union reconstructed GPU lifetime envelopes across Presents. A
        // lifetime includes GPU waits. Its interior is not an occupancy trace.
        sealed class Band {
            public double Lo,Hi;
            public Band(double l,double h) { Lo=l;Hi=h; }
        }
        static double Length(double l,double h) { return Math.Max(0,h-l); }
        static double Span(double a,double b,double l,double h) {
            return Length(Math.Max(a,l),Math.Min(b,h));
        }
        // Pacing belongs to a whole frame by its end QPC. Time coverage
        // instead splits frames at the exact boundaries of the 18 slices.
        sealed class Slice {
            public double Covered,App,Api,Gpu,Both,Neither;
            public void Add(double lo,double hi,double appStart,double apiEnd,List<Band> intervals,int first) {
                double api=Span(lo,hi,lo,apiEnd), app=Span(lo,hi,appStart,hi), gpu=0,both=0;
                for(int j=first;j<intervals.Count && intervals[j].Lo<hi;j++) {
                    var g=intervals[j];
                    gpu+=Span(lo,hi,g.Lo,g.Hi);
                    both+=Span(Math.Max(lo,appStart),hi,g.Lo,g.Hi)+Span(lo,Math.Min(apiEnd,hi),g.Lo,g.Hi);
                }
                double missing=(hi-lo)-(api+app+gpu-both);
                Check(missing>=-0.001,"Double charge in ten-second partition");
                Covered+=hi-lo;App+=app;Api+=api;Gpu+=gpu;Both+=both;Neither+=Math.Max(0,missing);
            }
        }
        readonly Slice[] slices=Enumerable.Range(0,18).Select(i=>new Slice()).ToArray();
        void Present() {
            var all=new List<Frame>();
            string key=null;
            foreach(var r in Read(Path.Combine(root,"continuous.csv"))) {
                long tick=r.L("TimeInQPC");
                double time=(tick-qpc)*1000.0/hz;
                if(time< -5000 || time>=185000) continue;
                var f=new Frame { Tick=tick,Time=time,Key=r.S("ProcessID")+"/"+r.S("SwapChainAddress"),
                    Api=r.N("MsInPresentAPI"),Busy=r.N("MsGPUBusy"),Wait=r.N("MsGPUWait"),
                    Display=r.N("MsUntilDisplayed"),DisplayGap=r.N("MsBetweenDisplayChange"),
                    ReportedMs=r.N("MsBetweenPresents"),App=NA,GPULo=NA,GPUHi=NA };
                if(time>=0 && time<180000) {
                    if(key==null) key=f.Key;
                    Check(key==f.Key,"Multiple presentation streams");
                }
                long app;
                if(Int64.TryParse(r.S("CPUStartQPC"),NumberStyles.None,Inv,out app)) {
                    double appTime=(app-qpc)*1000.0/hz;
                    double busy=r.N("MsCPUBusy");
                    if(busy>=0 && appTime<=time && Math.Abs(time-appTime-busy)<=0.05) {
                        f.App=appTime;
                        double gpu=r.N("MsGPUTime"), latency=r.N("MsGPULatency"), until=r.N("MsRenderPresentLatency");
                        // Require agreement between independent start/end
                        // representations before reporting any overlap.
                        double lo=appTime+latency,hi=time+until;
                        if(gpu>=0 && latency>=0 && until>=0 && hi>=lo &&
                            Math.Abs(hi-lo-gpu)<=0.05 && f.Busy>=0 && f.Wait>=0 &&
                            Math.Abs(f.Busy+f.Wait-gpu)<=0.05) {
                            f.GPULo=lo; f.GPUHi=hi;
                        }
                    }
                }
                all.Add(f);
            }
            var selected=all.Where(x=>x.Key==key && x.Time>=0 && x.Time<180000).ToArray();
            Check(expected>0 && selected.Length==expected+1,"Present count disagrees with capture receipt");
            var intervals=new List<Band>();
            foreach(var f in all.Where(x=>x.Key==key && Valid(x.GPULo)).OrderBy(x=>x.GPULo)) {
                int last=intervals.Count-1;
                if(last<0 || intervals[last].Hi<f.GPULo) intervals.Add(new Band(f.GPULo,f.GPUHi));
                else intervals[last].Hi=Math.Max(intervals[last].Hi,f.GPUHi);
            }
            int band=0;
            for(int i=1;i<selected.Length;i++) {
                Frame f=selected[i],prev=selected[i-1];
                f.Start=prev.Time;
                f.PriorTick=prev.Tick;
                f.Duration=(f.Tick-f.PriorTick)*1000.0/hz;
                Check(f.Tick>prev.Tick && Math.Abs(f.Duration-f.ReportedMs)<=0.05,
                    "Missing, duplicate or misaligned Present");
                double a=f.Time,b=f.Time,l=f.Start,h=f.Start;
                if(Valid(f.App) && f.App>=f.Start-0.05) a=Math.Max(l,f.App);
                else missingCpu++;
                if(prev.Api>=0 && prev.Api<=f.Duration+0.05 && l+prev.Api<=a+0.05)
                    h=Math.Min(a,l+prev.Api);
                else missingCpu++;
                if(!Valid(f.GPULo)) missingGpu++;
                while(band<intervals.Count && intervals[band].Hi<=l) band++;
                for(int s=(int)(l/10000);s<18 && s*10000<b;s++)
                    slices[s].Add(Math.Max(l,s*10000),Math.Min(b,(s+1)*10000),a,h,intervals,band);
                double gpu=0;
                for(int j=band;j<intervals.Count && intervals[j].Lo<b;j++) {
                    Band g=intervals[j];
                    gpu+=Span(l,b,g.Lo,g.Hi);
                    f.AppGpu+=Span(a,b,g.Lo,g.Hi);
                    f.ApiGpu+=Span(l,h,g.Lo,g.Hi);
                }
                f.AppOnly=Math.Max(0,b-a-f.AppGpu);
                f.ApiOnly=Math.Max(0,h-l-f.ApiGpu);
                f.GpuOnly=Math.Max(0,gpu-f.AppGpu-f.ApiGpu);
                double assigned=f.AppOnly+f.ApiOnly+f.GpuOnly+f.ApiGpu+f.AppGpu;
                f.Unassigned=Math.Max(0,f.Duration-assigned);
                Check(Math.Abs(assigned+f.Unassigned-f.Duration)<0.001,"Overlapping time charged twice");
                frames.Add(f);
            }
            Same(slices.Sum(x=>x.Covered),frames.Sum(x=>x.Duration),"ten-second coverage");
            Same(slices.Sum(x=>x.Neither),frames.Sum(x=>x.Unassigned),"unassigned time");
            foreach(Frame f in frames.OrderByDescending(x=>x.Duration).Take((expected+99)/100)) f.Slow=true;
            int index=0;
            foreach(Row r in Read(Path.Combine(folder,"pacing.csv"))) {
                if(index>=frames.Count) break;
                Frame f=frames[index++];
                if(!(Math.Abs(r.N("OffsetMs")-f.Time)<0.05 &&
                     Math.Abs(r.N("MsBetweenPresents")-f.Duration)<0.05)) continue;
                f.Ordinal=r.S("PresentOrdinal");
                f.Native=r.S("NativeMatch");
                if(f.Native!="Aligned") continue;
                aligned++;
                f.Prep=r.N("submission_prepare_us")/1000;
                f.SubmitWait=r.N("submission_wait_us")/1000;
                f.Upload=r.N("prep_upload_us_delta")/1000;
                f.Pso=r.N("pso_build_us_delta")/1000;
                f.Placed=r.N("hybrid_bytes_delta")/1048576;
                f.Mesh=r.N("mesh16_prep_records_delta");
            }
            foreach(Frame f in frames) {
                if(!Valid(f.GPUHi)) f.Cue="Missing GPU interval";
                else if(f.SubmitWait>=5) f.Cue="Submission wait observed";
                else if(f.Pso>=5) f.Cue="Pipeline build observed";
                else if(f.Upload>=5) f.Cue="Upload preparation observed";
                else if(f.Wait>=5) f.Cue="GPU wait observed";
                else if(f.ApiGpu>=f.Duration*.75) f.Cue="Present overlaps GPU lifetime";
                else if(f.AppOnly>=f.Duration*.25) f.Cue="Application interval outside observed GPU";
                else if(f.Unassigned>1) f.Cue="Unassigned interval";
            }
        }

        sealed class Window {
            public double Lo,Hi,ExpectedMain,ExpectedAsync,ExpectedCompute;
            public long Stamp=-1;
            public int Count;
            public double Main,Async,Gap,CopyWait,Timestamp,InventoryMain,InventoryAsync;
            public double PresentMean=NA,MeshMean=NA;
            public int Context,Slow,Over;
            public Frame[] Near;
            public readonly HashSet<string> Seen=new HashSet<string>(StringComparer.Ordinal);
            public readonly Dictionary<string,double> Buckets=new Dictionary<string,double>();
            public void Charge(string k,double ms) {
                double v;
                Buckets.TryGetValue(k,out v);
                Buckets[k]=v+ms;
            }
            public double Amount(string k) { double v; Buckets.TryGetValue(k,out v);return v; }
        }
        sealed class Charge {
            public string Queue,Name,Role;
            public double Time,Calls,Longest;
        }
        sealed class Program {
            public string Queue,Name;
            public double[] Times,Calls,Peak;
            public bool[] Present;
            public double Time,Stretches,Longest,DirectTime,IndirectTime,GenericTime;
            public double Direct,Indirect,Unknown,Groups,Zero;
            public int Parts;
            public bool HasTiming,HasCensus;
            public Row Evidence;
            public double BindingSamples,Resolved,OverlapReads,MeshInputs,Arguments,Overwrites,OtherQueue,EpochLinks;
            public double StableSamples,ChangingSamples,ScreenWrites,Incoming;
            public bool HasDetails,HasEdges;
            public string DominantMiss="";
            public readonly Dictionary<string,double> Misses=new Dictionary<string,double>();
            public string StaticScope() {
                if(MeshInputs>0) return "Possible mesh consumer";
                if(Arguments>0) return "Indirect control data";
                if(ScreenWrites>0) return "Full-size image observed";
                if(HasEdges) return "No mesh link in sampled consumers";
                return "Unobserved";
            }
            public string Trial() {
                if(!HasTiming) return "First associate the command with a timed GPU program";
                if(MeshInputs>0) return "Isolate repeated geometry on the same view and verify ranges then compare early replay on and off";
                if(Arguments>0) return "Track exact argument offsets through culling. Compare a zero-work gate against unchanged indirect submission";
                if(Overwrites>0) return "Check for intervening reads and side effects before testing removal of one overwritten output";
                if(ScreenWrites>0) return "Compare a full-rate tiled implementation on the same frame with pixel and temporal checks";
                if(ChangingSamples>0) return "Retain dynamic inputs. Compare alternate group shapes on identical work with output checks";
                if(StableSamples>0) return "Validate complete inputs and resource versions before trialing a single materialized output";
                return "Identify the read and write footprint before attempting reuse";
            }
            public readonly HashSet<string> Shapes=new HashSet<string>();
        }
        Program Get(string queue,string program) {
            string k=queue+"/"+program;
            Program p;
            if(!programs.TryGetValue(k,out p)) {
                p=new Program { Queue=queue,Name=program,Times=new double[wins.Count],
                    Calls=new double[wins.Count],Peak=new double[wins.Count],Present=new bool[wins.Count] };
                programs.Add(k,p);
            }
            return p;
        }
        static readonly Regex Compute=new Regex(@"^compute ([a-fA-F0-9]{16})(?: (.*))?$",RegexOptions.CultureInvariant);
        static string Classify(string n) {
            if(n.StartsWith("between lists:",StringComparison.Ordinal)) return "Gap detail";
            if(n=="between lists") return "Between lists";
            if(n.StartsWith("compute ",StringComparison.Ordinal)) return "Compute";
            if(n=="mesh emulation compute" || n.StartsWith("mesh compute:",StringComparison.Ordinal)) return "Mesh compute";
            if(n=="mesh emulation raster" || n.StartsWith("mesh raster:",StringComparison.Ordinal) || n=="mesh corner27 raster") return "Mesh raster";
            if(n=="mesh emulation compact") return "Mesh compact";
            if(n=="mesh emulation prepare") return "Mesh prepare";
            if(n=="draws" || n.StartsWith("draws:",StringComparison.Ordinal)) return "Draws";
            if(n.StartsWith("layer: ambient ",StringComparison.Ordinal)) return "Ambient";
            if(n.StartsWith("layer: ",StringComparison.Ordinal) || n.StartsWith("list start,",StringComparison.Ordinal)
               || n=="after tracked compute") return n;
            return "Unclassified";
        }
        // A label identifies an entire timed batch. In particular "draws:
        // vertex ... + pixel ..." is one interval, not two shader timings.
        // Group ordinary pipelines by their pixel program. Keep emulated
        // mesh work separate by stage and pair, including mesh-only labels.
        sealed class DrawBudget {
            public string Queue,Parent,Mesh,Pixel;
            public double[] Times;
            public double Total,Longest,Calls;
            public int Windows,Last=-1;
            public readonly HashSet<string> Labels=new HashSet<string>(StringComparer.Ordinal);
        }
        static readonly Regex DrawPixel=new Regex(
            @"^draws: (?:(?:vertex [a-fA-F0-9]{16}|[^+\[\]]+ \[vertex [a-fA-F0-9]{16}\]) \+ )?"+
            @"(?:pixel (?<p>[a-fA-F0-9]{16})|[^+\[\]]+ \[pixel (?<p>[a-fA-F0-9]{16})\])$",
            RegexOptions.CultureInvariant);
        static readonly Regex DrawMesh=new Regex(
            @"^mesh (?:compute|raster): \[mesh (?<m>[a-fA-F0-9]{16})(?:, pixel (?<p>[a-fA-F0-9]{16}))?\]$",
            RegexOptions.CultureInvariant);
        static string StageHash(Match m,string name) {
            if(!m.Success) return "Unresolved";
            string value=m.Groups[name].Value;
            return value.Length==16 && value!="0000000000000000"?value.ToLowerInvariant():"Unresolved";
        }
        void AddDrawBudget(int index,string queue,string parent,string label,double ms,double calls,double peak) {
            bool ordinary=parent=="Draws";
            Match m=(ordinary?DrawPixel:DrawMesh).Match(label);
            string pixel=StageHash(m,"p"),mesh=ordinary?"":StageHash(m,"m");
            string key=queue+"/"+parent+"/"+mesh+"/"+pixel;
            DrawBudget d;
            if(!drawGroups.TryGetValue(key,out d)) {
                Check(drawGroups.Count<16384,"Too many draw groups");
                d=new DrawBudget { Queue=queue,Parent=parent,Pixel=pixel,Mesh=mesh,Times=new double[wins.Count] };
                drawGroups.Add(key,d);
            }
            d.Labels.Add(label);
            d.Times[index]+=ms;
            d.Total+=ms*wins[index].Count;
            d.Calls+=calls*wins[index].Count;
            d.Longest=Math.Max(d.Longest,peak);
            if(d.Last!=index) { d.Last=index; d.Windows++; }
        }
        void CheckDrawBudget() {
            foreach(string q in new[]{"Main","Async"}) {
                foreach(string parent in new[]{"Draws","Mesh compute","Mesh raster"}) {
                    var groups=drawGroups.Values.Where(d=>d.Queue==q && d.Parent==parent).ToArray();
                    for(int i=0;i<wins.Count;i++) {
                        Same(groups.Sum(d=>d.Times[i]),wins[i].Amount(q+"/"+parent),"draw attribution "+q+"/"+parent);
                    }
                }
            }
        }
        void WriteDrawBudget() {
            if(drawGroups.Count==0) return;
            // Same ranking for all stages and queues. An inactive program
            // contributes zero in a valid window. Missing clock alignment
            // or no separation between the two groups leaves contrasts blank.
            var ranked=Enumerable.Range(0,wins.Count)
                .Where(i=>wins[i].Context>0 && Valid(wins[i].PresentMean))
                .OrderBy(i=>wins[i].PresentMean).ToArray();
            int n=ranked.Length<2?0:Math.Max(1,ranked.Length/3);
            if(n>0 && wins[ranked[n-1]].PresentMean>=wins[ranked[ranked.Length-n]].PresentMean) n=0;
            var fast=ranked.Take(n).ToArray();
            var slow=ranked.Skip(ranked.Length-n).ToArray();
            int fastFrames=fast.Sum(i=>wins[i].Count),slowFrames=slow.Sum(i=>wins[i].Count);
            using(var t=new Table(this,"draw-budget",
                "Queue,Parent,Mesh,Pixel,DistinctLabels,Attribution,TimedFrames,TotalMs,MsPerTimedFrame,"+
                "ActiveWindows,Windows,StretchesPerFrame,LongestStretchMs,PeakWindowMsPerFrame,"+
                "RankedWindows,WindowsPerGroup,FastFrames,SlowFrames,FastMs,SlowMs,SlowMinusFastMs,Scope")) {
                foreach(var d in drawGroups.Values.OrderBy(x=>x.Queue).ThenBy(x=>x.Parent)
                    .ThenByDescending(x=>x.Total).ThenBy(x=>x.Mesh).ThenBy(x=>x.Pixel)) {
                    double f=fastFrames>0?fast.Sum(i=>d.Times[i]*wins[i].Count)/fastFrames:NA;
                    double s=slowFrames>0?slow.Sum(i=>d.Times[i]*wins[i].Count)/slowFrames:NA;
                    string scope=d.Labels.Count>1?"Mixed batches":"Whole batch";
                    if(d.Pixel=="Unresolved" || d.Mesh=="Unresolved") scope+=" with incomplete stage identity";
                    t.Add(d.Queue,d.Parent,d.Mesh,d.Pixel,d.Labels.Count,scope,timed,d.Total,d.Total/timed,
                        d.Windows,wins.Count,d.Calls/timed,d.Longest,d.Times.Max(),ranked.Length,n,fastFrames,slowFrames,f,s,s-f,
                        "Already in parent GPU time. Weighted by timed frames. Windows ranked by mean aligned Present interval. No isolated shader cost.");
                }
            }
        }
        void AddPhase(int index,Row r,long stamp) {
            Window w=wins[index];
            string raw=r.S("phase");
            double ms=r.N("ms_per_frame"),stretches=r.N("stretches_per_frame"),peak=r.N("longest_ms");
            Check(r.I("frames")==w.Count && (w.Stamp<0 || w.Stamp==stamp),"Native counter window mismatch");
            Check(ms>=0 && stretches>=0 && peak>=0 && raw.Length>0 && raw.Length<2048 && w.Seen.Add(raw),
                  "Duplicate or invalid GPU phase");
            w.Stamp=stamp;
            const string suffix=" (compute queue)";
            bool asyncQueue=raw.EndsWith(suffix,StringComparison.Ordinal);
            string label=asyncQueue?raw.Substring(0,raw.Length-suffix.Length):raw;
            string queue=asyncQueue?"Async":"Main";
            string bucket=Classify(label);
            bool nested=bucket=="Gap detail";
            // Preserve each detail as a nonadditive breakdown of the parent.
            if(nested && !asyncQueue) {
                if(label=="between lists: a submission sent and not begun, behind a wait for the copy queue")
                    w.CopyWait+=ms;
                if(label.StartsWith("between lists: the lists' read-backs",StringComparison.Ordinal))
                    w.Timestamp+=ms;
            }
            if(!nested) {
                if(asyncQueue) w.Async+=ms;
                else {
                    w.Main+=ms;
                    if(bucket=="Between lists") w.Gap+=ms;
                }
                w.Charge(queue+"/"+bucket,ms);
            }
            string name=(nested || bucket=="Unclassified")?label:bucket;
            string scope=nested?"Nested":asyncQueue?"Parallel":"Main";
            string key=queue+"/"+scope+"/"+name;
            Charge c;
            if(!charges.TryGetValue(key,out c)) {
                c=new Charge { Queue=queue,Role=scope,Name=name };
                charges.Add(key,c);
            }
            c.Time+=ms*w.Count;
            c.Longest=Math.Max(c.Longest,peak);
            c.Calls+=stretches*w.Count;
            if(bucket=="Draws" || bucket=="Mesh compute" || bucket=="Mesh raster")
                AddDrawBudget(index,queue,bucket,label,ms,stretches,peak);
            if(bucket!="Compute") return;
            var m=Compute.Match(label);
            string shader=m.Success?m.Groups[1].Value.ToLowerInvariant():"Unresolved";
            var p=Get(queue,shader);
            if(!m.Success) unmappedCompute+=ms*w.Count;
            p.HasTiming=true; p.Time+=ms*w.Count;
            p.Stretches+=stretches*w.Count;
            p.Longest=Math.Max(p.Longest,peak);
            p.Times[index]+=ms;
            p.Present[index]=true;
            p.Calls[index]+=stretches;
            p.Peak[index]=Math.Max(p.Peak[index],peak);
            string hint=m.Success?m.Groups[2].Value:"";
            if(hint.Length>0) p.Shapes.Add(hint);
            if(hint.StartsWith("direct ",StringComparison.Ordinal)) p.DirectTime+=ms*w.Count;
            else if(hint.StartsWith("indirect ",StringComparison.Ordinal)) p.IndirectTime+=ms*w.Count;
            else p.GenericTime+=ms*w.Count;
            if(asyncQueue) w.InventoryAsync+=ms;
            else w.InventoryMain+=ms;
        }
        static void Same(double actual,double expected,string label) {
            Check(Math.Abs(actual-expected)<0.001,"Timing reconciliation failed for "+label);
        }
        void Native() {
            var receipt=Read(Path.Combine(folder,"gpu-summary.csv")).Single();
            Check(receipt.S("TimingStatus")=="OK" && receipt.I("LostMarks")==0,"GPU timestamp markers incomplete");
            coverage=receipt.N("CoveragePct");
            Check(coverage>=90 && coverage<=105,"GPU coverage outside trusted range");
            var counts=Read(Path.Combine(folder,"workload-summary.csv")).FirstOrDefault();
            if(counts!=null) drift=counts.N("ClockDriftMs");
            foreach(Row r in Read(Path.Combine(folder,"gpu-windows.csv"))) {
                var w=new Window { Lo=r.N("Start")-utc,Hi=r.N("End")-utc,Count=r.I("Frames"),
                    ExpectedMain=r.N("Main"),ExpectedAsync=r.N("Async"),ExpectedCompute=r.N("Compute") };
                Check(w.Lo>=-1 && w.Hi<=180001 && w.Hi>w.Lo && w.Count>0 && w.Count<=100000 &&
                    wins.Count<256 && (wins.Count==0 || w.Lo>=wins[wins.Count-1].Hi-0.02),
                    "Invalid or overlapping timestamp windows");
                if(wins.Count>0 && w.Lo>wins[wins.Count-1].Hi+1) gapWindows++;
                wins.Add(w);
                timed+=w.Count;
            }
            Check(timed>0 && timed==receipt.I("Frames") && wins.Count==receipt.I("Windows"),"GPU coverage mismatch");
            // Native coverage is based on runtime presents. A boundary can
            // legitimately differ from the retained PresentMon intervals.
            double nativePresents=Number(counts,"NativePresents");
            if(nativePresents>0) Check(Math.Abs(100.0*timed/nativePresents-coverage)<=0.01,
                                      "GPU frame count disagrees with native coverage");
            Row first=Read(Path.Combine(root,"native.csv")).First();
            double origin=first.N("utc_ms")-first.N("elapsed_us")/1000.0;
            int index=0;
            long prev=-1;
            foreach(Row r in Read(Path.Combine(root,"native.phases.csv"))) {
                long stamp=r.L("elapsed_us");
                Check(stamp>=prev,"Unordered phase stream");
                prev=stamp;
                double when=origin+stamp/1000.0-utc;
                while(index<wins.Count && when>=wins[index].Hi+0.1) index++;
                if(index==wins.Count) break;
                if(Math.Abs(when-wins[index].Hi)>=0.1) {
                    Check(when<wins[0].Lo+0.1 || (index>0 && when<=wins[index].Lo+0.1),
                          "Unexpected timestamp inside GPU window");
                    continue;
                }
                AddPhase(index,r,stamp);
            }
            for(int j=0;j<wins.Count;j++) {
                Window w=wins[j];
                Check(w.Stamp>=0,"Missing native phase window");
                Same(w.Main,w.ExpectedMain,"main");
                Same(w.Async,w.ExpectedAsync,"async");
                Same(w.InventoryMain,w.ExpectedCompute,"main compute");
                Same(w.InventoryAsync,w.Amount("Async/Compute"),"async compute");
                Same(w.Buckets.Where(x=>x.Key.StartsWith("Main/",StringComparison.Ordinal)).Sum(x=>x.Value),w.Main,"classified main");
                Check(w.CopyWait<=w.Gap+0.001 && w.Timestamp<=w.Gap+0.001,"Nested wait exceeds its parent");
                maxError=Math.Max(maxError,Math.Abs(w.Main-w.ExpectedMain));
                mainMs+=w.Main*w.Count; asyncMs+=w.Async*w.Count;
                computeMs+=w.InventoryMain*w.Count; asyncComputeMs+=w.InventoryAsync*w.Count;
                // Assign context only to full Present intervals. Never smear
                // the GPU window mean across rows as per-frame GPU timings.
                if(!Valid(drift) || Math.Abs(drift)>5) continue;
                w.Near=frames.Where(f=>f.Start>=w.Lo && f.Time<=w.Hi).ToArray();
                foreach(Frame f in w.Near) f.Window=j;
                w.Context=w.Near.Length;
                w.PresentMean=Avg(w.Near.Select(x=>x.Duration));
                w.MeshMean=Avg(w.Near.Select(x=>x.Mesh));
                w.Slow=w.Near.Count(x=>x.Slow);
                w.Over=w.Near.Count(x=>x.Duration>=100);
            }
            CheckDrawBudget();
            Same(mainMs/timed,receipt.N("MainMs"),"summary main");
            Same(asyncMs/timed,receipt.N("AsyncMs"),"summary async");
            Same(computeMs/timed,receipt.N("ComputeMs"),"summary compute");
            Same(programs.Values.Where(p=>p.Queue=="Main").Sum(p=>p.Time)/timed,computeMs/timed,"program timing");
            Same(charges.Values.Where(c=>c.Role=="Main").Sum(c=>c.Time)/timed,mainMs/timed,"exclusive phases");
            censusHealth=Read(Path.Combine(root,"test42-census-health.csv")).Where(x=>x.S("Segment")==id).SingleOrDefault();
            foreach(Row r in Read(Path.Combine(root,"test42-census.csv"))) {
                if(r.S("Segment")!=id) continue;
                string program=r.S("Program"),q=r.S("Queue"),k=r.S("Kind");
                if(!Regex.IsMatch(program,"^[a-f0-9]{16}$") || (q!="Main" && q!="Async") ||
                   (k!="Direct" && k!="Indirect")) continue;
                double calls=r.N("Calls"),groups=r.N("TotalGroups"),zero=r.N("ZeroCalls"),unknown=r.N("UnknownCalls");
                bool overflow=r.S("Overflow").Equals("True",StringComparison.OrdinalIgnoreCase);
                if(!(calls>=0 && (overflow || groups>=0) && zero>=0 && unknown>=0 && zero+unknown<=calls)) continue;
                Program p=Get(q,program);
                p.HasCensus=true;
                if(k=="Direct") p.Direct+=calls; else p.Indirect+=calls;
                p.Zero+=zero; p.Unknown+=unknown; p.Groups+=overflow?NA:groups; p.Parts++;
            }
            foreach(Row r in Read(Path.Combine(root,"test42-compute.csv"))) {
                if(r.S("Segment")!=id || !Regex.IsMatch(r.S("Program"),"^[a-f0-9]{16}$")) continue;
                // The earlier binding survey did not establish a queue identity.
                // Preserve hints only for main programs with no ambiguous alias.
                Program p;
                if(programs.TryGetValue("Main/"+r.S("Program"),out p) && !programs.ContainsKey("Async/"+p.Name))
                    p.Evidence=r;
            }
            Context38();
        }

        // These are sampled evidence, never additional GPU time. Join by
        // queue AND program AND capture. Missing data stays unavailable.
        void Context38() {
            foreach(Row r in Read(Path.Combine(root,"test42-compute-bindings.csv"))) {
                Program p;
                if(r.S("Segment")!=id || !programs.TryGetValue(r.S("Queue")+"/"+r.S("Program"),out p)) continue;
                if(r.S("Kind")!="Direct" && r.S("Kind")!="Indirect") continue;
                double n=r.N("Samples"),same=r.N("SameSample"),changed=r.N("ChangedSample");
                if(!(n>0 && same>=0 && changed>=0 && same+changed<=n)) continue;
                p.HasDetails=true; p.BindingSamples+=n;
                p.StableSamples+=same; p.ChangingSamples+=changed;
                string status=r.S("Status");
                if(status=="Buffer" || status=="Image" || status=="Bound") p.Resolved+=n;
                else {
                    if(!Regex.IsMatch(status,"^[a-zA-Z0-9_]{1,64}$")) status="Unclassified";
                    double v;
                    p.Misses.TryGetValue(status,out v); p.Misses[status]=v+n;
                    if(p.DominantMiss=="" || p.Misses[p.DominantMiss]<v+n) p.DominantMiss=status;
                }
                if(status=="Image" && r.S("Write")=="1" && r.N("Width")==1920 && r.N("Height")==1080)
                    p.ScreenWrites+=n;
            }
            foreach(Row r in Read(Path.Combine(root,"test42-dependencies.csv"))) {
                if(r.S("Segment")!=id || r.S("Role")=="Survey" || !(r.N("Hits")>0)) continue;
                string role=r.S("Role"),kind=r.S("ReaderKind"),writer=r.S("WriterKind");
                if(role!="Read" && role!="Counter" && role!="Arguments" && role!="Overwrite") continue;
                Program p;
                double n=r.N("Hits");
                if(role!="Overwrite" && (kind=="Direct" || kind=="Indirect") &&
                    programs.TryGetValue(r.S("ReaderQueue")+"/"+r.S("Reader"),out p)) {
                    p.HasEdges=true; p.Incoming+=n;
                }
                if((writer!="Direct" && writer!="Indirect") ||
                    !programs.TryGetValue(r.S("WriterQueue")+"/"+r.S("Writer"),out p)) continue;
                p.HasEdges=true;
                if(role=="Overwrite") {p.Overwrites+=n;continue;}
                p.OverlapReads+=n;
                if(kind=="Mesh" || kind=="MeshArgs") p.MeshInputs+=n;
                if(role=="Counter" || role=="Arguments") p.Arguments+=n;
                if(r.S("Scope")=="OtherQueue") p.OtherQueue+=n;
                if(r.S("CrossEpoch")=="1") p.EpochLinks+=n;
            }
        }

        static string Value(Row r,string k) { return r==null?"":r.S(k); }
        static double Number(Row r,string k) { return r==null?NA:r.N(k); }
        static Dictionary<int,Row> Windows(string path) {
            var result=new Dictionary<int,Row>();
            foreach(Row r in Read(path)) {
                int at;
                if(Int32.TryParse(r.S("StartSecond"),out at) && at>=0 && at<180 && at%10==0) {
                    if(result.ContainsKey(at)) result[at]=null; else result.Add(at,r);
                }
            }
            return result;
        }
        static Row At(Dictionary<int,Row> rows,int s) { Row r; rows.TryGetValue(s,out r);return r; }
        void WriteFrames(bool nativeOk) {
            using(var t=new Table(this,"timeline",
                "Ordinal,PresentOrdinal,PreviousQPC,PresentQPC,OffsetMs,FrameMs,DisplayIntervalMs,UntilDisplayedMs,Slowest1Pct,AtLeast100ms,"+
                "PriorApiOnlyMs,AppOnlyMs,GpuLifetimeOnlyMs,PriorApiWithGpuMs,AppWithGpuMs,UnassignedMs,"+
                "CpuStartOffsetMs,GpuStartOffsetMs,GpuEndOffsetMs,GpuBusyMs,GpuWaitMs,NativeAlignment,SubmissionPrepMs,"+
                "SubmissionWaitMs,UploadPrepMs,PipelineBuildMs,AllocatedMiB,MeshPrepRecords,NativeWindowContext,Cue,BlockingDependency,"+
                "GpuLifetimeValid,PresentStream,UnverifiedCriticalPathMs")) {
                for(int i=0;i<frames.Count;i++) {
                    Frame f=frames[i];
                    t.Add(i+1,f.Ordinal,f.PriorTick,f.Tick,f.Time,f.Duration,
                        f.DisplayGap,f.Display,f.Slow,f.Duration>=100,f.ApiOnly,f.AppOnly,f.GpuOnly,f.ApiGpu,f.AppGpu,
                        f.Unassigned,f.App,f.GPULo,f.GPUHi,f.Busy,f.Wait,f.Native,f.Prep,f.SubmitWait,f.Upload,
                        f.Pso,f.Placed,f.Mesh,nativeOk&&f.Window>=0?(double)f.Window:NA,f.Cue,"Unverified",
                        Valid(f.GPULo),"Stream1",f.Duration);
                }
            }
            var memory=Windows(Path.Combine(folder,"memory-windows.csv"));
            var sensors=Windows(Path.Combine(folder,"amd-windows.csv"));
            var cpu=Windows(Path.Combine(folder,"bottleneck-windows.csv"));
            using(var t=new Table(this,"frame-groups",
                "Group,StartSecond,Frames,ObservedMs,MeanMs,FPS,P50ms,P95ms,P99ms,PeakMs,AtLeast90ms,AtLeast100ms,"+
                "PriorApiOnlyMs,AppOnlyMs,GpuLifetimeOnlyMs,PriorApiWithGpuMs,AppWithGpuMs,UnassignedMs,UnassignedPct,"+
                "GpuBusyMs,GpuWaitMs,DisplayedIntervals,DisplayIntervalMs,UntilDisplayedMs,NativeAlignedFrames,SubmissionPrepMs,"+
                "SubmissionWaitMs,UploadPrepMs,PipelineBuildMs,AllocatedMiB,MeshPrepRecords,WaitAtLeast5Ms,UploadAtLeast5Ms,BuildAtLeast5Ms,"+
                "ContextMinVramMiB,ContextTightPct,ContextCopyMiBPerPresent,ContextSurveyUsPerPresent,ContextCpuMeshRecordMs,"+
                "ContextResidencyP95us,ContextPsoWaitP95us,ContextReadBytesPerSecPeak,ContextAmdSensorSamples,ContextCoreMHz,"+
                "ContextPowerW,ContextHotspotC,ContextGpuBusyPct,SliceCoverageMs,SliceBoundaryLossMs,SliceApiMs,SliceAppMs,"+
                "SliceGpuLifetimeMs,SliceCpuGpuOverlapMs,SliceUnassignedMs")) {
                Action<string,int,Frame[]> group=delegate(string kind,int s,Frame[] set) {
                    var time=set.Select(x=>x.Duration).OrderBy(x=>x).ToArray();
                    double elapsed=time.Sum();
                    Row m=At(memory,s),a=At(sensors,s),c=At(cpu,s);
                    double unknown=Sum(set.Select(x=>x.Unassigned));
                    Slice slice=s<0?null:slices[s/10];
                    t.Add(kind,s<0?NA:s,time.Length,elapsed,Avg(time),elapsed>0?1000.0*time.Length/elapsed:NA,
                        Quant(time,.5),Quant(time,.95),Quant(time,.99),Quant(time,1),
                        time.Count(x=>x>=90),time.Count(x=>x>=100),
                        Avg(set.Select(x=>x.ApiOnly)),Avg(set.Select(x=>x.AppOnly)),Avg(set.Select(x=>x.GpuOnly)),
                        Avg(set.Select(x=>x.ApiGpu)),Avg(set.Select(x=>x.AppGpu)),Avg(set.Select(x=>x.Unassigned)),
                        elapsed>0?100*unknown/elapsed:NA,Avg(set.Select(x=>x.Busy)),Avg(set.Select(x=>x.Wait)),
                        set.Count(x=>Valid(x.DisplayGap)),Avg(set.Select(x=>x.DisplayGap)),Avg(set.Select(x=>x.Display)),
                        set.Count(x=>x.Native=="Aligned"),Avg(set.Select(x=>x.Prep)),Avg(set.Select(x=>x.SubmitWait)),
                        Avg(set.Select(x=>x.Upload)),Avg(set.Select(x=>x.Pso)),Avg(set.Select(x=>x.Placed)),Avg(set.Select(x=>x.Mesh)),
                        set.Count(x=>x.SubmitWait>=5),set.Count(x=>x.Upload>=5),set.Count(x=>x.Pso>=5),
                        Number(m,"MinVramMarginMiB"),Number(m,"TightPct"),Number(m,"QueueMiBPerPresent"),
                        Number(m,"SurveyCpuUsPerPresent"),Number(c,"Cpu_mesh_batch_record_ms"),Number(c,"residency_us_p95"),
                        Number(c,"pso_wait_us_p95"),Number(c,"PeakReadBytesPerSec"),Number(a,"Samples"),Number(a,"CoreMHzAvg"),
                        Number(a,"PowerWAvg"),Number(a,"HotspotCAvg"),Number(a,"BusyPctAvg"),
                        s<0?NA:slice.Covered,s<0?NA:10000-slice.Covered,s<0?NA:slice.Api,s<0?NA:slice.App,
                        s<0?NA:slice.Gpu,s<0?NA:slice.Both,s<0?NA:slice.Neither);
                };
                group("All",-1,frames.ToArray());
                group("TypicalMiddle50Pct",-1,frames.OrderBy(x=>x.Duration).Skip(frames.Count/4).Take(frames.Count-2*(frames.Count/4)).ToArray());
                group("Slowest1Pct",-1,frames.Where(x=>x.Slow).ToArray());
                group("AtLeast100ms",-1,frames.Where(x=>x.Duration>=100).ToArray());
                for(int seconds=0;seconds<180;seconds+=10) {
                    int from=seconds*1000;
                    group("TenSeconds",seconds,frames.Where(x=>x.Time>=from && x.Time<from+10000).ToArray());
                }
            }
        }
        static double Corr(double[] xs,double[] ys) {
            // Sensitivity only. A correlation does not establish causality.
            double sx=0,sy=0,xx=0,yy=0,xy=0;
            int n=0;
            for(int k=0;k<xs.Length;k++) {
                double x=xs[k],y=ys[k];
                if(!Valid(x) || !Valid(y)) continue;
                sx+=x;sy+=y;xx+=x*x; yy+=y*y; xy+=x*y; n++;
            }
            double varianceX=n*xx-sx*sx,varianceY=n*yy-sy*sy;
            if(n<8 || varianceX<=1e-10 || varianceY<=1e-10) return NA;
            return Math.Min(1.0,Math.Max(-1.0,(n*xy-sx*sy)/Math.Sqrt(varianceX*varianceY)));
        }
        static string Hint(Program p) {
            if(!p.HasTiming) return "Untimed";
            if(p.Name=="Unresolved") return "Unknown program";
            if(p.Evidence==null) return "Unknown resources";
            if(p.Evidence.N("MeshRelatedEpochs")>0) return "Possible geometry link";
            if(p.Evidence.N("ScreenOutputs")>0) return "Screen-sized output";
            if(p.Evidence.N("ScreenInputs")>0) return "Screen-sized input";
            if(p.Evidence.N("UnresolvedBindingsSamples")>0) return "Partial bindings";
            return "Resource types only";
        }
        static string Experiment(Program p) {
            if(!p.HasTiming) return "Resolve timestamp identity before ranking";
            if(p.Evidence==null) return "Join descriptor snapshots and consumers";
            if(p.Evidence.N("UnresolvedBindingsSamples")>0) return "Resolve descriptor tables and root ranges at dispatch";
            if(p.Evidence.N("MeshRelatedEpochs")>0) return "Trace written ranges to the exact draw and compare output";
            if(p.Evidence.N("ScreenOutputs")>0) return "Identify destination and consumer pass in a GPU trace";
            return "Trace inputs and outputs on successive frames";
        }
        void WriteInventory() {
            var pm=wins.Select(w=>w.PresentMean).ToArray();
            var mesh=wins.Select(w=>w.MeshMean).ToArray();
            using(var t=new Table(this,"compute-inventory",
                "Queue,Program,Timed,TimedFrames,Windows,PresentWindows,TotalGpuMs,MsPerTimedFrame,QueueComputePct,"+
                "MeanStretchesPerTimedFrame,MeanUsPerStretch,LongestStretchMs,PeakWindowMsPerFrame,ShapeHints,"+
                "CensusRows,CensusDirectCalls,CensusIndirectCalls,CensusKnownGroups,CensusZeroCalls,CensusUnknownCalls,"+
                "ProgramBindingSamples,UnresolvedBindings,MeshAliasEpochs,ResourceHint,VerifiedPurpose,"+
                "PresentTimeCorrelation,MeshPrepCorrelation,NextProbe,TaggedDirectTotalMs,TaggedIndirectTotalMs,UnspecifiedKindTotalMs,"+
                "BindingObservations,ResolvedViewObservations,MostFrequentRemainingIssue,StableByteSamples,ChangedByteSamples,ScreenWriteObservations,"+
                "PossibleIncoming,PossibleConsumers,PossibleMeshConsumers,ArgumentOrCountReads,PossibleOverwrites,OtherQueueConsumers,OtherEpochConsumers,"+
                "StaticGeometryEvidence,ProposedExperiment"))
            using(var each=new Table(this,"compute-windows",
                "Window,Queue,Program,Frames,TotalGpuMs,MsPerFrame,StretchesPerFrame,LongestStretchMs")) {
                foreach(Program p in programs.Values.OrderByDescending(x=>x.Time).ThenBy(x=>x.Name,StringComparer.Ordinal).ThenBy(x=>x.Queue,StringComparer.Ordinal)) {
                    double budget=p.Queue=="Main"?computeMs:asyncComputeMs;
                    t.Add(p.Queue,p.Name,p.HasTiming,timed,wins.Count,p.Present.Count(x=>x),p.HasTiming?p.Time:NA,
                        p.HasTiming?p.Time/timed:NA,budget>0&&p.HasTiming?100.0*p.Time/budget:NA,p.HasTiming?p.Stretches/timed:NA,
                        p.Stretches>0?1000.0*p.Time/p.Stretches:NA,p.HasTiming?p.Longest:NA,
                        p.HasTiming?p.Times.Max():NA,String.Join(" | ",p.Shapes.OrderBy(x=>x,StringComparer.Ordinal)),
                        p.HasCensus?(double)p.Parts:NA,p.HasCensus?p.Direct:NA,p.HasCensus?p.Indirect:NA,
                        p.HasCensus?p.Groups:NA,p.HasCensus?p.Zero:NA,p.HasCensus?p.Unknown:NA,
                        Number(p.Evidence,"Samples"),Number(p.Evidence,"UnresolvedBindingsSamples"),Number(p.Evidence,"MeshRelatedEpochs"),
                        Hint(p),"Unknown",Corr(pm,p.Times),Corr(mesh,p.Times),Experiment(p),
                        p.HasTiming?p.DirectTime:NA,p.HasTiming?p.IndirectTime:NA,p.HasTiming?p.GenericTime:NA,
                        p.HasDetails?p.BindingSamples:NA,p.HasDetails?p.Resolved:NA,p.DominantMiss,
                        p.HasDetails?p.StableSamples:NA,p.HasDetails?p.ChangingSamples:NA,p.HasDetails?p.ScreenWrites:NA,
                        p.HasEdges?p.Incoming:NA,p.HasEdges?p.OverlapReads:NA,p.HasEdges?p.MeshInputs:NA,
                        p.HasEdges?p.Arguments:NA,p.HasEdges?p.Overwrites:NA,p.HasEdges?p.OtherQueue:NA,
                        p.HasEdges?p.EpochLinks:NA,p.StaticScope(),p.Trial());
                    for(int j=0;j<wins.Count;j++) if(p.Present[j])
                        each.Add(j,p.Queue,p.Name,wins[j].Count,p.Times[j]*wins[j].Count,p.Times[j],p.Calls[j],p.Peak[j]);
                }
            }
        }
        void WriteBudget() {
            using(var t=new Table(this,"phase-windows",
                "Window,StartOffsetMs,EndOffsetMs,Frames,MainMs,ComputeMs,MeshComputeMs,MeshRasterMs,CompactMs,PrepareMs,DrawsMs,AmbientMs,"+
                "BetweenListsMs,ListStartMs,DepthTexturesMs,MipCopiesMs,PresentationCopyMs,CopyBackMs,TextureUploadMs,OtherNamedMs,UnclassifiedMs,"+
                "ParallelQueueMs,ParallelComputeMs,CopyWaitInsideGapMs,SampledQueryReadbackInsideGapMs,ReconciliationErrorMs,"+
                "ContextPresents,ContextMeanMs,ContextSlowest1PctFrames,ContextAtLeast100ms,ContextMeshPrepRecords")) {
                for(int i=0;i<wins.Count;i++) {
                    Window w=wins[i];
                    double unclassified=w.Amount("Main/Unclassified");
                    double mesh=w.Amount("Main/Mesh compute"),raster=w.Amount("Main/Mesh raster"),
                           compact=w.Amount("Main/Mesh compact"),prep=w.Amount("Main/Mesh prepare"),
                           draws=w.Amount("Main/Draws"),ambient=w.Amount("Main/Ambient"),
                           before=w.Amount("Main/list start, before a draw or dispatch"),
                           depth=w.Amount("Main/layer: depth textures and their twins"),
                           mip=w.Amount("Main/layer: mip handles' copies"),present=w.Amount("Main/layer: the present's copy"),
                           back=w.Amount("Main/layer: copies back behind the lists"),
                           upload=w.Amount("Main/layer: uploads into texture objects")+w.Amount("Main/layer: texture uploads");
                    double named=w.Main-(w.InventoryMain+mesh+raster+compact+prep+draws+ambient+w.Gap+before+depth+mip+present+back+upload+unclassified);
                    Check(named>=-0.001,"Nonexclusive GPU phases");
                    t.Add(i,w.Lo,w.Hi,w.Count,w.Main,w.InventoryMain,mesh,raster,compact,prep,draws,ambient,
                        w.Gap,before,depth,mip,present,back,upload,Math.Max(0,named),unclassified,
                        w.Async,w.InventoryAsync,w.CopyWait,w.Timestamp,Math.Abs(w.Main-w.ExpectedMain),
                        w.Context,w.PresentMean,w.Slow,w.Over,w.MeshMean);
                }
            }
            using(var t=new Table(this,"frame-budget",
                "Queue,Role,Phase,TimedFrames,TotalMs,MsPerTimedFrame,ParentQueuePct,StretchesPerFrame,LongestStretchMs")) {
                foreach(Charge c in charges.Values.OrderBy(x=>x.Role).ThenByDescending(x=>x.Time)) {
                    double denom=c.Queue=="Main"?mainMs:asyncMs;
                    t.Add(c.Queue,c.Role,c.Name,timed,c.Time,c.Time/timed,c.Role=="Nested"||denom<=0?NA:100*c.Time/denom,
                        c.Calls/timed,c.Longest);
                }
            }
        }
        static double GroupMean(double[] times,Window[] windows,Func<Window,bool> pick) {
            int n=0;
            double v=0;
            for(int i=0;i<windows.Length;i++) {
                if(!pick(windows[i])) continue;
                v+=windows[i].Count*times[i];
                n+=windows[i].Count;
            }
            return n>0?v/n:NA;
        }
        static string Probe(string bucket) {
            if(bucket=="Between lists") return "Match copy fence completion, GPU start and CPU submission by list";
            if(bucket=="Mesh compute") return "Compare authorized skips and whole frame time against clean control";
            if(bucket=="Mesh raster" || bucket=="Draws") return "Trace depth rejection, pixel count, target and material";
            if(bucket=="Mesh compact" || bucket=="Mesh prepare") return "Record consumed index counts and list boundaries for replay hits";
            if(bucket=="Ambient") return "Verify inputs and downstream lighting consumers";
            if(bucket=="Compute") return "Trace execution-time ranges for the largest unknown programs";
            if(bucket=="Unclassified") return "Assign unknown phase labels to runtime call sites";
            return "Trace dependencies and subsequent consumers by submission";
        }
        void WriteAttribution(bool nativeOk,bool pmOk) {
            using(var t=new Table(this,"attribution",
                "Lane,Component,MeasuredMsPerFrame,WindowsPresent,AllWindows,MeanWithoutSlowTailMs,MeanWithSlowTailMs,"+
                "MeanWith100msMs,PeakWindowMs,Evidence,BlockingDependency,NextProbe")) {
                if(nativeOk) {
                    var w=wins.ToArray();
                    // Means refer to complete timestamp windows that contain
                    // selected Presents. Adjacent frames can be in flight.
                    Action<string,string,double[],double,string,string> row=delegate(string lane,string name,double[] times,
                        double mean,string evidence,string next) {
                        t.Add(lane,name,mean,times.Count(x=>x>0),w.Length,
                            GroupMean(times,w,x=>x.Context>0 && x.Slow==0),GroupMean(times,w,x=>x.Slow>0),
                            GroupMean(times,w,x=>x.Over>0),times.Max(),evidence,"Unverified",next);
                    };
                    var buckets=w.SelectMany(x=>x.Buckets.Keys).Distinct();
                    foreach(string k in buckets.OrderByDescending(k=>w.Sum(x=>x.Amount(k)*x.Count))) {
                        string[] parts=k.Split(new char[]{'/'},2);
                        row(parts[0],parts[1],w.Select(x=>x.Amount(k)).ToArray(),w.Sum(x=>x.Amount(k)*x.Count)/timed,
                            "Exclusive within its queue",Probe(parts[1]));
                    }
                    row("Inside main gaps","Behind copy queue wait",w.Select(x=>x.CopyWait).ToArray(),
                        w.Sum(x=>x.CopyWait*x.Count)/timed,"Wait precedes this gap. Duration blocked unknown",Probe("Between lists"));
                    row("Inside main gaps","Timestamp readback",w.Select(x=>x.Timestamp).ToArray(),
                        w.Sum(x=>x.Timestamp*x.Count)/timed,"Instrumentation context only","Compare clean and diagnostic timing on matched drives");
                    foreach(Program p in programs.Values.Where(x=>x.HasTiming).OrderByDescending(x=>x.Time))
                        row(p.Queue+" within compute",p.Name,p.Times,p.Time/timed,Hint(p),Experiment(p));
                }
                if(!pmOk) return;
                t.Add("Present","Unassigned",Avg(frames.Select(x=>x.Unassigned)),NA,NA,NA,NA,NA,NA,
                    "Outside reconstructed intervals","Unverified","Capture calibrated CPU and queue events at missing timestamps");
                foreach(Row r in Read(Path.Combine(folder,"cpu-phases.csv"))) {
                    if(!(r.N("Presents")>0 && r.N("CpuMsPerFrame")>=0)) continue;
                    t.Add("CPU activity",r.S("Phase"),r.N("CpuMsPerFrame"),NA,NA,NA,NA,NA,NA,
                        "Potentially concurrent and nested CPU durations","Unverified","Join thread spans to submissions and outstanding fences");
                }
            }
        }
        static string Attempt(Action read) {
            try { read();return "Valid"; }
            catch(InvalidDataException e) { return e.Message; }
            catch(InvalidOperationException) { return "Required receipt missing or ambiguous"; }
            catch(ArgumentException) { return "Invalid input or duplicate CSV header"; }
            catch(IOException) { return "Timing input unreadable"; }
        }
        string Run() {
            var watch=System.Diagnostics.Stopwatch.StartNew();
            string pm=Attempt(Present);
            bool pmOk=pm=="Valid";
            if(!pmOk) frames.Clear();
            string gpu=diagnostic?Attempt(Native):"Disabled";
            bool gpuOk=gpu=="Valid";
            if(pmOk) WriteFrames(gpuOk);
            if(gpuOk) {
                WriteInventory();
                WriteBudget();
                WriteDrawBudget();
            }
            if(pmOk || gpuOk) WriteAttribution(gpuOk,pmOk);
            using(var t=new Table(this,"timeline-health",
                "PresentStatus,GpuStatus,ExpectedFrames,PresentIntervals,PresentCoverageMs,UnmeasuredBoundaryMs,MissingCpuIntervals,"+
                "MissingGpuLifetimes,AlignedNativeFrames,UnassignedTotalMs,GpuWindows,GpuFrames,GpuCoveragePct,GpuWallCoverageMs,"+
                "InteriorGaps,ClockDriftMs,OverlapContextPresents,MaxMainErrorMs,MainMs,ParallelMs,MainComputeMs,ParallelComputeMs,"+
                "TimedQueuePrograms,CensusOnlyQueuePrograms,TimedWithoutCensus,UnknownProgramTotalMs,VerifiedComputePurposePct,"+
                "CalibratedFrameFences,ProvenBlockingDependencies,OccupancyAndCacheCounters,AnalysisWallMs,CensusStatus,"+
                "CensusRecordedSpanMs,CensusDetailLossCumulative,CensusOverflowRows,CensusUnknownCalls,DependencyStatus,BindingStatus")) {
                double observed=pmOk?frames.Sum(x=>x.Duration):NA;
                t.Add(pm,gpu,expected,pmOk?frames.Count:NA,observed,180000-observed,pmOk?missingCpu:NA,pmOk?missingGpu:NA,
                    pmOk?aligned:NA,pmOk?frames.Sum(x=>x.Unassigned):NA,gpuOk?wins.Count:NA,gpuOk?timed:NA,coverage,
                    gpuOk?wins.Sum(x=>x.Hi-x.Lo):NA,gpuOk?gapWindows:NA,drift,gpuOk?wins.Sum(x=>x.Context):NA,
                    gpuOk?maxError:NA,gpuOk?mainMs/timed:NA,gpuOk?asyncMs/timed:NA,gpuOk?computeMs/timed:NA,
                    gpuOk?asyncComputeMs/timed:NA,gpuOk?programs.Values.Count(x=>x.HasTiming):NA,
                    gpuOk?programs.Values.Count(x=>!x.HasTiming):NA,gpuOk?programs.Values.Count(x=>x.HasTiming && !x.HasCensus):NA,
                    gpuOk?unmappedCompute:NA,gpuOk && (computeMs+asyncComputeMs)>0?0.0:NA,"Unavailable",0,"Unavailable",watch.ElapsedMilliseconds,
                    Value(censusHealth,"CommandStatus"),Number(censusHealth,"RecordedSpanMs"),Number(censusHealth,"DetailLossCumulative"),
                    Number(censusHealth,"OverflowRows"),Number(censusHealth,"UnknownCalls"),Value(censusHealth,"DependencyStatus"),Value(censusHealth,"BindingStatus"));
            }
            return String.Format(Inv,"Patrick timeline    {0}    Present {1}    GPU {2}{3}",id,pm,gpu,gpuOk?
                String.Format(Inv,"    {0} timed programs by queue    Main compute {1:0.00} ms",programs.Values.Count(x=>x.HasTiming),computeMs/timed):"");
        }
        // Work only on already aggregated rows. One program can feed several
        // meshes, writes, epochs and argument buffers. It is charged once per
        // queue in the union. Per-mesh costs overlap and must never be summed.
        sealed class Writer41 {
            public string Hash,Queue;
            public Row Timing;
            public double WholeMs=NA;
            public HashSet<string> Other=new HashSet<string>();
            public Dictionary<string,bool> Meshes=new Dictionary<string,bool>();
            public int ArgumentRows,OtherQueueRows,OtherEpochRows;
            public string Binding {
                get {
                    if(Timing==null) return "Missing";
                    if(Timing.N("UnresolvedBindings")>0 ||
                        Timing.N("BindingObservations")>Timing.N("ResolvedViewObservations")) return "Incomplete";
                    if(!(Timing.N("ProgramBindingSamples")>0 && Timing.N("UnresolvedBindings")==0 &&
                        Timing.N("BindingObservations")>0 &&
                        Timing.N("BindingObservations")==Timing.N("ResolvedViewObservations"))) return "Missing";
                    return "Sampled";
                }
            }
        }
        sealed class Mesh41 {
            public string Hash;
            public HashSet<Writer41> Links=new HashSet<Writer41>();
            public long Sealed,Unsealed,Stored,Audits,Vertices,PixelPairs;
        }
        static bool Hash41(string s) {
            return s.Length==16 && s.All(x=>x>='0' && x<='9' || x>='a' && x<='f');
        }
        static Mesh41 Target41(Dictionary<string,Mesh41> meshes,string mesh) {
            Check(Hash41(mesh),"Invalid mesh program");
            Mesh41 m;
            if(!meshes.TryGetValue(mesh,out m)) {
                Check(meshes.Count<8192,"Too many mesh programs");
                meshes.Add(mesh,m=new Mesh41 {Hash=mesh});
            }
            return m;
        }
        static Writer41 Source41(Dictionary<string,Writer41> all,string queue,string hash) {
            Check((queue=="Main" || queue=="Async") && Hash41(hash),"Invalid compute identity");
            string key=queue+"/"+hash;
            Writer41 w;
            if(!all.TryGetValue(key,out w)) {
                Check(all.Count<16384,"Too many compute programs");
                all.Add(key,w=new Writer41 {Queue=queue,Hash=hash});
            }
            return w;
        }
        static void Summary41(Table t,string queue,Mesh41 mesh,Writer41[] writers) {
            var timings=writers.Where(w=>Valid(w.WholeMs)).ToArray();
            bool group=mesh==null;
            t.Add(queue,group?"All":mesh.Hash,writers.Length,timings.Length,
                timings.Length==0?NA:timings.Sum(w=>w.WholeMs),
                writers.Count(w=>group?w.Meshes.Values.Any(v=>v):w.Meshes[mesh.Hash]),
                writers.Count(w=>w.Other.Count>0),writers.Count(w=>w.Meshes.Count>1),
                writers.Count(w=>w.Binding=="Incomplete"),writers.Count(w=>w.Binding=="Missing"),
                group || mesh.PixelPairs==0?NA:mesh.PixelPairs,group || mesh.PixelPairs==0?NA:mesh.Sealed,
                group || mesh.PixelPairs==0?NA:mesh.Unsealed,group || mesh.PixelPairs==0?NA:mesh.Stored,
                group || mesh.PixelPairs==0?NA:mesh.Audits,group || mesh.PixelPairs==0?NA:mesh.Vertices,
                String.Join("|",writers.Select(w=>w.Hash).OrderBy(h=>h,StringComparer.Ordinal)),
                false,"Sampled overlaps in recording order. Whole program times overlap across meshes. Savings unknown.");
        }
        public static void Consumers41(string root,string dest) {
            var prefix=Path.Combine(root,"test42-");
            var segments=Read(prefix+"census-health.csv").Where(r=>r.S("DependencyStatus")=="Observed" &&
                r.S("BadDependencyRows")=="0").Select(r=>r.S("Segment")).ToArray();
            Check(segments.Length<=16 && segments.Distinct().Count()==segments.Length,"Ambiguous census");
            foreach(string segment in segments) {
                Check(Regex.IsMatch(segment,@"\AManual[0-9]{1,6}-[0-9]{1,20}\z"),"Invalid segment");
                var writers=new Dictionary<string,Writer41>();
                var meshes=new Dictionary<string,Mesh41>();
                int frames=0;
                foreach(Row r in Read(prefix+"compute-inventory.csv")) {
                    if(r.S("Segment")!=segment) continue;
                    Writer41 w=Source41(writers,r.S("Queue"),r.S("Program"));
                    Check(w.Timing==null,"Duplicate queue and program");
                    w.Timing=r;
                    if(r.S("Timed")=="True") {
                        w.WholeMs=r.N("MsPerTimedFrame");
                        int count=r.I("TimedFrames");
                        Check(Valid(w.WholeMs) && w.WholeMs>=0 && count>0 && (frames==0||count==frames),"Invalid GPU times");
                        frames=count;
                    } else Check(r.S("Timed")=="False","Missing timing state");
                }
                if(frames==0) continue;
                var pairs=new HashSet<string>();
                var confirmed41=new Dictionary<string,int>();
                foreach(Row r in Read(prefix+"static-pairs.csv")) {
                    if(r.S("Segment")!=segment) continue;
                    string key41=r.S("Mesh")+"/"+r.S("Pixel");
                    Check(!confirmed41.ContainsKey(key41),"Duplicate static pair");
                    confirmed41.Add(key41,r.I("FullStored"));
                }
                foreach(Row r in Read(prefix+"gate-pairs.csv")) {
                    if(r.S("Segment")!=segment || r.S("Capture")!="Diagnostic" ||
                        r.S("StaticArm")!="Candidate" || r.S("Arm")!="Candidate") continue;
                    string status=r.S("Evidence");
                    if(status!="Stored skip" && status!="Stored audit only" &&
                        status!="No confirmed skip" && status!="Direct vertex only") continue;
                    Mesh41 m=Target41(meshes,r.S("Mesh"));
                    Check(Hash41(r.S("Pixel")) && pairs.Add(m.Hash+"/"+r.S("Pixel")),"Ambiguous mesh gate");
                    m.PixelPairs++;
                    m.Sealed+=r.I("SealedInputs");
                    m.Unsealed+=r.I("UnsealedInputs");
                    m.Vertices+=r.I("DirectVertexCommandSkips");
                    int stored41;
                    if(r.S("StoredSkipObserved")=="True" && confirmed41.TryGetValue(m.Hash+"/"+r.S("Pixel"),out stored41)
                       && stored41==r.I("StoredCommandSkips")) m.Stored+=stored41;
                    m.Audits+=r.I("StoredDispatchAudits");
                }
                int edges=0;
                foreach(Row r in Read(prefix+"dependencies.csv")) {
                    if(r.S("Segment")!=segment) continue;
                    string role=r.S("Role"),k=r.S("ReaderKind"),kind=r.S("WriterKind");
                    if(role=="Survey" || role=="Overwrite" || (kind!="Direct" && kind!="Indirect")) continue;
                    Check(++edges<=500000 && (role=="Read" || role=="Arguments" || role=="Counter")
                        && r.N("Hits")>0 && (r.N("OverlapBytes")>0 || r.N("Images")>0),"Invalid sampled link");
                    string scope=r.S("Scope"),q=r.S("ReaderQueue"),reader=r.S("Reader");
                    Check(Hash41(reader) && (q=="Main" || q=="Async") &&
                        (scope=="SameList" || scope=="OtherList" || scope=="OtherEpoch" || scope=="OtherQueue"),
                        "Unknown consumer");
                    Writer41 w=Source41(writers,r.S("WriterQueue"),r.S("Writer"));
                    if(k!="Mesh" && k!="MeshArgs") {
                        w.Other.Add(q+"/"+k+"/"+reader);
                        continue;
                    }
                    var mesh=Target41(meshes,reader);
                    mesh.Links.Add(w);
                    bool same;
                    w.Meshes.TryGetValue(reader,out same);
                    w.Meshes[reader]=same || (scope=="SameList" && q==w.Queue && r.S("CrossEpoch")=="0");
                    if(k=="MeshArgs" || role=="Arguments" || role=="Counter") w.ArgumentRows++;
                    if(scope=="OtherQueue" || q!=w.Queue) w.OtherQueueRows++;
                    if(r.S("CrossEpoch")=="1") w.OtherEpochRows++;
                }
                if(edges==0) continue;
                var study=new Timeline38 {id=segment,dest=dest};
                using(var rows=new Table(study,"consumers",
                    "WriterQueue,Mesh,PossibleWriters,TimedWriters,TimedWholeProgramsMsPerFrame,SameListWriters,WithNonMeshReaders,"+
                    "SharedAcrossMeshes,IncompleteBindings,MissingBindingEvidence,PixelPairs,SealedInputs,UnsealedInputs,"+
                    "StoredCommandSkips,SeparateStoredAudits,LiveVertexSkips,WriterPrograms,RemovalProven,Scope"))
                using(var info=new Table(study,"producers",
                    "Queue,Program,Focus,WholeProgramMsPerFrame,MeshPrograms,SameListMeshPrograms,OtherReaderGroups,"+
                    "ArgumentRows,OtherQueueRows,OtherEpochRows,BindingEvidence,UnresolvedBindings,BindingSamples,"+
                    "UnresolvedIssue,RemovalProven,NextProbe")) {
                    foreach(string q in new[]{"Main","Async"}) {
                        var queue=writers.Values.Where(w=>w.Queue==q).ToArray();
                        if(queue.Length==0) continue;
                        Summary41(rows,q,null,queue.Where(w=>w.Meshes.Count>0).ToArray());
                        foreach(var m in meshes.Values.Where(m=>m.Links.Any(w=>w.Queue==q) || (q=="Main" && m.PixelPairs>0))
                            .OrderByDescending(m=>m.Stored).ThenByDescending(m=>m.Sealed)
                            .ThenByDescending(m=>m.Unsealed).ThenBy(m=>m.Hash,StringComparer.Ordinal)) {
                            Summary41(rows,q,m,m.Links.Where(w=>w.Queue==q).ToArray());
                        }
                        foreach(var w in queue.OrderByDescending(w=>w.WholeMs).ThenBy(w=>w.Hash,StringComparer.Ordinal)) {
                            bool hot=w.Hash=="39f0e9aeb156a61c" || w.Hash=="8bbcbda6008eaa37";
                            if(!hot && w.Meshes.Count==0) continue;
                            info.Add(q,w.Hash,hot?"Hot compute":"Mesh writer candidate",w.WholeMs,w.Meshes.Count,
                                w.Meshes.Values.Count(v=>v),w.Other.Count,w.ArgumentRows,w.OtherQueueRows,w.OtherEpochRows,
                                w.Binding,Value(w.Timing,"UnresolvedBindings"),Value(w.Timing,"ProgramBindingSamples"),
                                Value(w.Timing,"MostFrequentRemainingIssue"),false,
                                w.Binding!="Sampled"?"Resolve remaining input ranges and resource versions":
                                w.Other.Count>0 || w.Meshes.Count>1?"Check all other readers before isolating work":
                                "Check actual submission order, ranges and side effects");
                        }
                    }
                }
            }
        }
        public static string Build(string root,string dest,string segment,long qpc,long hz,double utc,int expected,bool diagnostic) {
            Check(hz>0 && qpc>0 && Valid(utc) && Regex.IsMatch(segment,"^Manual[0-9]+-[0-9]+$"),"Invalid manual marker");
            return new Timeline38 { root=root,dest=dest,id=segment,folder=Path.Combine(root,segment),qpc=qpc,hz=hz,
                utc=utc,expected=expected,diagnostic=diagnostic }.Run();
        }
    }
}
