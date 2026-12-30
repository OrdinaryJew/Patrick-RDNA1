// Diagnostic conversion only. The cache contains compact indexed planar
// charts in a local affine basis and the clip-space anchors used to verify
// them. It cannot stand in for a camera transform or identify a world object.
using System;
using System.IO;
using System.Collections.Generic;
using System.Globalization;
using System.Text.RegularExpressions;

namespace Patrick.Test61 {
public sealed class RoadBuild38 {
    const int MiB=1024*1024, MaxStore=16*MiB, MaxCharts=16384, MaxGroup=32;
    const uint Magic=0x43383350; // P38C
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    public sealed class Pair {
        public string Mesh {get;set;}
        public string Pixel {get;set;}
        public int Stride {get;set;}
        public int PositionOffset {get;set;}
        public int Records {get;set;}
        public int TaggedRecords {get;set;}
        public int Triangles {get;set;}
        public int Degenerate {get;set;}
        public int NonManifoldEdges {get;set;}
        public int Components {get;set;}
        public int JoinedComponents {get;set;}
        public int PeakJoinedRecords {get;set;}
        public int SingleTriangleComponents {get;set;}
        public int OffScreenOrDegenerate {get;set;}
        public int LowerCenterComponents {get;set;}
        public int PerspectiveCandidates {get;set;}
        public int BroadCandidates {get;set;}
        public int GuardrailExamined {get;set;}
        public int GuardrailSpans {get;set;}
        public int GuardrailBands {get;set;}
        public int GuardrailCandidates {get;set;}
        public int PeakGuardrailSpan1080p {get;set;}
        public bool ConfirmedGuardrail {get{return false;}}
        public int PeakLowerCenterPixels {get;set;}
        public int PeakCandidatePixels {get;set;}
        public int? CandidateCenterX1080p {get;set;}
        public int? CandidateCenterY1080p {get;set;}
        public bool OcclusionTested {get{return false;}}
        public int UnstableOrNonPlanar {get;set;}
        public int Charts {get;set;}
        public int ChartTriangles {get;set;}
        public int UniqueAttributeOrder {get;set;}
        public int Reordered {get;set;}
        public int ChartVertices {get;set;}
        public int JoinedCharts {get;set;}
        public int CandidateCharts {get;set;}
        public int RepeatedShape {get;set;}
        public int RepeatedAttributes {get;set;}
        public int VerifiedFreshAnchors {get;set;}
        public int AttributeLookups {get;set;}
        public int MovingPerspectiveMatches {get;set;}
        public int BroadMovingMatches {get;set;}
        public int RepeatedPerspectiveCandidates {get;set;}
        public int ChangingView {get;set;}
        public int ChangingBroadView {get;set;}
        public int ChangingWithAttributeDrift {get;set;}
        public int UniformShift {get;set;}
        public int FixedProjection {get;set;}
        public int AmbiguousPrior {get;set;}
        public int StoredCharts {get;set;}
        public bool ConfirmedRoad {get{return false;}}
        public bool AuthorizesReplay {get{return false;}}
    }
    public sealed class Coverage {
        public int ArchiveRows {get;set;}
        public int NewRecords {get;set;}
        public int TaggedRecords {get;set;}
        public int NoPass {get;set;}
        public int MissingMetadata {get;set;}
        public int GroupSplits {get;set;}
        public int BootstrapRecords {get;set;}
        public int PriorCharts {get;set;}
        public int CheckedCharts {get;set;}
        public int TopologyLimit {get;set;}
        public int StoredCharts {get;set;}
        public int StoredBytes {get;set;}
        public int EvictedOrLimited {get;set;}
        public string PreviousState {get;set;}
        public string Publication {get;set;}
        public string PriorStoreId {get;set;}
        public string PublishedStoreId {get;set;}
        public string Space {get{return "Local planar chart with projected clip anchors";}}
        public bool AuthorizesReplay {get{return false;}}
    }
    public readonly Coverage Counts=new Coverage();
    public readonly List<Pair> Pairs=new List<Pair>();
    // An event identifies a component in this diagnostic (not a world ID).
    // PriorRow indexes the verified chart file at launch, before publication.
    // Raw positions, indices, attributes and resource addresses stay local.
    public sealed class SurfaceEvent {
        public string Mesh {get;set;}
        public string Pixel {get;set;}
        public int Stride {get;set;}
        public int PositionOffset {get;set;}
        public int Chart {get;set;}
        public ulong Epoch {get;set;}
        public string Pass {get;set;}
        public int FirstOffset {get;set;}
        public string FirstStamp {get;set;}
        public int SourcePages {get;set;}
        public int Triangles {get;set;}
        public int ProjectedPixels {get;set;}
        public bool Broad {get;set;}
        public int PriorRow {get;set;}
        public int PublishedRow {get;set;}
        public int PriorMatches {get;set;}
        public bool Limited {get;set;}
        public bool AttributesAgree {get;set;}
        public bool UniqueAttributes {get;set;}
        public string StableAttributeWords {get;set;}
        public int ComparedPoints {get;set;}
        public int MovedPoints {get;set;}
        public string Evidence {get;set;}
        public bool AuthorizesReplay {get{return false;}}
    }
    public readonly List<SurfaceEvent> Events=new List<SurfaceEvent>();
    public int DroppedEvents;
    static void Check(bool ok) {
        if(!ok) throw new InvalidDataException("Invalid Patrick geometry or session metadata.");
    }
    static bool Finite(double x) { return !Double.IsNaN(x) && !Double.IsInfinity(x); }
    static int I(byte[] b,int o) { return BitConverter.ToInt32(b,o); }
    static ulong U(byte[] b,int o) { return BitConverter.ToUInt64(b,o); }
    static ulong Stamp(byte[] b,int count,bool page) {
        ulong f=14695981039346656037UL;
        for(int i=0;i<count;i++) if(!page || i<56 || i>=64) f=unchecked((f^b[i])*1099511628211UL);
        return f;
    }
    static ulong Hex(string s) { return UInt64.Parse(s,NumberStyles.HexNumber,Inv); }
    static string Id(ulong mesh,ulong pixel,int stride,int pos) {
        return mesh.ToString("x16")+pixel.ToString("x16")+"-"+stride+"-"+pos;
    }
    sealed class Tag {
        public ulong Epoch,Pass,Mesh,Pixel,Stamp;
    }
    static Dictionary<int,Tag> Tags(string source,long start,long end) {
        var tags=new Dictionary<int,Tag>();
        if(!File.Exists(source)) return tags;
        var pattern=new Regex(@"\A[0-9]{1,9},[0-9]{1,20}(,[a-f0-9]{16}){4}\z");
        using(var fs=File.OpenRead(source)) {
            Check(fs.Length>0 && fs.Length<=2*MiB);
            fs.Position=fs.Length-1;
            Check(fs.ReadByte()==10);
            fs.Position=0;
            using(var reader=new StreamReader(fs)) {
                Check(reader.ReadLine()=="Offset,Epoch,Pass,Mesh,Pixel,Stamp");
                string s;
                while((s=reader.ReadLine())!=null) {
                    Check(s.Length<=116 && tags.Count<8192 && pattern.IsMatch(s));
                    string[] f=s.Split(',');
                    int p=Int32.Parse(f[0],Inv);
                    Check(p>=start && p<end && !tags.ContainsKey(p));
                    tags.Add(p,new Tag { Epoch=UInt64.Parse(f[1],Inv), Pass=Hex(f[2]),
                        Mesh=Hex(f[3]),Pixel=Hex(f[4]),Stamp=Hex(f[5]) });
                }
            }
        }
        return tags;
    }
    sealed class Page {
        public byte[] Data;
        public ulong Mesh,Pixel;
        public int Offset;
        public Tag Event;
        public int N,Stride,Pos,Count,Body;
        public readonly bool[] Used=new bool[128];
        public Page(byte[] b) {
            Data=b;
            Check(I(b,0)==0x47353350 && I(b,4)==b.Length && U(b,56)==Stamp(b,b.Length,true));
            Mesh=U(b,8); Pixel=U(b,16); N=I(b,24); Stride=I(b,28); Pos=I(b,32); Count=I(b,36);
            Check(Mesh!=0 && Pixel!=0 && N>0 && N<=128 && Stride>=16 && Stride<=256 &&
                Stride%4==0 && Pos>=512 && Pos<=512+Stride-16 && Pos%4==0 && Count>=3 && Count<=384);
            int faces=0;
            for(int i=40;i<56;i++) for(int bits=b[i];bits!=0;bits&=bits-1) faces++;
            Body=(64+2*Count+3)&~3;
            Check(3*faces==Count && Body+N*Stride==b.Length);
            for(int i=64+2*Count;i<Body;i++) Check(b[i]==0);
            for(int i=0;i<Count;i++) {
                int index=Index(i);
                Check(index<N);
                Used[index]=true;
            }
            for(int v=0;v<N;v++) {
                int at=Body+v*Stride;
                if(Used[v]) {
                    for(int j=0;j<16;j+=4) Check(Finite(BitConverter.ToSingle(b,at+Pos-512+j)));
                } else for(int j=0;j<Stride;j++) Check(b[at+j]==0);
            }
        }
        public int Index(int k) { return BitConverter.ToUInt16(Data,64+2*k); }
    }
    // Weld the entire vertex, including material attributes. Endpoints which
    // coincide only in projection must stay separate.
    struct Vertex : IEquatable<Vertex> {
        public readonly Page Page;
        public readonly int At;
        public Vertex(Page p,int i) { Page=p; At=p.Body+i*p.Stride; }
        public override int GetHashCode() {
            uint h=2166136261u;
            for(int i=0;i<Page.Stride;i++) h=unchecked((h^Page.Data[At+i])*16777619u);
            return unchecked((int)h);
        }
        public bool Equals(Vertex other) {
            if(Page.Stride!=other.Page.Stride) return false;
            for(int i=0;i<Page.Stride;i++) if(Page.Data[At+i]!=other.Page.Data[other.At+i]) return false;
            return true;
        }
        public override bool Equals(object o) { return o is Vertex && Equals((Vertex)o); }
        public double Get(int d) { return BitConverter.ToSingle(Page.Data,At+Page.Pos-512+4*d); }
        public void CopyAttributes(byte[] dst,int target) {
            int p=Page.Pos-512;
            Buffer.BlockCopy(Page.Data,At,dst,target,p);
            Buffer.BlockCopy(Page.Data,At+p+16,dst,target+p,Page.Stride-16-p);
        }
    }
    sealed class Face {
        public int A,B,C,Page,Root,PackedTriangle;
    }
    sealed class Edge {
        public int First,Second=-1,From;
        public bool Ambiguous;
    }
    sealed class Assembly {
        public readonly List<Vertex> Vertices=new List<Vertex>();
        readonly Dictionary<Vertex,int> map=new Dictionary<Vertex,int>();
        readonly Dictionary<long,Edge> edges=new Dictionary<long,Edge>();
        readonly List<Face> faces=new List<Face>();
        void AddEdge(int a,int b,int face) {
            long id=((long)Math.Min(a,b)<<32)|(uint)Math.Max(a,b);
            Edge e;
            if(!edges.TryGetValue(id,out e)) edges.Add(id,new Edge{First=face,From=a});
            else if(e.Second>=0 || e.From==a) e.Ambiguous=true;
            else e.Second=face;
        }
        int Root(int i) {
            while(i!=faces[i].Root) {
                faces[i].Root=faces[faces[i].Root].Root;
                i=faces[i].Root;
            }
            return i;
        }
        public void Add(Page p,int page,Pair stats) {
            int[] ids=new int[p.N];
            for(int i=0;i<p.N;i++) if(p.Used[i]) {
                var v=new Vertex(p,i);
                if(!map.TryGetValue(v,out ids[i])) {
                    ids[i]=Vertices.Count;
                    map.Add(v,ids[i]); Vertices.Add(v);
                }
            }
            stats.Triangles+=p.Count/3;
            for(int i=0;i<p.Count;i+=3) {
                int a=ids[p.Index(i)],b=ids[p.Index(i+1)],c=ids[p.Index(i+2)];
                if(a==b || b==c || c==a) { stats.Degenerate++; continue; }
                int j=faces.Count;
                faces.Add(new Face{A=a,B=b,C=c,Page=page,Root=j,PackedTriangle=i/3});
                AddEdge(a,b,j); AddEdge(b,c,j); AddEdge(c,a,j);
            }
        }
        public List<List<Face>> Components(Pair stats) {
            foreach(var e in edges.Values) {
                if(e.Ambiguous) { stats.NonManifoldEdges++; continue; }
                if(e.Second<0) continue;
                int a=Root(e.First),b=Root(e.Second);
                faces[Math.Max(a,b)].Root=Math.Min(a,b);
            }
            var result=new List<List<Face>>();
            var groups=new Dictionary<int,List<Face>>();
            for(int i=0;i<faces.Count;i++) {
                int root=Root(i);
                List<Face> set;
                if(!groups.TryGetValue(root,out set)) {
                    set=new List<Face>();
                    groups.Add(root,set);
                    result.Add(set);
                }
                set.Add(faces[i]);
            }
            return result;
        }
    }

