// Compare first-group fingerprints. Neither equality nor recurrence establishes
// an object's identity, an immutable input, or a replayable dispatch.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test25 {
public static class Discovery {
    const int MaxRows = 32768;
    const string Header = "UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local,FullPage,Source";
    const string Hex = "[a-f0-9]{16}";
    static readonly Regex Tile = new Regex(@"\A[0-9]{13},[0-9]{1,18}," + Hex + "," + Hex +
        @",[01],[0-9]{1,10},[0-9]{1,10},[0-9]{1,3},[01],[0-9]{1,3},(?:" + Hex + "|-),(?:" + Hex +
        @"|-),[0-9]{1,10},[0-9]{1,3},[01],[01],[01]\z");
    static readonly Regex Key = new Regex(@"\A" + Hex + "," + Hex +
        @",[01],[0-9]{1,10},[0-9]{1,3},[01],[0-9]{1,3}," + Hex + ",(?:" + Hex + @"|-),[0-9]{1,10}\z");
    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;

    sealed class Snapshot {
        public long Start;
        public string Segment;
        public HashSet<string> Keys = new HashSet<string>(StringComparer.Ordinal);

        public void Append(StringBuilder text) {
            text.AppendFormat(Inv,"{0},{1},{2}\n",Start,Segment,Keys.Count);
            List<string> keys = new List<string>(Keys);
            keys.Sort(StringComparer.Ordinal);
            foreach (string key in keys) text.Append(key).Append('\n');
        }
    }

    static string Digest(string text) {
        using (SHA256 sha = SHA256.Create()) {
            return Convert.ToBase64String(sha.ComputeHash(Encoding.ASCII.GetBytes(text)));
        }
    }

    // One checksummed index with the latest drive and its predecessor.
    // Re-running a report can still compare against its original predecessor.
    static List<Snapshot> Load(string path,string native) {
        if (!File.Exists(path) || new FileInfo(path).Length > 10*1024*1024) return null;
        string raw = File.ReadAllText(path,Encoding.ASCII);
        if (raw.Length < 46 || raw[44]!='\n') return null;
        string body = raw.Substring(45);
        if (Digest(body)!=raw.Substring(0,44)) return null;
        List<Snapshot> drives = new List<Snapshot>();
        using (StringReader reader = new StringReader(body)) {
            if (reader.ReadLine()!="P24D1,"+native) return null;
            string line;
            while ((line=reader.ReadLine())!=null) {
                if (drives.Count==2 || !Regex.IsMatch(line,@"\A[0-9]{13},Manual[0-9]{1,6}-[1-9][0-9]{0,19},[1-9][0-9]{0,4}\z")) return null;
                string[] r=line.Split(',');
                Snapshot snap = new Snapshot {Start=long.Parse(r[0],Inv),Segment=r[1]};
                int n=int.Parse(r[2],Inv);
                if (n>MaxRows || (drives.Count!=0 &&
                    (snap.Start+180000>drives[0].Start || snap.Segment==drives[0].Segment))) return null;
                for (int i=0;i<n;i++) {
                    string key=reader.ReadLine();
                    if (key==null || key.Length>144 || !Key.IsMatch(key) || !snap.Keys.Add(key)) return null;
                }
                drives.Add(snap);
            }
        }
        return drives.Count==0 ? null : drives;
    }

