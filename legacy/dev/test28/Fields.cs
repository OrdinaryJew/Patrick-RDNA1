using System;
using System.Collections.Generic;
using System.IO;
using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test28 {
// Live output of a sampled first group. Even full agreement on all recorded
// fields does not prove input lifetime, identity or a right to skip a draw.
public static class Fields {
    const string Header="UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Stride,PosOffset,LiveFaces,LiveVertices,Shape,Position,Attributes,Primitive,LiveBody,AttributeBytes,PrimitiveBytes";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static readonly Regex Hex=new Regex(@"\A[0-9a-f]{16}\z");
    static readonly Regex Number=new Regex(@"\A[0-9]{1,19}\z");
    sealed class Row {
        public string Id, Pattern, Position, Attributes, Primitive, Body;
        public bool Early;
    }
    sealed class Study {
        public int Samples, Late, Shape, Positions, Aux, Prim, All, ChangingPosition, AuxCount, PrimCount;
        public HashSet<string> Shapes=new HashSet<string>(), P=new HashSet<string>(),
            A=new HashSet<string>(), F=new HashSet<string>(), B=new HashSet<string>();
        public void Train(Row r) {
            Samples++;
            if (!r.Early) return;
            Shapes.Add(r.Pattern);
            P.Add(r.Position);
            if (r.Attributes!=null) A.Add(r.Attributes);
            if (r.Primitive!=null) F.Add(r.Primitive);
            B.Add(r.Body);
        }
        public void Test(Row r) {
            Late++;
            if (!Shapes.Contains(r.Pattern)) return;
            Shape++;
            bool pos=P.Contains(r.Position);
            if (pos) Positions++;
            if (r.Attributes!=null) {
                AuxCount++;
                if (A.Contains(r.Attributes)) {
                    Aux++;
                    if (!pos) ChangingPosition++;
                }
            }
            if (r.Primitive!=null) {
                PrimCount++;
                if (F.Contains(r.Primitive)) Prim++;
            }
            if (B.Contains(r.Body)) All++;
        }
    }
    public static void Run(string path,string output,string segment,long start) {
        var studies=new SortedDictionary<string,Study>(StringComparer.Ordinal);
        var late=new List<Row>();
        int n=0;
        using (StreamReader reader=File.OpenText(path)) {
            if (reader.ReadLine()!=Header) return;
            string line;
            while ((line=reader.ReadLine())!=null) {
                if (++n>=32768 || line.Length>320) return;
                string[] f=line.Split(',');
                if (f.Length!=19 || f[0].Length!=13 || (f[4]!="0" && f[4]!="1")) return;
                for (int i=0;i<19;i++) {
                    if (i==2 || i==3 || (i>=12 && i<=16)) {
                        if (!Hex.IsMatch(f[i]) && !((i==14 || i==15) && f[i]=="-")) return;
                    } else if (!Number.IsMatch(f[i])) return;
                }
                long time=Int64.Parse(f[0],Inv)-start;
                if (time<0 || time>=180000) continue;
                uint groups,bytes,v,stride,pos,faces,used,attrs,prims;
                if (!UInt32.TryParse(f[5],out groups) || groups==0 ||
                    !UInt32.TryParse(f[6],out bytes) || bytes<512 || bytes>32768 ||
                    !UInt32.TryParse(f[7],out v) || v==0 || v>128 ||
                    !UInt32.TryParse(f[8],out stride) || stride<16 || stride>32768 || stride%4!=0 ||
                    !UInt32.TryParse(f[9],out pos) || pos<512 || pos>512+stride-16 || pos%4!=0 ||
                    !UInt32.TryParse(f[10],out faces) || faces<1 || faces>128 ||
                    !UInt32.TryParse(f[11],out used) || used<1 || used>v ||
                    !UInt32.TryParse(f[17],out attrs) || attrs!=used*(stride-16) || (attrs==0)!=(f[14]=="-") ||
                    !UInt32.TryParse(f[18],out prims) || bytes<512+v*stride || (bytes-512-v*stride)%512!=0 ||
                    prims!=faces*((bytes-512-v*stride)/128) || (prims==0)!=(f[15]=="-")) return;
                string id=f[2]+","+f[3]+","+(f[4]=="1" ? "Direct":"Indirect")+(groups==1?"Single":"Multi");
                string key=String.Join(",",f,5,8)+",";
                Row row=new Row {Id=id,Pattern=key, Early=time<90000, Position=key+f[13],Body=key+f[16],
                    Attributes=attrs==0 ? null : key+f[14], Primitive=prims==0 ? null : key+f[15]};
                Study study;
                if (!studies.TryGetValue(id,out study)) studies.Add(id,study=new Study());
                study.Train(row);
                if (!row.Early) late.Add(row);
            }
        }
        if (studies.Count==0) return;
        foreach (Row row in late) studies[row.Id].Test(row);
        using (StreamWriter w=new StreamWriter(output,false,Encoding.ASCII)) {
            w.WriteLine("Segment,Mesh,Pixel,Scope,Samples,First90,Last90,PriorPattern,SamePositions,WithAttributes,SameAttributes,SameAttributesNewPosition,WithPrimitive,SamePrimitive,SameLiveBody,AuthorizesReplay");
            foreach (var entry in studies) {
                Study d=entry.Value;
                w.WriteLine(String.Format(Inv,"{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},{12},False",
                    segment,entry.Key,d.Samples,d.Samples-d.Late,d.Late,d.Shape,d.Positions,
                    d.AuxCount,d.Aux,d.ChangingPosition,d.PrimCount,d.Prim,d.All));
            }
        }
    }
}
}