    // Clip in homogeneous coordinates before dividing by W. A road tile can
    // straddle the near plane or miss every point of a low-resolution grid.
    struct H {
        public double X,Y,Z,W;
        public H(double x,double y,double z,double w) { X=x; Y=y; Z=z; W=w; }
        public H(Vertex v) { X=v.Get(0); Y=v.Get(1); Z=v.Get(2); W=v.Get(3); }
        public double Side(int i) {
            switch(i) {
                case 0:return W-0.0001;
                case 1:return Z;
                case 2:return W-Z;
                case 3:return X+W;
                case 4:return W-X;
                case 5:return Y+W;
                case 6:return W-Y;
                case 7:return X+.38*W;
                case 8:return .38*W-X;
                case 9:return Y+.92*W;
                default:return -.12*W-Y;
            }
        }
        public H Lerp(H v,double t) {
            return new H(X+(v.X-X)*t,Y+(v.Y-Y)*t,Z+(v.Z-Z)*t,W+(v.W-W)*t);
        }
    }
    // A search lead, identified only within this capture. Packed triangle
    // indices start at zero. A positive PublishedRow is a local chart row
    // after readback, never a license to substitute a draw.
    public sealed class GuardrailEvent {
        public string Mesh {get;set;}
        public string Pixel {get;set;}
        public int Stride {get;set;}
        public int PositionOffset {get;set;}
        public ulong Epoch {get;set;}
        public string Pass {get;set;}
        public int Component {get;set;}
        public int FirstOffset {get;set;}
        public string FirstStamp {get;set;}
        public int FirstPackedTriangle {get;set;}
        public int SourcePages {get;set;}
        public int Triangles {get;set;}
        public int SupportedTriangles {get;set;}
        public string Side {get;set;}
        public int MinX1080p {get;set;}
        public int MaxX1080p {get;set;}
        public int MinY1080p {get;set;}
        public int MaxY1080p {get;set;}
        public int Span1080p {get;set;}
        public int ProjectedPixels1080p {get;set;}
        public int BandWidth1080p {get;set;}
        public int OutwardDrop1080p {get;set;}
        public int OutwardInvWGainPct {get;set;}
        public int SideDepthAreaPct {get;set;}
        public int Chart {get;set;}
        public int PublishedRow {get;set;}
        public bool OcclusionTested {get{return false;}}
        public bool ConfirmedGuardrail {get{return false;}}
        public bool AuthorizesReplay {get{return false;}}
        public int SkippedDraws {get{return 0;}}
    }
    public readonly List<GuardrailEvent> Guardrails=new List<GuardrailEvent>();
    public int DroppedGuardrails;

