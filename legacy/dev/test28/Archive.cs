// Read-only, before Bake. Compare the launch inventory with this drive.
// Only ranks, counts and layout dimensions leave the private cache.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test28 {
public static class Archive {
    const int Size = 448; // P24T header and 384 one-based triangle indices
    const string Header = "UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local,FullPage,Source";
    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;
    static readonly Regex Tile = new Regex(@"\A[0-9]{13},[0-9]{1,20},[a-f0-9]{16},[a-f0-9]{16},[01],[0-9]{1,10}," +
        @"[0-9]{1,10},[0-9]{1,3},[01],[0-9]{1,3},(?:[a-f0-9]{16}|-),(?:[a-f0-9]{16}|-),[0-9]{1,10},[0-9]{1,3},[01],[01],[01]\z");
    static void Check(bool ok) {
        if (!ok) throw new InvalidDataException("Inconsistent Test 28 archive or study. No rank comparison.");
    }
    static long SizeOf(string path) {
        FileInfo info = new FileInfo(path);
        Check(info.Exists && (info.Attributes & FileAttributes.ReparsePoint)==0);
        return info.Length;
    }
    static byte[] Read(string path,int rows) {
        long n=SizeOf(path);
        Check(n<=rows*Size && n%Size==0);
        byte[] data=File.ReadAllBytes(path);
        Check(data.Length==n);
        return data;
    }

