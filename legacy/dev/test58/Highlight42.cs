// Local-only projection of one stored draw. Query evidence belongs to the
// draw as a whole. No individual pixel is certified by the query.
using System;
using System.IO;
using System.Collections.Generic;
using System.Globalization;
using System.Text.RegularExpressions;
using System.Drawing;
using System.Drawing.Imaging;

namespace Patrick.Test58 {
public static class Highlight42 {
    const string Header="UtcMs,Epoch,Pass,Mesh,Pixel,Offer,Result,Stamp,Indices,PassedSamples,DrawTicks,Frequency";
    static void Require(bool ok) { if(!ok) throw new InvalidDataException("Invalid draw receipt or private geometry archive."); }
    static ulong Id(string s) {
        Require(s.Length==16);
        return UInt64.Parse(s,NumberStyles.AllowHexSpecifier,CultureInfo.InvariantCulture);
    }
    static ulong Number(string s) { return UInt64.Parse(s,NumberStyles.None,CultureInfo.InvariantCulture); }
    static int I(byte[] b,int at) { return BitConverter.ToInt32(b,at); }
    static ulong U(byte[] b,int at) { return BitConverter.ToUInt64(b,at); }
    sealed class Hit {
        public string[] Fields;
        public string Identity;
        public int Matches;
        public byte[] Page;
        public int ExpectedStride;
    }
    // Both archives can populate the same immutable bank. Count duplicate
    // stamp matches across both before selecting a single page to render.
    static void Scan(string path,long max,Dictionary<ulong,Hit> hits,ref int rows) {
        if(!File.Exists(path)) return;
        using(var fs=new FileStream(path,FileMode.Open,FileAccess.Read,FileShare.Read,131072)) {
            Require(fs.Length<=max);
            byte[] b=new byte[33600];
            while(fs.Position<fs.Length) {
                Require(++rows<=32768 && fs.Read(b,0,64)==64);
                int n=I(b,4);
                Require(I(b,0)==0x47353350 && n>=64 && n<=b.Length && fs.Read(b,64,n-64)==n-64);
                ulong stamp=U(b,56);
                Hit h;
                if(!hits.TryGetValue(stamp,out h)) continue;
                ulong sum=14695981039346656037UL;
                for(int i=0;i<n;i++) if(i<56 || i>=64) sum=unchecked((sum^b[i])*1099511628211UL);
                Require(sum==stamp);
                h.Matches++;
                if(h.Matches==1) {
                    h.Page=new byte[n];
                    Buffer.BlockCopy(b,0,h.Page,0,n);
                } else h.Page=null;
            }
        }
    }
    static double Side(double[] p,int plane) {
        switch(plane) {
            case 0:return p[3]-.00001;
            case 1:return p[2];
            case 2:return p[3]-p[2];
            case 3:return p[3]-p[0];
            case 4:return p[3]+p[0];
            case 5:return p[3]-p[1];
            default:return p[3]+p[1];
        }
    }
    static PointF[] Project(List<double[]> p) {
        // Clip in homogeneous coordinates to avoid screen-spanning triangles
        // when one corner lies behind the camera.
        for(int plane=0;plane<7 && p.Count>=3;plane++) {
            var next=new List<double[]>();
            double[] prev=p[p.Count-1];
            double a=Side(prev,plane);
            foreach(double[] cur in p) {
                double b=Side(cur,plane);
                if((a>=0)!=(b>=0)) {
                    var q=new double[4];
                    for(int i=0;i<4;i++) q[i]=prev[i]+(cur[i]-prev[i])*(a/(a-b));
                    next.Add(q);
                }
                if(b>=0) next.Add(cur);
                prev=cur; a=b;
            }
            p=next;
        }
        if(p.Count<3) return null;
        var result=new PointF[p.Count];
        double area=0;
        for(int i=0;i<p.Count;i++) {
            double[] v=p[i];
            if(v[3]<=0) return null;
            result[i]=new PointF((float)(480*(1+v[0]/v[3])),(float)(270*(1-v[1]/v[3])));
            if(i>1) area+=Math.Abs((result[i-1].X-result[0].X)*(result[i].Y-result[0].Y)-
                (result[i-1].Y-result[0].Y)*(result[i].X-result[0].X));
        }
        return area>0 ? result : null;
    }
    static List<PointF[]> Triangles(Hit h) {
        var b=h.Page; var f=h.Fields;
        int stride=I(b,28),count=I(b,36),faces=0,last=0;
        if(U(b,8)!=Id(f[3]) || U(b,16)!=Id(f[4])) return null;
        Require(I(b,24)==128 && stride>=20 && stride<=248 && stride%4==0 && I(b,32)==512);
        for(int i=0;i<128;i++) if((b[40+i/8]&(1<<(i%8)))!=0) { last=i+1; faces++; }
        // The indirect draw retains zero slots up to its final active face.
        Require(count>0 && count==faces*3);
        if(Number(f[8])!=(ulong)(last*3)) return null;
        int start=(64+2*count+3)&~3;
        Require(start+128*stride==b.Length);
        for(int i=64+2*count;i<start;i++) Require(b[i]==0);
        bool[] used=new bool[128];
        var polygons=new List<PointF[]>();
        var points=new List<double[]>();
        for(int i=0;i<count;i++) {
            int index=BitConverter.ToUInt16(b,64+i*2);
            Require(index<128);
            used[index]=true;
            var p=new double[4];
            for(int j=0;j<4;j++) {
                p[j]=BitConverter.ToSingle(b,start+stride*index+j*4);
                Require(!Double.IsInfinity(p[j]) && !Double.IsNaN(p[j]));
            }
            points.Add(p);
            if(points.Count==3) {
                var poly=Project(points);
                if(poly!=null) polygons.Add(poly);
                points.Clear();
            }
        }
        for(int i=0;i<128;i++) if(!used[i]) for(int k=0;k<stride;k++) Require(b[start+stride*i+k]==0);
        return polygons;
    }
    public static string Render(string source,string dir,string temp) {
        var events=new HashSet<string>();
        var ambiguous=new HashSet<string>();
        var requests=new List<Hit>();
        var hits=new Dictionary<ulong,Hit>();
        using(var stream=File.OpenRead(source)) {
            Require(stream.Length>0 && stream.Length<=4194304);
            stream.Seek(-1,SeekOrigin.End);
            Require(stream.ReadByte()==10);
            stream.Position=0;
            using(var reader=new StreamReader(stream)) {
                Require(reader.ReadLine()==Header);
                var format=new Regex(@"\A[1-9][0-9]{12},[0-9]{1,20},(?:[0-9a-f]{16},){3}[0-3],(?:Live|Empty|Stored|Late|Attributes|Invalid),[0-9a-f]{16},[0-9]{1,10},[0-9]{1,13},[0-9]{1,18},[0-9]{1,18}\z");
                string line;
                int n=0;
                while((line=reader.ReadLine())!=null) {
                    Require(++n<=16384 && line.Length<=256 && format.IsMatch(line));
                    string[] f=line.Split(',');
                    Require(f.Length==12);
                    string key=String.Join(",",f,0,5);
                    if(!events.Add(key)) ambiguous.Add(key);
                    if(f[6]!="Stored" || (f[5]!="1" && f[5]!="2") || Number(f[9])==0 ||
                        Number(f[10])==0 || Number(f[11])==0 || Number(f[10])>Number(f[11])) continue;
                    ulong stamp=Id(f[7]);
                    if(Number(f[0])==0 || Number(f[1])==0 || Id(f[2])==0 || Id(f[3])==0 || Id(f[4])==0 ||
                        stamp==0 || Number(f[8])==0 || Number(f[8])>384 || Number(f[8])%3!=0) continue;
                    if(requests.Count>=128) continue;
                    Hit h=new Hit { Fields=f,Identity=key };
                    requests.Add(h);
                    if(!hits.ContainsKey(stamp)) hits.Add(stamp,h);
                }
            }
        }
        return ProjectVerified(requests,hits,ambiguous,dir,temp,"Indirect");
    }
    // Called only by Direct.ps1 after matching both receipt rows, validating
    // the manual window and rejecting conflicting IDs. Never infer an offer.
    public static string Direct(string[] lines,string dir,string temp) {
        Require(lines.Length>0 && lines.Length<=128);
        var requests=new List<Hit>();
        var hits=new Dictionary<ulong,Hit>();
        var events=new HashSet<string>();
        foreach(string line in lines) {
            var r=line.Split(',');
            Require(r.Length==13 && r[3]=="Verified" && events.Add(r[2]));
            ulong stamp=Id(r[7]);
            if(Number(r[0])==0 || Number(r[1])==0 || Number(r[2])==0 || Id(r[4])==0 || Id(r[5])==0 ||
                stamp==0 || Number(r[10])==0 || Number(r[11])==0 || Number(r[11])>Number(r[12])) continue;
            string[] f={r[0],r[1],r[2],r[4],r[5],r[8],r[3],r[7],r[9],r[10],r[11],r[12]};
            var h=new Hit{ Fields=f,Identity=r[2],ExpectedStride=checked((int)Number(r[6])) };
            requests.Add(h);
            if(!hits.ContainsKey(stamp)) hits.Add(stamp,h);
        }
        return ProjectVerified(requests,hits,new HashSet<string>(),dir,temp,"Direct");
    }
    static string ProjectVerified(List<Hit> requests,Dictionary<ulong,Hit> hits,HashSet<string> ambiguous,
                                  string dir,string temp,string kind) {
        if(requests.Count==0) return null;
        int rows=0;
        Scan(Path.Combine(dir,"pc-proof35.local"),32L<<20,hits,ref rows);
        Scan(Path.Combine(dir,"pc-proof37.local"),320L<<20,hits,ref rows);
        foreach(var h in requests) {
            if(ambiguous.Contains(h.Identity)) continue;
            var f=h.Fields;
            var record=hits[Id(f[7])];
            if(record.Matches!=1 || (kind=="Direct" && I(record.Page,28)!=h.ExpectedStride)) continue;
            h.Page=record.Page;
            var polys=Triangles(h);
            if(polys==null || polys.Count==0) continue;
            using(var image=new Bitmap(960,636))
            using(var g=Graphics.FromImage(image))
            using(var fill=new SolidBrush(Color.FromArgb(52,225,141)))
            using(var edge=new Pen(Color.FromArgb(12,128,85)))
            using(var font=new Font(FontFamily.GenericSansSerif,12))
            using(var title=new Font(FontFamily.GenericSansSerif,13,FontStyle.Bold)) {
                g.Clear(Color.FromArgb(16,24,33));
                g.SetClip(new Rectangle(0,0,960,540));
                foreach(var p in polys) { g.FillPolygon(fill,p); g.DrawPolygon(edge,p); }
                g.ResetClip();
                g.FillRectangle(Brushes.Black,0,540,960,96);
                g.DrawString("Patrick 58   /   "+kind+" stored draw with passing depth samples   /   Triangle projection",title,Brushes.White,16,550);
                string when=new DateTime(1970,1,1).AddMilliseconds(Number(f[0])).ToString("yyyy-MM-dd HH:mm:ss",CultureInfo.InvariantCulture);
                g.DrawString(when+" UTC     Stamp "+f[7]+"     Epoch "+f[1]+"     Passed samples "+f[9],font,fill,16,579);
                g.DrawString("Projected triangles before occlusion. Screenshot, visible pixel coverage and road identity unavailable.",font,Brushes.LightGray,16,606);
                using(var result=new FileStream(temp,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
                    image.Save(result,ImageFormat.Png); result.Flush(true);
                }
            }
            return f[7];
        }
        return null;
    }
}
}
