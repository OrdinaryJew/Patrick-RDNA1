using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;

namespace Patrick.Test36 {
    public sealed class Work36 {
        public string Category, Program, Mesh;
        public int Active;
        public double Ms, Peak, Calls, Longest;
        internal double[] Windows;
    }
    // Stream the phase table once. Each phase is charged once. Missing phases within
    // a complete window contribute zero, but a missing window invalidates the rank.
    public static class Costs {
        static readonly Regex phase = new Regex(@"^(\d+),(\d+),""([^""]+)"",([\d.]+),([\d.]+),([\d.]+)$", RegexOptions.CultureInvariant);
        static readonly Regex hash = new Regex(@"^compute ([a-f0-9]{16})(?: |$)|^draws: .*?\bpixel ([a-f0-9]{16})\b|^mesh (compute|raster): \[mesh ([a-f0-9]{16}), pixel ([a-f0-9]{16})\]$",RegexOptions.CultureInvariant);
        static double Number(string s) {
            return Double.Parse(s,NumberStyles.AllowDecimalPoint,CultureInfo.InvariantCulture);
        }
        public static Work36[] Rank(string file,double origin,double[] ends,int[] frames) {
            int n = ends.Length;
            if(n == 0 || n > 256 || n != frames.Length) return new Work36[0];
            var table = new Dictionary<string,Work36>();
            long previous = -1;
            int index = 0;
            long[] match = new long[n];
            int total=0;
            for(int j=0;j<n;j++) {
                if(frames[j]<1 || frames[j]>100000 || (j>0 && ends[j]<=ends[j-1]+2)) return new Work36[0];
                total+=frames[j];
            }
            using(var input = new StreamReader(file)){
                if(input.ReadLine()!="elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms") return new Work36[0];
                string line;
                while((line=input.ReadLine())!=null) {
                    int comma=line.IndexOf(',');
                    long t;
                    if(comma<1 || !Int64.TryParse(line.Substring(0,comma),out t) || t<previous) return new Work36[0];
                    previous=t;
                    double time=origin+t/1000.0;
                    while(index<n && time>=ends[index]+1) index++;
                    if(index==n) break;
                    if(Math.Abs(time-ends[index])>=1) continue;
                    var r=phase.Match(line);
                    if(!r.Success || Number(r.Groups[2].Value)!=frames[index] || (match[index]!=0 && match[index]!=t)) return new Work36[0];
                    match[index]=t;
                    string name=r.Groups[3].Value;
                    string category, program="", mesh="";
                    var h=hash.Match(name);
                    if(h.Groups[1].Success) { category="Compute"; program=h.Groups[1].Value; }
                    else if(h.Groups[2].Success) { category="Draw"; program=h.Groups[2].Value; }
                    else if(h.Groups[3].Success) {
                        mesh=h.Groups[4].Value;
                        category=h.Groups[3].Value=="compute" ? "MeshCS" : "MeshRaster";
                        program=h.Groups[5].Value;
                    }
                    else if(name=="mesh emulation compact") category="Compact";
                    else if(name=="mesh emulation prepare") category="Prepare";
                    else if(name=="layer: ambient diffuse") category="Ambient";
                    else continue;
                    var key=category+program+mesh;
                    Work36 item;
                    if(!table.TryGetValue(key,out item)){
                        if(table.Count>=50000) return new Work36[0];
                        table[key]=item=new Work36{Category=category,Program=program,Mesh=mesh,Windows=new double[n]};
                    }
                    double ms=Number(r.Groups[4].Value);
                    item.Windows[index]+=ms;
                    item.Ms+=ms*frames[index];
                    item.Calls+=Number(r.Groups[5].Value)*frames[index];
                    item.Longest=Math.Max(item.Longest,Number(r.Groups[6].Value));
                }
            }
            if(Array.IndexOf(match,0L)>=0) return new Work36[0];
            foreach(var w in table.Values) {
                w.Ms/=total; w.Calls/=total;
                foreach(double t in w.Windows) { if(t>0) w.Active++; w.Peak=Math.Max(w.Peak,t); }
            }
            var result = new List<Work36>(table.Values);
            result.Sort((a,b)=>b.Ms.CompareTo(a.Ms));
            return result.ToArray();
        }
    }
}
