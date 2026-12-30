using System;
using System.IO;
using System.Collections.Generic;

namespace Patrick.Test55 {
    // Visual triage only. Positions can come from shadow maps, decals or a
    // different projection. This code never changes a page or a draw.
    public static class Roads {
        public sealed class Summary {
            public string Mesh { get; set; }
            public string Pixel { get; set; }
            public int Stride { get; set; }
            public int Records { get; set; }
            public int Projectable { get; set; }
            public int CenterHits { get; set; }
            public int BroadSurfaces { get; set; }
            public int BroadReplayFormat { get; set; }
            public int UniqueCenterKeys { get; set; }
            public int PriorCenterKeys { get; set; }
            public int PriorBroadKeys { get; set; }
            public int PriorBroadReplayKeys { get; set; }
            public int PeakGridHits { get; set; }
            public bool ConfirmedRoad { get { return false; } }
        }
        struct Vertex { public double X,Y,Q; }
        static int Int(byte[] b,int offset) { return BitConverter.ToInt32(b,offset); }
        static void Require(bool x) { if(!x) throw new InvalidDataException("Invalid local vertex record."); }
        static bool Finite(float f) { return !Single.IsNaN(f) && !Single.IsInfinity(f); }
        // Only new center hits are retained in memory. Normalize away the
        // position stream and checksum. Compare all remaining bytes including
        // the two shader IDs, face slots, ordered indices and attribute data.
        // No new-to-new match can count as a return from an earlier drive.
        sealed class KeyComparer : IEqualityComparer<byte[]> {
            public int GetHashCode(byte[] b) {
                uint h=2166136261u;
                foreach(byte word in b) h=unchecked((h^word)*16777619u);
                return unchecked((int)h);
            }
            public bool Equals(byte[] a,byte[] b) {
                if(a.Length!=b.Length) return false;
                for(int i=0;i<a.Length;i++) if(a[i]!=b[i]) return false;
                return true;
            }
        }
        sealed class Hit {
            public Summary Owner;
            public bool Broad,Replay,Prior,PriorBroad;
        }
        static void Inspect(byte[] b,Dictionary<string,Summary> rows,Dictionary<byte[],Hit> hitsByKey,bool earlier) {
            Require(b[0]==80 && b[1]==51 && b[2]==53 && b[3]==71 && Int(b,4)==b.Length);
            ulong stamp=14695981039346656037UL;
            for(int i=0;i<b.Length;i++) if(i<56 || i>=64) stamp=unchecked((stamp^b[i])*1099511628211UL);
            Require(BitConverter.ToUInt64(b,56)==stamp);
            int n=Int(b,24), stride=Int(b,28), pos=Int(b,32), count=Int(b,36);
            Require(n>=1 && n<=128 && stride>=16 && stride<=256 && stride%4==0 &&
                    pos>=512 && pos<=512+stride-16 && pos%4==0 && count>=3 && count<=384);
            int tris=0;
            for(int i=40;i<56;i++) for(int x=b[i];x!=0;x&=x-1) tris++;
            Require(count==3*tris);
            int start=(64+count*2+3)&~3;
            Require(start+n*stride==b.Length);
            ulong mesh=BitConverter.ToUInt64(b,8), pixel=BitConverter.ToUInt64(b,16);
            Require(mesh!=0 && pixel!=0);
            string key=mesh.ToString("x16")+pixel.ToString("x16")+stride;
            Summary line;
            if(!rows.TryGetValue(key,out line)) {
                if(earlier) return;
                line=new Summary { Mesh=mesh.ToString("x16"), Pixel=pixel.ToString("x16"), Stride=stride };
                rows.Add(key,line);
            }
            if(!earlier) line.Records++;
            Vertex[] v=new Vertex[n];
            for(int i=0;i<n;i++) {
                int p=start+i*stride+pos-512;
                float x=BitConverter.ToSingle(b,p),y=BitConverter.ToSingle(b,p+4);
                float z=BitConverter.ToSingle(b,p+8),w=BitConverter.ToSingle(b,p+12);
                if(!Finite(x)||!Finite(y)||!Finite(z)||!Finite(w)||w<0.0001||z<0||z>w) continue;
                double q=1.0/w;
                if(Math.Abs(x*q)>8 || Math.Abs(y*q)>8) continue;
                v[i]=new Vertex { X=x*q, Y=y*q, Q=q };
            }
            // Sample the lower center in normalized device coordinates. A
            // 5x5 grid, perspective variation and continuity reject many
            // small fragments and constant-W overlays. No depth occlusion test.
            bool visible=false;
            double[] grid=new double[25];
            for(int i=64;i<64+count*2;i+=6) {
                int j=BitConverter.ToUInt16(b,i),k=BitConverter.ToUInt16(b,i+2),l=BitConverter.ToUInt16(b,i+4);
                Require(j<n && k<n && l<n);
                Vertex a=v[j],c=v[k],d=v[l];
                if(a.Q==0 || c.Q==0 || d.Q==0) continue;
                double den=(c.Y-d.Y)*(a.X-d.X)+(d.X-c.X)*(a.Y-d.Y);
                if(Math.Abs(den)<1e-8) continue;
                visible=true;
                if(Math.Min(a.Y,Math.Min(c.Y,d.Y))>-.2 || Math.Max(a.Y,Math.Max(c.Y,d.Y))<-.8) continue;
                for(int jg=0;jg<25;jg++) {
                    double x=(jg%5-2)*.18-d.X,y=-.2-.15*(jg/5)-d.Y;
                    double u=((c.Y-d.Y)*x+(d.X-c.X)*y)/den;
                    double t=((d.Y-a.Y)*x+(a.X-d.X)*y)/den;
                    if(u>=-1e-6 && t>=-1e-6 && u+t<=1.000001)
                        grid[jg]=Math.Max(grid[jg],u*a.Q+t*c.Q+(1-u-t)*d.Q);
                }
            }
            if(!earlier && visible) line.Projectable++;
            int hits=0,wide=0,slope=0;
            for(int y=0;y<5;y++) {
                int j=5*y;
                if(grid[j+1]>0 && grid[j+2]>0 && grid[j+3]>0) wide++;
                if(y>0 && grid[j-3]>0 && grid[j+2]>grid[j-3]*1.01 && grid[j+2]<grid[j-3]*4) slope++;
                for(int x=0;x<5;x++) if(grid[j+x]>0) hits++;
            }
            if(!earlier) line.PeakGridHits=Math.Max(line.PeakGridHits,hits);
            if(grid[12]<=0) return;
            bool broad=wide>=2 && slope>=2;
            bool replay=n==128 && stride>=20 && stride<=248 && pos==512;
            if(!earlier) {
                line.CenterHits++;
                if(broad) line.BroadSurfaces++;
                if(broad && replay) line.BroadReplayFormat++;
            }
            if(stride==16) return;
            Array.Clear(b,56,8);
            for(int i=0;i<n;i++) Array.Clear(b,start+i*stride+pos-512,16);
            Hit item;
            if(!hitsByKey.TryGetValue(b,out item)) {
                if(earlier) return;
                item=new Hit { Owner=line,Replay=replay };
                hitsByKey.Add(b,item);
            }
            if(earlier) {
                item.Prior=true;
                item.PriorBroad|=broad;
            } else item.Broad|=broad;
        }
        static void Scan(BinaryReader reader,long lo,long hi,int limit,Dictionary<string,Summary> rows,
                         Dictionary<byte[],Hit> hitsByKey,bool earlier) {
            Stream fs=reader.BaseStream;
            fs.Position=lo;
            int n=0;
            while(fs.Position<hi) {
                Require(++n<=limit && hi-fs.Position>=64);
                fs.Position+=4;
                int bytes=reader.ReadInt32();
                fs.Position-=8;
                Require(bytes>=64 && bytes<=33600 && bytes<=hi-fs.Position);
                byte[] b=reader.ReadBytes(bytes);
                Require(b.Length==bytes);
                Inspect(b,rows,hitsByKey,earlier);
            }
        }
        public static Summary[] Read(string path,long start) {
            Require(BitConverter.IsLittleEndian && start>=0);
            Dictionary<string,Summary> rows=new Dictionary<string,Summary>();
            using(FileStream fs=new FileStream(path,FileMode.Open,FileAccess.Read,FileShare.Read))
            using(BinaryReader reader=new BinaryReader(fs)) {
                Require(fs.Length<=320L*1024*1024 && start<=fs.Length && fs.Length-start<=64L*1024*1024);
                var byKey=new Dictionary<byte[],Hit>(new KeyComparer());
                Scan(reader,start,fs.Length,8192,rows,byKey,false);
                if(byKey.Count>0 && start>0) Scan(reader,0,start,32768,rows,byKey,true);
                foreach(Hit h in byKey.Values) {
                    h.Owner.UniqueCenterKeys++;
                    if(h.Prior) h.Owner.PriorCenterKeys++;
                    if(!h.Broad || !h.PriorBroad) continue;
                    h.Owner.PriorBroadKeys++;
                    if(h.Replay) h.Owner.PriorBroadReplayKeys++;
                }
            }
            return new List<Summary>(rows.Values).ToArray();
        }
    }
}