    // The existing road search sees only the central corridor. Measure a
    // separate band over the entire clipped viewport, before corridor clipping
    // or planar chart fitting. This can find an upright strip at either edge.
    sealed class GuardrailBand {
        struct Point {
            public double X,Y,Q;
            public Point(H h) {
                Q=1/h.W; X=960*h.X*Q; Y=-540*h.Y*Q;
            }
        }
        double minX=960,maxX=-960,minY=540,maxY=-540;
        double area,x,y,q,xx,xy,yy,xq,left,right;
        int support;
        bool invalid;
        void Extend(Point p) {
            minX=Math.Min(minX,p.X); maxX=Math.Max(maxX,p.X);
            minY=Math.Min(minY,p.Y); maxY=Math.Max(maxY,p.Y);
        }
        public void Observe(H[] poly,int count) {
            double before=area;
            var a=new Point(poly[0]);
            var b=new Point(poly[1]);
            for(int i=2;i<count;i++) {
                var c=new Point(poly[i]);
                double det=(b.X-a.X)*(c.Y-a.Y)-(b.Y-a.Y)*(c.X-a.X);
                double m=.5*Math.Abs(det);
                if(!Finite(m)) { invalid=true; return; }
                if(m>=.0001) {
                    Extend(a); Extend(b); Extend(c);
                    // Exact area moments over a uniform projected triangle.
                    // Splitting a face at a clip plane adds no extra votes.
                    double sx=a.X+b.X+c.X,sy=a.Y+b.Y+c.Y,sq=a.Q+b.Q+c.Q;
                    area+=m; x+=m*sx/3; y+=m*sy/3; q+=m*sq/3;
                    xx+=m*(sx*sx+a.X*a.X+b.X*b.X+c.X*c.X)/12;
                    yy+=m*(sy*sy+a.Y*a.Y+b.Y*b.Y+c.Y*c.Y)/12;
                    xy+=m*(sx*sy+a.X*a.Y+b.X*b.Y+c.X*c.Y)/12;
                    xq+=m*(sx*sq+a.X*a.Q+b.X*b.Q+c.X*c.Q)/12;
                    // A side face has a stronger horizontal 1/W gradient.
                    // A thin patch of horizontal road usually fails this.
                    double dx=((b.Q-a.Q)*(c.Y-a.Y)-(c.Q-a.Q)*(b.Y-a.Y))/det;
                    double dy=((b.X-a.X)*(c.Q-a.Q)-(c.X-a.X)*(b.Q-a.Q))/det;
                    if(-dx>Math.Abs(dy)) left+=m;
                    if( dx>Math.Abs(dy)) right+=m;
                }
                b=c;
            }
            if(area-before>=4) support++; // count source faces, not fan triangles
        }
        public GuardrailEvent Evaluate(Pair row) {
            double span=maxX-minX;
            // Stay on one side of the view, reaching into the lower half.
            // Reject slivers, large walls, and poorly supported outliers.
            if(invalid || support<2 || span<120 || maxY<60 || minY< -180 ||
                (minX<0 && maxX>0) || minX< -960.01 || maxX>960.01 || maxY>540.01 ||
                area<2*span || area>.18*span*span) return null;
            row.GuardrailSpans++;
            int sign=minX>=0?1:-1;
            double varX=xx/area-(x/area)*(x/area);
            double varY=yy/area-(y/area)*(y/area);
            double cov=xy/area-(x/area)*(y/area);
            if(!(varX>=.025*span*span)) return null;
            // Regress screen Y on X. sqrt(12) converts residual deviation
            // to the equivalent width of a uniformly covered strip.
            double slope=sign*cov/varX;
            double width=Math.Sqrt(12*(varY-cov*cov/varX));
            if(!(slope>=.05 && slope<=1.2 && width>=2 && width<=.18*span)) return null;
            row.GuardrailBands++;
            double side=(sign<0?left:right)/area;
            double gain=sign*(xq/q-x/area)*span/varX;
            if(!(side>=.75 && gain>=.05 && Finite(gain))) return null;
            row.GuardrailCandidates++;
            row.PeakGuardrailSpan1080p=Math.Max(row.PeakGuardrailSpan1080p,(int)Math.Round(span));
            return new GuardrailEvent {
                Mesh=row.Mesh,Pixel=row.Pixel,Stride=row.Stride,PositionOffset=row.PositionOffset,
                Component=row.Components,SupportedTriangles=support,Side=sign<0?"Left":"Right",
                MinX1080p=(int)Math.Round(960+minX),MaxX1080p=(int)Math.Round(960+maxX),
                MinY1080p=(int)Math.Round(540+minY),MaxY1080p=(int)Math.Round(540+maxY),
                Span1080p=(int)Math.Round(span),ProjectedPixels1080p=(int)Math.Round(area),
                BandWidth1080p=(int)Math.Round(width),OutwardDrop1080p=(int)Math.Round(slope*span),
                OutwardInvWGainPct=(int)Math.Round(100*gain),SideDepthAreaPct=(int)Math.Round(100*side)
            };
        }
    }