    static void Publish(string path,string native,Snapshot current,Snapshot prior) {
        StringBuilder text = new StringBuilder("P24D1,"+native+"\n");
        current.Append(text);
        if (prior!=null) prior.Append(text);
        string body=text.ToString();
        string temp=path+"."+Guid.NewGuid().ToString("N");
        using (FileStream file = new FileStream(temp,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
            byte[] bytes=Encoding.ASCII.GetBytes(Digest(body)+"\n"+body);
            file.Write(bytes,0,bytes.Length);
        }
        try {
            if (File.Exists(path)) File.Replace(temp,path,null);
            else File.Move(temp,path);
        } finally { if (File.Exists(temp)) File.Delete(temp); }
    }

    sealed class Counts {
        public int Visible,Indirect,Complete,SameShape,SameShapeGroups,SameBody,SameBodyGroups,SameBodySingle,SingleIndirect,SingleRepeat,SingleMatched;
        public const string Names = "VisibleSamples,IndirectSamples,CompleteBodies,PriorShapeSamples,PriorShapeSameGroups,PriorBodySamples,PriorBodySameGroups,PriorBodySingleDirect,IndirectSingle,PriorBodySingleIndirect,IndirectSinglePatternMatches";
        public override string ToString() {
            return String.Format(Inv,"{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10}",Visible,Indirect,Complete,SameShape,SameShapeGroups,SameBody,SameBodyGroups,SameBodySingle,SingleIndirect,SingleRepeat,SingleMatched);
        }
        public void Add(Counts c) {
            Visible+=c.Visible; Indirect+=c.Indirect; Complete+=c.Complete;
            SameShape+=c.SameShape; SameShapeGroups+=c.SameShapeGroups;
            SameBody+=c.SameBody; SameBodyGroups+=c.SameBodyGroups; SameBodySingle+=c.SameBodySingle;
            SingleIndirect+=c.SingleIndirect; SingleRepeat+=c.SingleRepeat; SingleMatched+=c.SingleMatched;
        }
    }

    public static void Run(string path,string index,string summary,string pairs,string native,string segment,long start) {
        List<Snapshot> history = Load(index,native);
        Snapshot current=new Snapshot { Start=start,Segment=segment };
        Snapshot prior=null;
        bool advance=true;
        if (history!=null) {
            Snapshot latest=history[0];
            advance = start>=latest.Start+180000 && segment!=latest.Segment &&
                (history.Count==1 || segment!=history[1].Segment);
            if (advance) prior=latest;
            else if (start==latest.Start && segment==latest.Segment && history.Count==2) prior=history[1];
        }
        HashSet<string> shapes=new HashSet<string>(), shapedGroups=new HashSet<string>(), bodies=new HashSet<string>();
        if (prior!=null) foreach (string key in prior.Keys) {
            int split=key.LastIndexOf(',');
            string body=key.Substring(0,split);
            string shape=body.Substring(0,body.LastIndexOf(','));
            shapes.Add(shape);
            shapedGroups.Add(shape+key.Substring(split));
            if (!body.EndsWith(",-",StringComparison.Ordinal)) bodies.Add(body);
        }
        Dictionary<string,Counts> rows=new Dictionary<string,Counts>(StringComparer.Ordinal);
        HashSet<string> uniqueShapes=new HashSet<string>(), uniqueBodies=new HashSet<string>();
        HashSet<int> seconds=new HashSet<int>();
        int lines=0, inside=0, mismatched=0, rejected=0, sharedShapes=0, sharedBodies=0;
        using (StreamReader reader=File.OpenText(path)) {
            if (reader.ReadLine()!=Header) return;
            string line;
            while ((line=reader.ReadLine())!=null) {
                if (++lines>MaxRows) return;
                if (line.Length>256 || !Tile.IsMatch(line)) { rejected++; continue; }
                string[] r=line.Split(',');
                long ms=long.Parse(r[0],Inv);
                if (ms<start || ms>=start+180000) continue;
                inside++;
                long groups=long.Parse(r[5],Inv), bytes=long.Parse(r[6],Inv), mask=long.Parse(r[12],Inv);
                int verts=int.Parse(r[7],Inv), faces=int.Parse(r[9],Inv), bad=int.Parse(r[13],Inv);
                bool complete=r[11]!="-", direct=r[4]=="1";
                if (groups>uint.MaxValue || bytes<512 || bytes>uint.MaxValue || mask>uint.MaxValue ||
                    verts<1 || verts>128 || faces>128 || bad>128 || (groups==0 && (faces+bad+mask!=0)) ||
                    (faces==0)!=(r[10]=="-") || (complete && (faces==0 || bytes>32768)) ||
                    (mask!=0 && r[14]!="1") || (r[15]=="1")!=(mask!=0 && bad==0 && faces!=0) ||
                    (r[16]=="1" && (!direct || groups!=1))) { rejected++; continue; }
                if (bad!=0) { mismatched++; continue; }
                if (faces==0) continue;
                seconds.Add((int)((ms-start)/1000));
                string pair=r[2]+","+r[3];
                string shape=pair+","+r[4]+","+r[6]+","+r[7]+","+r[8]+","+r[9]+","+r[10];
                string body=shape+","+r[11];
                string full=body+","+r[5];
                current.Keys.Add(full);
                Counts c;
                if (!rows.TryGetValue(pair,out c)) rows.Add(pair,c=new Counts());
                c.Visible++;
                if (!direct) c.Indirect++;
                if (!direct && groups==1) {
                    c.SingleIndirect++;
                    if (r[15]=="1") c.SingleMatched++;
                }
                bool matched=shapes.Contains(shape);
                if (uniqueShapes.Add(shape) && matched) sharedShapes++;
                if (matched) c.SameShape++;
                if (shapedGroups.Contains(shape+","+r[5])) c.SameShapeGroups++;
                if (!complete) continue;
                c.Complete++;
                matched=bodies.Contains(body);
                if (uniqueBodies.Add(body) && matched) sharedBodies++;
                if (matched) c.SameBody++;
                if (prior!=null && prior.Keys.Contains(full)) {
                    c.SameBodyGroups++;
                    if (direct && groups==1) c.SameBodySingle++;
                    if (!direct && groups==1) c.SingleRepeat++;
                }
            }
        }
        if (rows.Count==0) return;
        List<string> ranked=new List<string>(rows.Keys);
        ranked.Sort(delegate(string a,string b) {
            int order=rows[b].SameBodyGroups.CompareTo(rows[a].SameBodyGroups);
            if (order==0) order=rows[b].SameBody.CompareTo(rows[a].SameBody);
            if (order==0) order=rows[b].SameShapeGroups.CompareTo(rows[a].SameShapeGroups);
            if (order==0) order=rows[b].Visible.CompareTo(rows[a].Visible);
            return order==0 ? String.CompareOrdinal(a,b) : order;
        });
        Counts total=new Counts();
        string prefix=segment+","+(prior==null ? "" : prior.Segment)+",";
        using (StreamWriter writer=new StreamWriter(pairs,false,Encoding.ASCII)) {
            writer.WriteLine("Segment,PreviousSegment,Mesh,Pixel,"+Counts.Names+",AuthorizesReplay");
            foreach (string pair in ranked) {
                total.Add(rows[pair]);
                writer.WriteLine(prefix+pair+","+rows[pair]+",False");
            }
        }
        bool publish=advance && rejected==0 && lines<MaxRows;
        if (publish) Publish(index,native,current,prior);
        using (StreamWriter writer=new StreamWriter(summary,false,Encoding.ASCII)) {
            writer.WriteLine("Segment,PreviousSegment,Scope,Comparing,WindowSamples,VisibleSeconds,MismatchSamples,RejectedRows,AtCap,Pairs,"+
                Counts.Names+",DistinctShapes,SharedShapes,DistinctBodies,SharedBodies,AuthorizesReplay");
            writer.WriteLine(prefix+String.Format(Inv,"First group only,{0},{1},{2},{3},{4},{5},{6},{7},{8},{9},{10},{11},False",
                prior!=null,inside,seconds.Count,mismatched,rejected,lines==MaxRows,rows.Count,total,uniqueShapes.Count,sharedShapes,uniqueBodies.Count,sharedBodies));
        }
    }
}
}
