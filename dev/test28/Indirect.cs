using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test28 {
// Arguments are observed before the grouped preparation shader clips them.
// Writer names denote overlapping candidate UAVs on the recording list.
// Neither the overlap nor a repeated dispatch size authorizes a replay.
public static class Indirect {
    const string Header="UtcMs,Epoch,Mesh,Pixel,Direct,Groups,Cap,RawX,Check,Path,Row,Writer,Shape,LiveBody,InputId";
    const string Output="Segment,Mesh,Pixel,Kind,Writer,Samples,Epochs,Nonempty,Groups,InputIdSamples,DistinctInputIds,VerifiedX,VerifiedNonemptyX,VerifiedGroups,ExactX,ClampedX,OversizeX,MissingX,RawGroups,DistinctRawX,Single,Multi,FixedWidth,NoBank,Miss,Local,DistinctRows,BeyondTop2,Visible,AuthorizesReplay";
    const string Absent="0000000000000000";
    static readonly CultureInfo Inv=CultureInfo.InvariantCulture;
    static readonly Regex Hex=new Regex(@"\A[0-9a-f]{16}\z");

    sealed class Bucket {
        public readonly HashSet<string> Epochs=new HashSet<string>(), Inputs=new HashSet<string>();
        public readonly HashSet<int> Original=new HashSet<int>(), Rows=new HashSet<int>();
        public int Samples, Nonempty, Groups, InputIdSamples, Verified, WithWork, VerifiedGroups;
        public int Exact, Clamped, Oversize, Missing, Single, Multi, Fixed, NoBank, Miss, Local, Beyond, Visible;
        public long RawGroups;
        public string Format(string key) {
            return key+","+String.Join(",",new object[]{Samples,Epochs.Count,Nonempty,Groups,InputIdSamples,
                Inputs.Count,Verified,WithWork,VerifiedGroups,Exact,Clamped,Oversize,Missing,
                Original.Count==0 ? "" : RawGroups.ToString(Inv),Original.Count,Single,Multi,Fixed,NoBank,
                Miss,Local,Rows.Count,Beyond,Visible,"False"});
        }
    }
    static bool Number(string value,int limit,out int number) {
        return Int32.TryParse(value,NumberStyles.None,Inv,out number) && number>=0 &&
               number<=limit && value==number.ToString(Inv);
    }
    public static string Run(string source,string result,string segment,long start) {
        if (!Regex.IsMatch(segment,@"\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z") ||
            new FileInfo(source).Length>12*1024*1024 || start<1000000000000L || start>9999999999999L) return null;
        var bins=new SortedDictionary<string,Bucket>(StringComparer.Ordinal);
        int count=0, verified=0, active=0, writer=0, local=0, fixedCount=0, clipped=0;
        using (var reader=File.OpenText(source)) {
            if (reader.ReadLine()!=Header) return null;
            string line;
            while ((line=reader.ReadLine())!=null) {
                if (++count>32768 || line.Length>320) return null;
                var f=line.Split(',');
                long time;
                if (f.Length!=15 || f[0].Length!=13 || !Int64.TryParse(f[0],NumberStyles.None,Inv,out time)) return null;
                if (time<start || time>=start+180000L) continue;
                int groups,cap,raw=0,row=0;
                ulong epoch;
                if (!UInt64.TryParse(f[1],NumberStyles.None,Inv,out epoch) || f[1]!=epoch.ToString(Inv) ||
                    !Hex.IsMatch(f[2]) || !Hex.IsMatch(f[3]) || (f[4]!="1" && f[4]!="0") ||
                    !Number(f[5],4096,out groups) || !Number(f[6],4096,out cap) || cap==0 || groups>cap ||
                    !Hex.IsMatch(f[11]) || (f[12]!="-" && !Hex.IsMatch(f[12])) ||
                    (f[13]!="-" && (!Hex.IsMatch(f[13]) || f[12]=="-")) || !Hex.IsMatch(f[14])) return null;

                bool direct=f[4]=="1", visible=f[12]!="-", hasWriter=f[11]!=Absent;
                string check=f[8],path=f[9];
                if ((check=="Exact" || check=="Clamped") ? !Number(f[7],65535,out raw) : f[7]!="") return null;
                if (path=="Local" ? !Number(f[10],32767,out row) : f[10]!="") return null;
                if (groups==0 && visible) return null;
                if (direct) {
                    if (check!="Direct" || path!="Direct" || groups==0 || hasWriter) return null;
                } else if (check=="NoWitness") {
                    if (path!="FixedWidth") return null;
                } else {
                    if (check=="Oversize") {
                        if (groups!=0) return null;
                    } else if (check!=(raw>cap ? "Clamped" : "Exact") || Math.Min(raw,cap)!=groups) return null;
                    if (groups==0 ? path!="Empty" : groups>1 ? path!="Multi" :
                        path!="NoBank" && path!="Miss" && (path!="Local" || !visible)) return null;
                }

                string key=segment+","+f[2]+","+f[3]+","+(direct ? "Direct" : "Indirect")+","+f[11];
                Bucket b;
                if (!bins.TryGetValue(key,out b)) bins.Add(key,b=new Bucket());
                b.Samples++;
                b.Epochs.Add(f[1]);
                b.Groups+=groups;
                if (visible) b.Visible++;
                if (f[14]!=Absent) { b.InputIdSamples++; b.Inputs.Add(f[14]); }
                if (groups>0) { b.Nonempty++; if (groups==1) b.Single++; else b.Multi++; }
                if (direct) continue;
                if (check=="NoWitness") { b.Missing++; b.Fixed++; fixedCount++; continue; }
                verified++;
                b.Verified++;
                b.VerifiedGroups+=groups;
                if (groups!=0) {
                    active++; b.WithWork++;
                    if (hasWriter) writer++;
                }
                if (check=="Oversize") b.Oversize++;
                else {
                    b.RawGroups+=raw;
                    b.Original.Add(raw);
                    if (check=="Clamped") { b.Clamped++; clipped++; } else b.Exact++;
                }
                if (path=="NoBank") b.NoBank++;
                if (path=="Miss") b.Miss++;
                if (path=="Local") {
                    local++; b.Local++; b.Rows.Add(row);
                    if (row>=2) b.Beyond++;
                }
            }
        }
        if (bins.Count==0) return "";
        using (var w=new StreamWriter(result,false,new UTF8Encoding(false))) {
            w.WriteLine(Output);
            foreach (var item in bins) w.WriteLine(item.Value.Format(item.Key));
        }
        return String.Format(Inv,
            "GPU X checks {0}    Nonempty {1}    With writer candidate {2}    Clamped {3}    Local index {4}    Fixed width without X {5}",
            verified,active,writer,clipped,local,fixedCount);
    }
}
}