    sealed class Projection {
        public GuardrailBand Band;
        readonly H[] a=new H[20],b=new H[20];
        double area,slopeArea,sumX,sumY,loX=1,hiX=-1,loY=1,hiY=-1;
        // Area-weighted center of this component's clipped triangles inside
        // the test corridor. Overlapping samples contribute more than once.
        public int CenterX { get{return (int)Math.Round(960*(1+sumX/area));} }
        public int CenterY { get{return (int)Math.Round(540*(1-sumY/area));} }
        public bool Visible;
        public int Pixels { get{return (int)Math.Min(Int32.MaxValue,Math.Round(area*518400.0));} }
        public bool Center { get{return Pixels>=2;} }
        public bool Perspective {
            get {return Pixels>=64 && slopeArea>=.80*area && hiY-loY>=.01;}
        }
        public bool Broad {
            get {return Perspective && loX<=-.12 && hiX>=.12 && hiY-loY>=.12 && area>=.012;}
        }
        static double Det(H u,H v,H w) {
            return ((v.X/v.W-u.X/u.W)*(w.Y/w.W-u.Y/u.W)-(w.X/w.W-u.X/u.W)*(v.Y/v.W-u.Y/u.W));
        }
        public void Observe(Vertex i,Vertex j,Vertex k) {
            a[0]=new H(i); a[1]=new H(j); a[2]=new H(k);
            int n=3;
            H[] input=a,output=b;
            for(int side=0;side<11;side++) {
                int m=0;
                H prev=input[n-1];
                double p=prev.Side(side);
                for(int it=0;it<n;it++) {
                    H next=input[it]; double q=next.Side(side);
                    if((p>=0)!=(q>=0)) output[m++]=prev.Lerp(next,p/(p-q));
                    if(q>=0) output[m++]=next;
                    prev=next; p=q;
                }
                if(m<3) return;
                if(side==0) for(int t=0;t<m;t++) if(output[t].W<=0) return;
                n=m;
                H[] swap=output; output=input; input=swap;
                if(side==6 && Band!=null) Band.Observe(input,n);
                if(side==6 && !Visible) for(int t=2;t<n;t++) {
                    if(Math.Abs(Det(input[0],input[t-1],input[t]))>1e-10) Visible=true;
                }
            }
            for(int t=2;t<n;t++) {
                H u=input[0],v=input[t-1],w=input[t];
                double det=Det(u,v,w);
                if(!Finite(det) || Math.Abs(det)<1e-10) continue;
                double measure=.5*Math.Abs(det);
                area+=measure;
                // Reciprocal W is affine in projected coordinates. A camera
                // looking down a road usually sees larger 1/W toward the bottom.
                double q=1/u.W,r=1/v.W,s=1/w.W;
                double x=u.X*q,y=u.Y*q;
                sumX+=measure*(x+v.X*r+w.X*s)/3;
                sumY+=measure*(y+v.Y*r+w.Y*s)/3;
                double dx=((r-q)*(w.Y*s-y)-(s-q)*(v.Y*r-y))/det;
                double dy=((v.X*r-x)*(s-q)-(w.X*s-x)*(r-q))/det;
                if(-dy>.01*(q+r+s)/3 && Math.Abs(dx)<2*Math.Abs(dy)) slopeArea+=measure;
            }
            for(int t=0;t<n;t++) {
                H p=input[t];
                double x=p.X/p.W,y=p.Y/p.W;
                loX=Math.Min(loX,x); hiX=Math.Max(hiX,x);
                loY=Math.Min(loY,y); hiY=Math.Max(hiY,y);
            }
        }
    }

    // A driver may submit the same triangles in a new order on a later
    // visit. Establish a deterministic cyclic order only when non-position
    // bytes uniquely distinguish every vertex. Never sort by screen location,
    // reverse a face or use this analysis order to replace a live draw.
    sealed class Canonical {
        readonly List<Vertex> vertices;
        readonly int stride,position;
        Canonical(List<Vertex> source) {
            vertices=source; stride=source[0].Page.Stride; position=source[0].Page.Pos-512;
        }
        int CompareAttributes(int a,int b) {
            Vertex x=vertices[a],y=vertices[b];
            for(int i=0;i<stride;i++) {
                if(i==position) { i+=15; continue; }
                int d=x.Page.Data[x.At+i]-y.Page.Data[y.At+i];
                if(d!=0) return d;
            }
            return 0;
        }
        public static bool Order(List<Vertex> source,ushort[] indices,out bool changed) {
            changed=false;
            int n=source.Count;
            if(n<4 || source[0].Page.Stride==16) return false;
            var compare=new Canonical(source);
            var order=new int[n];
            for(int i=0;i<n;i++) order[i]=i;
            Array.Sort(order,compare.CompareAttributes);
            for(int i=1;i<n;i++) if(compare.CompareAttributes(order[i-1],order[i])==0) return false;
            var ranks=new int[n];
            for(int i=0;i<n;i++) ranks[order[i]]=i;
            // A group has at most 32*128 vertices, so 12 bits per rank.
            var keys=new long[indices.Length/3];
            for(int i=0;i<keys.Length;i++) {
                int a=ranks[indices[3*i]],b=ranks[indices[3*i+1]],c=ranks[indices[3*i+2]];
                if(b<a && b<c) { int t=a; a=b; b=c; c=t; }
                else if(c<a && c<b) { int t=a; a=c; c=b; b=t; }
                keys[i]=((long)a<<24)|((long)b<<12)|(uint)c;
            }
            Array.Sort(keys);
            var sorted=new List<Vertex>();
            var map=new Dictionary<int,ushort>();
            int at=0;
            foreach(long face in keys) for(int shift=24;shift>=0;shift-=12) {
                int id=order[(int)((face>>shift)&4095)];
                if(indices[at]!=id) changed=true;
                indices[at++]=Remap(id,source,map,sorted);
            }
            source.Clear();
            source.AddRange(sorted);
            return true;
        }
    }