    // Each char holds one integer. Ordinal comparison therefore gives
    // native lexicographic order on (vertices, stride, position, ids).
    static string Page(byte[] b,int at,out int live) {
        Check(at<=b.Length-Size && BitConverter.ToUInt32(b,at)==0x54343250U &&
            BitConverter.ToUInt32(b,at+4)==384 && BitConverter.ToUInt32(b,at+20)==0 &&
            BitConverter.ToUInt32(b,at+44)>0);
        ulong sum=14695981039346656037UL;
        for (int k=0;k<Size;k++) if (k<56 || k>=64)
            sum=unchecked((sum^b[at+k])*1099511628211UL);
        Check(sum==BitConverter.ToUInt64(b,at+56));
        char[] page=new char[387];
        for (int i=0;i<3;i++) {
            uint x=BitConverter.ToUInt32(b,at+8+i*4);
            Check(i==0 ? x>=1 && x<=128 : x<=32768);
            page[i]=(char)x;
        }
        live=0;
        for (int i=0;i<384;i++) {
            byte id=b[at+64+i];
            Check(id<=page[0] && (i%3==0 || (id==0)==(page[2+i]==0)));
            if (i%3==0 && id!=0) live++;
            page[3+i]=(char)id;
        }
        Check(live>0);
        return new string(page);
    }
    sealed class Entry {
        public string Key;
        public int Rank, Live, Lookup;
        public uint Hash;
        public long Weight;
    }
    // Reconstruct the bounded lookup in static24::append26 from the ranked
    // private pages. Identical hashes with different indices are NOT hits.
    // The shader picks the first matching hash and layout, then checks all
    // indices and falls back if that candidate is wrong.
    static uint LaneHash(string key) {
        unchecked {
            uint sum=0;
            for (int lane=0;lane<32;lane++) {
                uint h=(uint)(lane+1)*0x9e3779b9u;
                for (int i=3+lane*12;i<15+lane*12;i+=3) {
                    uint face=(uint)(key[i]|(key[i+1]<<8)|(key[i+2]<<16));
                    h=(h^face)*0x01000193u;
                }
                sum+=h^(h>>16);
            }
            sum^=(uint)key[0]*0x85ebca6bu^(uint)key[1]*0xc2b2ae35u^(uint)key[2];
            return sum^(sum>>16);
        }
    }
    static void Place(List<Entry> sorted) {
        int n=Math.Min(32768,sorted.Count), size=1;
        while (size<4*n) size*=2;
        Entry[] slots=new Entry[size];
        for (int i=0;i<n;i++) {
            Entry entry=sorted[i];
            entry.Hash=LaneHash(entry.Key);
            entry.Lookup=-2; // saturated probe window
            bool shadowed=false;
            for (int step=0;step<12;step++) {
                int pos=(int)((entry.Hash+(uint)step)&(uint)(size-1));
                Entry neighbor=slots[pos];
                if (neighbor==null) {
                    slots[pos]=entry;
                    entry.Lookup=shadowed ? -1 : step+1;
                    break;
                }
                if (neighbor.Hash==entry.Hash && String.CompareOrdinal(neighbor.Key,0,entry.Key,0,3)==0)
                    shadowed=true;
            }
        }
    }
    static Dictionary<string,Entry> Rank(byte[] b) {
        var entries=new Dictionary<string,Entry>(StringComparer.Ordinal);
        for (int at=0;at<b.Length;at+=Size) {
            int live;
            string key=Page(b,at,out live);
            ulong weight=BitConverter.ToUInt64(b,at+48);
            Check(weight>0 && weight<=32768);
            Entry entry;
            if (!entries.TryGetValue(key,out entry))
                entries.Add(key,entry=new Entry { Key=key, Live=live });
            entry.Weight+=(long)weight;
        }
        // Match static24::unpack. Single observations can enter the
        // extended index table. Complete replay still has separate gates.
        var order=new List<Entry>(entries.Values);
        order.Sort(delegate(Entry a,Entry other) {
            int c=other.Weight.CompareTo(a.Weight);
            if (c==0) c=other.Live.CompareTo(a.Live);
            return c==0 ? String.CompareOrdinal(other.Key,a.Key) : c;
        });
        for (int i=0;i<order.Count;i++) order[i].Rank=i+1;
        Place(order);
        return entries;
    }
    public static void Run(string active,string study,string tiles,string output) {
        Match name=Regex.Match(Path.GetFileName(study),@"\Astudy-[0-9]{1,10}-([0-9]{13})\.bin\z");
        Check(BitConverter.IsLittleEndian && name.Success && SizeOf(tiles)<=16*1024*1024);
        var entries=Rank(Read(active,65536));
        byte[] b=Read(study,32768);
        var text=new StringBuilder("Line,Rank,Weight,LayoutStride,PositionOffset,Lookup\r\n");
        var shapes=new Dictionary<string,string>(StringComparer.Ordinal);
        var indices=new Dictionary<string,string>(StringComparer.Ordinal);
        int at=0,n=0;
        // Native capture and tile output share one ordered worker. Refuse
        // partial alignment, unsupported keyed records and ambiguous identities.
        using (var reader=File.OpenText(tiles)) {
            Check(reader.ReadLine()==Header);
            string line;
            while ((line=reader.ReadLine())!=null) {
                Check(++n<=32768 && line.Length<=256 && Tile.IsMatch(line));
                string[] r=line.Split(',');
                uint groups=uint.Parse(r[5],Inv), bytes=uint.Parse(r[6],Inv);
                int faces=int.Parse(r[9],Inv), mismatch=int.Parse(r[13],Inv);
                Check(bytes>=512 && faces<=128 && mismatch<=128 && (groups!=0 || faces==0));
                if (faces==0 || mismatch!=0 || bytes>32768) continue;
                int live;
                string page=Page(b,at,out live);
                Check((at!=0 || r[0]==name.Groups[1].Value) &&
                    r[1]==BitConverter.ToUInt64(b,at+48).ToString(Inv) &&
                    r[2]==BitConverter.ToUInt64(b,at+24).ToString("x16",Inv) &&
                    r[3]==BitConverter.ToUInt64(b,at+32).ToString("x16",Inv) &&
                    BitConverter.ToUInt32(b,at+40)==(r[4]=="1" ? groups : 0U) &&
                    BitConverter.ToUInt32(b,at+44)==groups && int.Parse(r[7],Inv)==page[0] &&
                    page[2]+(page[0]-1)*page[1]+16<=bytes && live==faces &&
                    r[10]!="-" && r[11]!="-" && r[16]=="0");
                string ids=page.Substring(3), prior;
                Check(!shapes.TryGetValue(r[10],out prior) || prior==ids);
                Check(!indices.TryGetValue(ids,out prior) || prior==r[10]);
                shapes[r[10]]=ids;
                indices[ids]=r[10];
                Entry x;
                entries.TryGetValue(page,out x);
                text.AppendFormat(Inv,"{0},{1},{2},{3},{4},{5}\r\n",n,x==null ? 0 : x.Rank,
                    x==null ? 0L : x.Weight,(int)page[1],(int)page[2],x==null ? 0 : x.Lookup);
                at+=Size;
            }
        }
        Check(at!=0 && at==b.Length);
        using (var f=new FileStream(output,FileMode.CreateNew,FileAccess.Write,FileShare.None))
        using (var writer=new StreamWriter(f,Encoding.ASCII)) writer.Write(text.ToString());
    }
}
}