    // On a plane, an affine coordinate pair with respect to three vertices
    // survives a linear object-to-clip matrix BEFORE perspective division.
    // The fourth and all remaining vertices test that assumption. A single
    // triangle gives no independent constraint and cannot establish reuse.
    sealed class Chart {
        public ulong Mesh,Pixel;
        public int Stride,Pos;
        public ushort[] Indices;
        public float[] UV,Anchors;
        public byte[] Attributes;
        public bool Candidate,Joined,Broad,Repeated;
        public Pair Owner;
        public int Serial,Score,PriorRow;
        public SurfaceEvent Observation;
        public GuardrailEvent Guardrail;
        public int Size { get{return 16+5*4+48+2*Indices.Length+UV.Length*4+Attributes.Length;} }
        public static Chart Fit(List<Vertex> vertices,ushort[] indices,Projection screen,bool joined,bool tagged) {
            if(vertices.Count<4 || vertices.Count>4096) return null;
            var page=vertices[0].Page;
            var result=new Chart{Mesh=page.Mesh,Pixel=page.Pixel,Stride=page.Stride,Pos=page.Pos,
                Indices=indices,UV=new float[vertices.Count*2],Anchors=new float[12],
                Attributes=new byte[(page.Stride-16)*vertices.Count],Candidate=tagged && screen.Perspective,
                Joined=joined,Broad=tagged && screen.Broad};
            for(int i=0;i<3;i++) for(int j=0;j<4;j++) result.Anchors[4*i+j]=(float)vertices[i].Get(j);
            // Solve in the best conditioned 2D projection of the clip plane.
            double[] u=new double[4],v=new double[4];
            double span=0;
            for(int i=0;i<4;i++) {
                u[i]=vertices[1].Get(i)-vertices[0].Get(i);
                v[i]=vertices[2].Get(i)-vertices[0].Get(i);
                span=Math.Max(span,Math.Max(Math.Abs(u[i]),Math.Abs(v[i])));
            }
            double best=0; int a=0,b=0;
            for(int i=0;i<4;i++) for(int j=i+1;j<4;j++) {
                double det=u[i]*v[j]-u[j]*v[i];
                if(Math.Abs(det)>Math.Abs(best)) { best=det; a=i; b=j; }
            }
            if(span<1e-8 || Math.Abs(best)<1e-5*span*span) return null;
            for(int i=0;i<vertices.Count;i++) {
                Vertex p=vertices[i];
                double x=p.Get(a)-vertices[0].Get(a),y=p.Get(b)-vertices[0].Get(b);
                double s=(x*v[b]-y*v[a])/best,t=(u[a]*y-u[b]*x)/best;
                if(Math.Abs(s)>2048 || Math.Abs(t)>2048) return null;
                result.UV[2*i]=(float)s; result.UV[2*i+1]=(float)t;
                p.CopyAttributes(result.Attributes,i*(page.Stride-16));
            }
            return result.Reprojects(vertices) ? result : null;
        }
        // Validate stored float32 coordinates against all four words for
        // EVERY live vertex using this observation's three fresh anchors.
        public bool Reprojects(List<Vertex> live) {
            if(UV.Length!=2*live.Count) return false;
            for(int i=0;i<live.Count;i++) {
                double w=Math.Max(.001,Math.Abs(live[i].Get(3)));
                for(int d=0;d<4;d++) {
                    double x=live[0].Get(d);
                    double test=x+(live[1].Get(d)-x)*UV[2*i]+(live[2].Get(d)-x)*UV[2*i+1];
                    if(!Finite(test) || Math.Abs(test-live[i].Get(d))>2e-5*w) return false;
                }
            }
            return true;
        }
        public bool ChangedBasis(Chart other) {
            for(int i=0;i<12;i++)
                if(Math.Abs(Anchors[i]-other.Anchors[i])>1e-4*Math.Max(.01,Math.Abs(Anchors[i]))) return true;
            return false;
        }
        // Test 38 frequently changed the clip basis without changing the
        // view. Reject subpixel jitter and depth-only changes for ranking.
        // This is an observation about projected motion, not world identity.
        public bool ScreenShift(Chart other) {
            int moved=0;
            for(int i=0;i<12;i+=4) {
                double w=Anchors[i+3],v=other.Anchors[i+3];
                if(w<=.001 || v<=.001) continue;
                double x=Anchors[i]/w,y=Anchors[i+1]/w;
                double a=other.Anchors[i]/v,b=other.Anchors[i+1]/v;
                if(Math.Abs(x)>1.5 || Math.Abs(y)>1.5 || Math.Abs(a)>1.5 || Math.Abs(b)>1.5) continue;
                double dx=(x-a)*960,dy=(y-b)*540;
                if(dx*dx+dy*dy>=64) moved++;
            }
            return moved>=2;
        }
        // Collision only affects work. Full index, attribute and position
        // checks remain mandatory on every potential cross-drive match.
        public int ChannelKey(int topology) {
            uint h=unchecked((uint)topology);
            foreach(byte value in Attributes) h=unchecked((h^value)*16777619u);
            return unchecked((int)h);
        }
        public int Topology() {
            uint h=(uint)(Mesh^Pixel^(Mesh>>32)^(Pixel>>32));
            h^=unchecked((uint)(Stride*1000+Pos+UV.Length*1000000));
            foreach(ushort n in Indices) h=unchecked((h^n)*16777619u);
            return unchecked((int)h);
        }
        public bool SameIndices(Chart other) {
            if(Mesh!=other.Mesh || Pixel!=other.Pixel || Stride!=other.Stride || Pos!=other.Pos ||
                UV.Length!=other.UV.Length || Indices.Length!=other.Indices.Length) return false;
            for(int i=0;i<Indices.Length;i++) if(Indices[i]!=other.Indices[i]) return false;
            return true;
        }
        public bool SameAttributes(Chart other) {
            if(Attributes.Length!=other.Attributes.Length) return false;
            for(int i=0;i<Attributes.Length;i++) if(Attributes[i]!=other.Attributes[i]) return false;
            return true;
        }
        public bool SameChart(Chart other) {
            if(!SameIndices(other) || !SameAttributes(other)) return false;
            for(int i=0;i<UV.Length;i++) if(UV[i]!=other.UV[i]) return false;
            return true;
        }
        public void Write(BinaryWriter w) {
            w.Write(Mesh); w.Write(Pixel); w.Write(Stride); w.Write(Pos);
            w.Write(UV.Length/2); w.Write(Indices.Length);
            w.Write((Candidate?1:0)|(Joined?2:0)|(Broad?4:0)|(Repeated?8:0));
            foreach(float a in Anchors) w.Write(a);
            foreach(ushort i in Indices) w.Write(i);
            foreach(float f in UV) w.Write(f);
            w.Write(Attributes);
        }
        public static Chart Load(BinaryReader reader) {
            var c=new Chart { Mesh=reader.ReadUInt64(),Pixel=reader.ReadUInt64(),
                Stride=reader.ReadInt32(),Pos=reader.ReadInt32() };
            int n=reader.ReadInt32(),k=reader.ReadInt32(),flags=reader.ReadInt32();
            Check(c.Mesh!=0 && c.Pixel!=0 && c.Stride>=16 && c.Stride<=256 && c.Stride%4==0 &&
                c.Pos>=512 && c.Pos<=512+c.Stride-16 && c.Pos%4==0 && n>=4 && n<=4096 &&
                k>=6 && k<=MaxGroup*384 && k%3==0 && n<=k && flags>=0 && flags<=15);
            c.Candidate=(flags&1)!=0; c.Joined=(flags&2)!=0; c.Broad=(flags&4)!=0; c.Repeated=(flags&8)!=0;
            Check(!c.Broad || c.Candidate);
            c.Anchors=new float[12]; c.Indices=new ushort[k]; c.UV=new float[n*2];
            for(int i=0;i<12;i++) { c.Anchors[i]=reader.ReadSingle(); Check(Finite(c.Anchors[i])); }
            int next=0;
            for(int i=0;i<k;i++) {
                int id=reader.ReadUInt16();
                Check(id<n && id<=next && (i>=3 || id==i));
                c.Indices[i]=(ushort)id;
                if(id==next) next++;
            }
            Check(next==n);
            for(int i=0;i<c.UV.Length;i++) {
                float v=reader.ReadSingle();
                Check(Finite(v) && Math.Abs(v)<=2048);
                c.UV[i]=v;
            }
            Check(c.UV[0]==0 && c.UV[1]==0 && c.UV[2]==1 && c.UV[3]==0 && c.UV[4]==0 && c.UV[5]==1);
            c.Attributes=reader.ReadBytes((c.Stride-16)*n);
            Check(c.Attributes.Length==(c.Stride-16)*n);
            return c;
        }
    }
    // Keep source adjacency and attribute bytes in the private store. Sizes,
    // distinct shader pairs and evidence counts alone are exposed to reports.
    sealed class Rank : IComparer<Chart> {
        public int Compare(Chart a,Chart b) {
            int s=a.Score.CompareTo(b.Score);
            return s!=0 ? s : b.Serial.CompareTo(a.Serial);
        }
    }
    sealed class Pool {
        public readonly SortedSet<Chart> Chosen=new SortedSet<Chart>(new Rank());
        public readonly Dictionary<int,List<Chart>> ByTopology=new Dictionary<int,List<Chart>>();
        public readonly Dictionary<int,List<Chart>> ByChannel=new Dictionary<int,List<Chart>>();
        public int Evicted,Length=40;
        int serial;
        void Trim(Chart old) {
            Chosen.Remove(old);
            Length-=old.Size;
            int k=old.Topology();
            var same=ByTopology[k]; same.Remove(old);
            if(same.Count==0) ByTopology.Remove(k);
            int h=old.ChannelKey(k);
            var matches=ByChannel[h]; matches.Remove(old);
            if(matches.Count==0) ByChannel.Remove(h);
        }
        public void Offer(Chart c) {
            c.Serial=++serial;
            // Test 38 retained no samples of this costly pair from either
            // drive. Reserve priority below perspective and joined surfaces.
            bool hot=c.Mesh==0x45f081396c2c59baUL && c.Pixel==0x59b1ba494f18c894UL;
            c.Score=(c.Repeated?250000:0)+(c.Broad?650000:0)+(c.Candidate?400000:0)+(hot?30000:0)+
                (c.Joined?50000:0)+(c.Owner!=null?5000:0)+c.Indices.Length;
            if(Chosen.Count>=MaxCharts && Chosen.Min.Score>=c.Score) { Evicted++; return; }
            int k=c.Topology();
            List<Chart> bucket;
            int h=c.ChannelKey(k);
            if(ByChannel.TryGetValue(h,out bucket)) {
                // Bound handling of a common topology. Never merge on a hash.
                for(int i=0;i<Math.Min(bucket.Count,64);i++) if(c.SameChart(bucket[i])) {
                    if(bucket[i].Score>=c.Score) return;
                    Trim(bucket[i]);
                    break;
                }
            }
            if(!ByTopology.TryGetValue(k,out bucket)) {
                bucket=new List<Chart>(); ByTopology.Add(k,bucket);
            }
            bucket.Add(c);
            if(!ByChannel.TryGetValue(h,out bucket)) {
                bucket=new List<Chart>(); ByChannel.Add(h,bucket);
            }
            bucket.Add(c); Chosen.Add(c); Length+=c.Size;
            while(Chosen.Count>MaxCharts || Length>MaxStore) { Trim(Chosen.Min); Evicted++; }
        }
    }
    readonly Dictionary<string,Pair> summaries=new Dictionary<string,Pair>();
    Pool prior=new Pool();
    readonly Pool next=new Pool();
    // Previously loaded records are immutable until comparison is complete.
    // Do not compare any two new observations as if they came from two drives.
    void ComparePrior(Chart c,List<Vertex> vertices,Pair row) {
        List<Chart> bucket;
        int topology=c.Topology();
        if(!prior.ByTopology.TryGetValue(topology,out bucket)) return;
        bool shape=false,attributes=false,fresh=false,broad=false,moving=false,wide=false;
        List<Chart> exact;
        // Search the small attribute bucket first, even if a common index
        // pattern has thousands of unrelated surfaces. Bound both searches.
        if(c.Stride!=16 && prior.ByChannel.TryGetValue(c.ChannelKey(topology),out exact)) {
            row.AttributeLookups++;
            int n=0;
            foreach(Chart old in exact) {
                if(++n>128) { Counts.TopologyLimit++; break; }
                if(!old.SameIndices(c) || !old.SameAttributes(c) || !old.Reprojects(vertices)) continue;
                shape=attributes=true;
                if(!old.ChangedBasis(c)) continue;
                fresh=true;
                if(!c.Candidate || !old.Candidate) continue;
                broad=true;
                if(!c.ScreenShift(old)) continue;
                moving=true;
                if(c.Broad && old.Broad) { wide=true; break; }
            }
        }
        if(!shape) {
            int n=0;
            foreach(Chart old in bucket) {
                if(++n>128) { Counts.TopologyLimit++; break; }
                if(old.SameIndices(c) && old.Reprojects(vertices)) { shape=true; break; }
            }
        }
        if(moving) row.MovingPerspectiveMatches++;
        if(wide) row.BroadMovingMatches++;
        if(shape) row.RepeatedShape++;
        if(attributes) row.RepeatedAttributes++;
        if(fresh) { row.VerifiedFreshAnchors++; c.Repeated=true; }
        if(broad) row.RepeatedPerspectiveCandidates++;
    }
    // The old two-anchor motion count includes uniform screen translation.
    // Here we also test the displacement field at an independent fourth
    // point. Moving a HUD quad or rescaling clip coordinates cannot, alone,
    // qualify a chart for changing-view priority. No score authorizes a draw.
    static string Motion(Chart old,List<Vertex> live,SurfaceEvent ev) {
        double loX=Double.MaxValue,loY=loX,hiX=Double.MinValue,hiY=hiX;
        for(int i=0;i<live.Count;i++) {
            double u=old.UV[2*i],v=old.UV[2*i+1];
            double x=old.Anchors[0]*(1-u-v)+old.Anchors[4]*u+old.Anchors[8]*v;
            double y=old.Anchors[1]*(1-u-v)+old.Anchors[5]*u+old.Anchors[9]*v;
            double w=old.Anchors[3]*(1-u-v)+old.Anchors[7]*u+old.Anchors[11]*v;
            double current=live[i].Get(3);
            if(w<=.001 || current<=.001) continue;
            x/=w; y/=w;
            double a=live[i].Get(0)/current,b=live[i].Get(1)/current;
            if(Math.Abs(x)>1.5 || Math.Abs(y)>1.5 || Math.Abs(a)>1.5 || Math.Abs(b)>1.5) continue;
            double dx=(x-a)*960,dy=(y-b)*540;
            ev.ComparedPoints++;
            if(dx*dx+dy*dy>=64) ev.MovedPoints++;
            loX=Math.Min(loX,dx); hiX=Math.Max(hiX,dx);
            loY=Math.Min(loY,dy); hiY=Math.Max(hiY,dy);
        }
        if(ev.ComparedPoints<4) return "Insufficient points";
        if(ev.MovedPoints<2) return "Below motion threshold";
        if(hiX-loX<2 && hiY-loY<2) return "Uniform shift";
        if(!ev.AttributesAgree) return "Changing shape projection only";
        return "Changing view";
    }
    // A mask describes which packed non-position dwords matched at every
    // vertex. It is a lead for isolating dynamic channels, never a layout key.
    static string WordMask(Chart a,Chart b) {
        int stride=a.Stride-16;
        if(stride==0) return "";
        ulong mask=(1UL<<(stride/4))-1;
        for(int i=0;i<a.Attributes.Length && mask!=0;i+=4) {
            if(I(a.Attributes,i)!=I(b.Attributes,i)) mask&=~(1UL<<((i%stride)/4));
        }
        return mask.ToString("x16");
    }
    void Observe42(Chart c,List<Vertex> live,Pair row,Page first,int pages,Projection screen,bool unique) {
        var ev=new SurfaceEvent {
            Mesh=row.Mesh,Pixel=row.Pixel,Stride=c.Stride,PositionOffset=c.Pos,Chart=row.Charts,
            Epoch=first.Event.Epoch,Pass=first.Event.Pass.ToString("x16"),
            FirstOffset=first.Offset,FirstStamp=first.Event.Stamp.ToString("x16"),
            SourcePages=pages,Triangles=c.Indices.Length/3,ProjectedPixels=screen.Pixels,
            Broad=c.Broad,UniqueAttributes=unique,Evidence="No prior perspective match"
        };
        int key=c.Topology();
        Chart match=null;
        // Search byte-identical attributes first, then separately search
        // reprojectable shape to learn which channels differed. A hash hit
        // alone and recovered archive pages with no earlier pass never count.
        for(int mode=0;mode<2 && match==null;mode++) {
            bool exact=mode==0;
            if(exact && c.Stride==16) continue;
            List<Chart> bucket;
            if(!(exact?prior.ByChannel:prior.ByTopology).TryGetValue(
                exact?c.ChannelKey(key):key,out bucket)) continue;
            int checkedCount=0;
            foreach(var old in bucket) {
                if(++checkedCount>128) { ev.Limited=true; break; }
                if(old.PriorRow==0 || !old.Candidate || !old.SameIndices(c) ||
                    (exact && !old.SameAttributes(c)) || !old.Reprojects(live)) continue;
                ev.PriorMatches++;
                if(match==null) match=old;
            }
        }
        if(ev.PriorMatches>1 || ev.Limited) {
            row.AmbiguousPrior++;
            ev.Evidence=ev.Limited?"Search limit":"Multiple prior matches";
        } else if(match!=null) {
            ev.PriorRow=match.PriorRow;
            ev.AttributesAgree=c.Stride>16 && match.SameAttributes(c);
            ev.StableAttributeWords=WordMask(match,c);
            ev.Evidence=Motion(match,live,ev);
            if(ev.Evidence=="Changing view" && !unique) {
                row.AmbiguousPrior++;
                ev.Evidence="Non-unique vertex attributes";
            }
            if(ev.Evidence=="Changing view") {
                row.ChangingView++;
                if(c.Broad && match.Broad) row.ChangingBroadView++;
            } else if(ev.Evidence=="Uniform shift") row.UniformShift++;
            else if(ev.Evidence=="Below motion threshold") row.FixedProjection++;
            else if(ev.Evidence=="Changing shape projection only" && c.Stride>16)
                row.ChangingWithAttributeDrift++;
        }
        if(Events.Count<2048) { Events.Add(ev); c.Observation=ev; }
        else DroppedEvents++;
    }
    static ushort Remap(int id,List<Vertex> all,Dictionary<int,ushort> map,List<Vertex> selected) {
        ushort index;
        if(!map.TryGetValue(id,out index)) {
            index=(ushort)selected.Count;
            map.Add(id,index); selected.Add(all[id]);
        }
        return index;
    }
    void Assemble(List<Page> pages,bool tagged,bool earlier) {
        Page p=pages[0];
        string key=Id(p.Mesh,p.Pixel,p.Stride,p.Pos);
        Pair row;
        if(earlier || !summaries.TryGetValue(key,out row)) {
            row=new Pair { Mesh=p.Mesh.ToString("x16"),Pixel=p.Pixel.ToString("x16"),
                Stride=p.Stride,PositionOffset=p.Pos };
            if(!earlier) { summaries.Add(key,row); Pairs.Add(row); }
        }
        row.Records+=pages.Count;
        if(tagged) row.TaggedRecords+=pages.Count;
        Assembly assembly=new Assembly();
        for(int i=0;i<pages.Count;i++) assembly.Add(pages[i],i,row);
        foreach(var group in assembly.Components(row)) {
            row.Components++;
            if(group.Count<2) { row.SingleTriangleComponents++; continue; }
            var selected=new List<Vertex>();
            var remap=new Dictionary<int,ushort>();
            var screen=new Projection();
            if(tagged && !earlier && Counts.Publication==null) screen.Band=new GuardrailBand();
            var indices=new ushort[group.Count*3];
            int at=0,records=0,last=-1;
            foreach(var tri in group) {
                if(last!=tri.Page) { last=tri.Page; records++; }
                indices[at++]=Remap(tri.A,assembly.Vertices,remap,selected);
                indices[at++]=Remap(tri.B,assembly.Vertices,remap,selected);
                indices[at++]=Remap(tri.C,assembly.Vertices,remap,selected);
                screen.Observe(assembly.Vertices[tri.A],assembly.Vertices[tri.B],assembly.Vertices[tri.C]);
            }
            row.PeakJoinedRecords=Math.Max(records,row.PeakJoinedRecords);
            if(records>1) row.JoinedComponents++;
            if(!screen.Visible) { row.OffScreenOrDegenerate++; continue; }
            GuardrailEvent rail=null;
            if(screen.Band!=null && selected.Count>=4) {
                row.GuardrailExamined++;
                rail=screen.Band.Evaluate(row);
                if(rail!=null) {
                    var first=pages[group[0].Page];
                    rail.Epoch=first.Event.Epoch; rail.Pass=first.Event.Pass.ToString("x16");
                    rail.FirstOffset=first.Offset; rail.FirstStamp=first.Event.Stamp.ToString("x16");
                    rail.FirstPackedTriangle=group[0].PackedTriangle;
                    rail.SourcePages=records; rail.Triangles=group.Count;
                    if(Guardrails.Count<512) Guardrails.Add(rail);
                    else { DroppedGuardrails++; rail=null; }
                }
            }
            if(screen.Center) row.LowerCenterComponents++;
            if(screen.Perspective) row.PerspectiveCandidates++;
            if(screen.Broad) row.BroadCandidates++;
            row.PeakLowerCenterPixels=Math.Max(row.PeakLowerCenterPixels,screen.Pixels);
            bool reordered;
            bool unique=Canonical.Order(selected,indices,out reordered);
            Chart c=Chart.Fit(selected,indices,screen,records>1,tagged);
            if(c==null) { row.UnstableOrNonPlanar++; continue; }
            if(earlier) { prior.Offer(c); continue; }
            if(unique) row.UniqueAttributeOrder++;
            if(reordered) row.Reordered++;
            row.Charts++; row.ChartTriangles+=group.Count; row.ChartVertices+=selected.Count;
            if(rail!=null) { rail.Chart=row.Charts; c.Guardrail=rail; }
            if(c.Joined) row.JoinedCharts++;
            if(c.Candidate) {
                row.CandidateCharts++;
                Observe42(c,selected,row,pages[group[0].Page],records,screen,unique);
                if(screen.Pixels>row.PeakCandidatePixels) {
                    row.PeakCandidatePixels=screen.Pixels;
                    row.CandidateCenterX1080p=screen.CenterX;
                    row.CandidateCenterY1080p=screen.CenterY;
                }
            }
            c.Owner=row;
            ComparePrior(c,selected,row);
            next.Offer(c);
        }
    }

    // A chart store is tied to the archive prefix and excludes all raw
    // resource addresses. Replacing an archive invalidates validation history.
    static Page ReadPage(BinaryReader reader,long end) {
        long p=reader.BaseStream.Position;
        Check(p+64<=end);
        reader.BaseStream.Position=p+4;
        int n=reader.ReadInt32();
        Check(n>=64 && n<=33600 && p+n<=end);
        reader.BaseStream.Position=p;
        var b=reader.ReadBytes(n);
        Check(b.Length==n);
        return new Page(b);
    }
    int verifiedEnd,lastOffset=-1;
    ulong lastStamp;
    static byte[] Encode(Pool store,long end,int offset,ulong stamp,int rows) {
        using(var ms=new MemoryStream(store.Length))
        using(var w=new BinaryWriter(ms)) {
            w.Write(Magic); w.Write(1); w.Write((int)end); w.Write(offset); w.Write(stamp);
            w.Write(store.Chosen.Count); w.Write(rows);
            foreach(var chart in store.Chosen) chart.Write(w);
            w.Flush();
            w.Write(Stamp(ms.GetBuffer(),(int)ms.Position,false));
            w.Flush();
            Check(ms.Length==store.Length && ms.Length<=MaxStore);
            return ms.ToArray();
        }
    }
    static List<Chart> Decode(byte[] data,BinaryReader src,long start) {
        Check(data.Length>=40 && data.Length<=MaxStore &&
            U(data,data.Length-8)==Stamp(data,data.Length-8,false));
        using(var stream=new MemoryStream(data,false))
        using(var reader=new BinaryReader(stream)) {
            Check(reader.ReadUInt32()==Magic && reader.ReadInt32()==1);
            int end=reader.ReadInt32(),last=reader.ReadInt32();
            ulong stamp=reader.ReadUInt64();
            Check(last>=0 && last<end && end<=start);
            src.BaseStream.Position=last;
            Page p=ReadPage(src,end);
            Check(src.BaseStream.Position==end && stamp==U(p.Data,56));
            int count=reader.ReadInt32();
            int rows=reader.ReadInt32();
            Check(count>=0 && count<=MaxCharts && rows>=1 && rows<=32768);
            var charts=new List<Chart>();
            for(int i=0;i<count;i++) charts.Add(Chart.Load(reader));
            Check(stream.Position==data.Length-8);
            return charts;
        }
    }
    static byte[] ReadCache(string path) {
        using(var fs=File.OpenRead(path))
        using(var reader=new BinaryReader(fs)) {
            Check(fs.Length>=40 && fs.Length<=MaxStore);
            var data=reader.ReadBytes((int)fs.Length);
            Check(data.Length==fs.Length);
            return data;
        }
    }
    bool LoadCache(string path,BinaryReader src,long start) {
        if(!File.Exists(path)) { Counts.PreviousState="No chart store"; return false; }
        try {
            byte[] bytes=ReadCache(path);
            var items=Decode(bytes,src,src.BaseStream.Length);
            verifiedEnd=I(bytes,8); Counts.ArchiveRows=I(bytes,28);
            Counts.StoredBytes=bytes.Length; Counts.StoredCharts=items.Count;
            if(verifiedEnd>start) {
                // A recovery of this drive can legitimately see its own
                // output already present. Never treat it as a prior run.
                Counts.PreviousState="Overlapping recovery";
                Counts.Publication="Skipped overlapping capture";
                return true;
            }
            int row=0;
            foreach(var item in items) { item.PriorRow=++row; prior.Offer(item); }
            Counts.PriorStoreId=U(bytes,bytes.Length-8).ToString("x16");
            Counts.PreviousState="Validated";
            return true;
        } catch(InvalidDataException) {
            Counts.PreviousState="Damaged or stale";
        } catch(EndOfStreamException) {
            Counts.PreviousState="Truncated";
        }
        return false;
    }
    void Publish(string path,BinaryReader src,long end) {
        var tmp=path+"."+Guid.NewGuid().ToString("N")+".partial";
        var backup=tmp+".old";
        bool created=false;
        try {
            byte[] data=Encode(next,end,lastOffset,lastStamp,Counts.ArchiveRows);
            using(var fs=new FileStream(tmp,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
                created=true; fs.Write(data,0,data.Length); fs.Flush(true);
            }
            var readback=ReadCache(tmp);
            Check(data.Length==readback.Length);
            for(int i=0;i<data.Length;i++) if(data[i]!=readback[i]) throw new InvalidDataException("Local chart write mismatch.");
            var checkedItems=Decode(readback,src,end);
            Check(checkedItems.Count==next.Chosen.Count);
            if(File.Exists(path)) {
                File.Replace(tmp,path,backup);
                File.Delete(backup);
            } else File.Move(tmp,path);
            Counts.StoredBytes=data.Length;
            Counts.StoredCharts=checkedItems.Count;
            Counts.PublishedStoreId=U(data,data.Length-8).ToString("x16");
            int row=0;
            foreach(var c in next.Chosen) {
                row++;
                if(c.Owner!=null) c.Owner.StoredCharts++;
                if(c.Observation!=null) c.Observation.PublishedRow=row;
                if(c.Guardrail!=null) c.Guardrail.PublishedRow=row;
            }
            Counts.Publication="Verified local charts";
        } finally {
            if(created && File.Exists(tmp)) File.Delete(tmp);
        }
    }
    void Run(string archive,string manifest,string path,long start) {
        Check(BitConverter.IsLittleEndian && start>=0);
        using(var stream=new FileStream(archive,FileMode.Open,FileAccess.Read,FileShare.Read,131072))
        using(var reader=new BinaryReader(stream)) {
            long end=stream.Length;
            Check(end<=320L*MiB && start<=end && end-start<=64L*MiB);
            var tags=Tags(manifest,start,end);
            bool loaded=LoadCache(path,reader,start);
            // A successful publication may precede an interrupted ZIP.
            // Rebuild only this capture's surface counts. Reusing the same
            // store as a historical reference would create false repeats.
            bool recovery=Counts.Publication!=null;
            int previousRows=Counts.ArchiveRows;
            if(recovery && verifiedEnd!=end) return;
            if(recovery) Counts.ArchiveRows=0;
            if(start>verifiedEnd) {
                // T37 files lack pass IDs. Bootstrap independent components
                // one record at a time. Never join across missing evidence.
                stream.Position=verifiedEnd;
                while(stream.Position<start) {
                    Check(++Counts.ArchiveRows<=32768);
                    Counts.BootstrapRecords++;
                    lastOffset=(int)stream.Position;
                    var page=ReadPage(reader,start);
                    lastStamp=U(page.Data,56);
                    Assemble(new List<Page>{page},false,true);
                }
            }
            Counts.PriorCharts=prior.Chosen.Count;
            var batches=new SortedDictionary<string,List<Page>>(StringComparer.Ordinal);
            stream.Position=start;
            while(stream.Position<end) {
                Check(++Counts.ArchiveRows<=32768 && ++Counts.NewRecords<=8192);
                lastOffset=(int)stream.Position;
                Page page=ReadPage(reader,end);
                lastStamp=U(page.Data,56);
                Tag t=null;
                if(tags.TryGetValue(lastOffset,out t)) {
                    Check(t.Mesh==page.Mesh && t.Pixel==page.Pixel && t.Stamp==lastStamp);
                    tags.Remove(lastOffset);
                }
                if(t==null || t.Epoch==0 || t.Pass==0) {
                    Counts.NoPass++;
                    if(t==null) Counts.MissingMetadata++;
                    Assemble(new List<Page>{page},false,false);
                    continue;
                }
                Counts.TaggedRecords++;
                page.Offset=lastOffset;
                page.Event=t;
                // Pass identifies a target set within this session. It is
                // neither a draw identity nor proof of a camera or surface.
                var key=Id(page.Mesh,page.Pixel,page.Stride,page.Pos)+"-"+t.Epoch+"-"+t.Pass;
                List<Page> list;
                if(!batches.TryGetValue(key,out list)) {
                    list=new List<Page>(); batches.Add(key,list);
                }
                if(list.Count==MaxGroup) { Assemble(list,true,false); list.Clear(); Counts.GroupSplits++; }
                list.Add(page);
            }
            Check(tags.Count==0);
            foreach(var batch in batches.Values) Assemble(batch,true,false);
            foreach(var r in Pairs) Counts.CheckedCharts+=r.Charts;
            if(recovery) {
                Counts.ArchiveRows=previousRows;
                Counts.Publication="Recovered without cross-drive comparison";
                return;
            }
            if(Counts.NewRecords==0 && Counts.BootstrapRecords==0 && loaded) { Counts.Publication="Unchanged"; return; }
            var old=new List<Chart>(prior.Chosen);
            foreach(var c in old) next.Offer(c);
            Counts.EvictedOrLimited=next.Evicted;
            if(next.Chosen.Count==0) { Counts.Publication="No planar chart"; return; }
            Publish(path,reader,end);
        }
    }
    public static RoadBuild38 Study(string archive,string manifest,string cache,long start) {
        if(!String.Equals(Path.GetFullPath(Path.GetDirectoryName(cache)),Path.GetFullPath(Path.GetDirectoryName(archive)),StringComparison.OrdinalIgnoreCase) ||
            Path.GetFileName(cache)!="pc-surface38.local" || Path.GetFileName(archive)!="pc-proof37.local" ||
            Path.GetFileName(Path.GetDirectoryName(cache))!="PatrickGeometry24")
            throw new InvalidDataException("Expected the local Patrick geometry archive.");
        var result=new RoadBuild38();
        result.Run(archive,manifest,cache,start);
        return result;
    }
}
}
