# Union of preparation, session commands, sampled first meshlets and (when
# unambiguous) one manual drive. Recurrence is evidence, never replay authority.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
foreach ($file in 'test24-candidates.csv','test24-hybrid.csv') {
    $path=Join-Path $Output $file
    if ([IO.File]::Exists($path)) { Remove-Item -LiteralPath $path -Force }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '24' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -eq 'Clean') { return }

# Stream the larger native tables. Windows PowerShell can spend minutes
# creating or sorting pipeline objects for every individual observation.
if (!('Patrick.Test24.Hybrid' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Globalization;
using System.IO;
using System.Collections.Generic;
using System.Text;

namespace Patrick.Test24 {
public sealed class Hybrid {
    public bool EnableMask;
    const string Catalog = "Mesh,Pixel,Variants,Ready,Compact,Indexed,OriginalBytes,PackedBytes,Status,VariantMask,ReadyMask,CompactMask,IndexedMask,StoresMask,Reason,Original0,Packed0,Original1,Packed1";
    const string Audit = "mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard";
    const string Commands = "Mesh,Pixel,Direct,Indirect,Ordered,Shared";
    const string Tiles = "UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local,FullPage,Source";
    static readonly CultureInfo Inv = CultureInfo.InvariantCulture;
    static bool Hex(string v) {
        if (v.Length != 16) return false;
        foreach (char c in v) if (!(c >= '0' && c <= '9' || c >= 'a' && c <= 'f')) return false;
        return true;
    }
    static bool Number(string v, out uint n) { return UInt32.TryParse(v,NumberStyles.None,Inv,out n); }
    static int Bits(uint x) {
        int n = 0;
        for (; x != 0; x &= x-1) n++;
        return n;
    }
    static string Ms(decimal? value) { return value.HasValue ? value.Value.ToString("0.############",Inv) : ""; }

    sealed class Table {
        public int Good, Bad;
        public string State = "Missing";
        public void Read(string file, string header, int limit, Func<string[],bool> consume) {
            if (!File.Exists(file)) return;
            if (new FileInfo(file).Length > 16*1024*1024) { State = "Oversize"; return; }
            using (var input = new StreamReader(file)) {
                if (input.ReadLine() != header) { State = "BadHeader"; return; }
                State = "Empty";
                int width = header.Split(',').Length;
                string line;
                while ((line = input.ReadLine()) != null) {
                    if (Good + Bad >= limit) { State = "Capped"; return; }
                    string[] row = line.Length <= 512 ? line.Split(',') : null;
                    if (row == null || row.Length != width || !consume(row)) Bad++;
                    else Good++;
                }
                if (Bad > 0) State = "Partial";
                else if (Good == limit) State = "AtLimit";
                else if (Good > 0) State = "Read";
            }
        }
    }
    // Distinct epochs, not repeated submissions from one epoch. Keep reader
    // format and topology in the key, even when the byte hash is identical.
    sealed class Hashes {
        readonly Dictionary<string,HashSet<long>> epochs = new Dictionary<string,HashSet<long>>();
        public string Top = "";
        public int Max, Repeated;
        public void Add(string key, long epoch) {
            HashSet<long> seen;
            if (!epochs.TryGetValue(key,out seen)) epochs.Add(key,seen = new HashSet<long>());
            if (!seen.Add(epoch)) return;
            if (seen.Count == 2) Repeated++;
            if (seen.Count > Max || seen.Count == Max && String.CompareOrdinal(key.Substring(0,16),Top) < 0) {
                Max = seen.Count; Top = key.Substring(0,16);
            }
        }
    }
    sealed class Samples {
        // Visible means at least one validated live face in the sampled first
        // meshlet. This does not imply it survived raster/depth tests.
        public int Rows, Culled, Empty, Visible, Faces, Direct, Local, Stride, Complete;
        public int HitFaces, HitRows, HitBlocks, BadRows, BadFaces, Road, Guardrail, Reference, Conflict;
        public uint HitUnion;
        public readonly Hashes Shapes = new Hashes(), Bodies = new Hashes();
        public readonly HashSet<long> Epochs = new HashSet<long>();
    }
    sealed class Pair {
        public string Key;
        public string Layout = "Unknown";
        public string[] Info;
        public int Decisions;
        public bool NewPair, Reduced, Indexed, Standard;
        public int Workers, ComputeRows, RasterRows;
        public long Direct, Indirect, Ordered, Shared;
        public Samples Tiles;
        public decimal? Compute, Raster;
        public decimal? Cost { get { return Compute.HasValue || Raster.HasValue ? (Compute ?? 0) + (Raster ?? 0) : (decimal?)null; } }
        public bool Timed { get { return ComputeRows + RasterRows > 0; } }
        public bool Seen { get { return Workers > 0 || Tiles != null || Timed; } }
        public int Recurrence { get { return Tiles == null ? 0 : Tiles.Bodies.Max; } }
    }
    readonly Dictionary<string,Pair> pairs = new Dictionary<string,Pair>(StringComparer.Ordinal);
    readonly List<long>[] markers = { new List<long>(), new List<long>(), new List<long>() };
    Pair Get(string mesh, string pixel) {
        string key = mesh + "," + pixel;
        Pair p;
        if (!pairs.TryGetValue(key,out p)) pairs.Add(key,p = new Pair { Key = key });
        return p;
    }
    public void Marker(string name, long stamp) {
        int i = name == "Road" ? 0 : name == "Guardrail" ? 1 : name == "Reference" ? 2 : -1;
        if (i >= 0) markers[i].Add(stamp);
    }
    static bool Near(List<long> times, long stamp) {
        int i = times.BinarySearch(stamp-1000);
        if (i < 0) i = ~i;
        return i < times.Count && times[i] <= stamp+1000;
    }
    public void Timing(string mesh, string pixel, string stage, string value) {
        if (!Hex(mesh) || !Hex(pixel)) return;
        decimal ms;
        if (!Decimal.TryParse(value,NumberStyles.AllowDecimalPoint | NumberStyles.AllowExponent,Inv,out ms)) return;
        Pair p = Get(mesh,pixel);
        if (stage == "compute") p.Compute = ++p.ComputeRows == 1 ? ms : (decimal?)null;
        if (stage == "raster") p.Raster = ++p.RasterRows == 1 ? ms : (decimal?)null;
    }
    bool Layout(string[] r) {
        if (!Hex(r[0]) || !Hex(r[1])) return false;
        ulong before, after;
        if (!UInt64.TryParse(r[6], NumberStyles.None, Inv, out before) ||
            !UInt64.TryParse(r[7], NumberStyles.None, Inv, out after)) return false;
        uint[] v = new uint[19];
        for (int i = 2; i < 19; i++) {
            if (i == 6 || i == 7 || i == 8 || i == 14 || (i >= 15 && r[i] == "")) continue;
            if (!Number(r[i],out v[i])) return false;
        }
        if ((ulong)v[15]+v[17] != before || (ulong)v[16]+v[18] != after ||
            v[9] > 3 || (v[10] | v[11] | v[12] | v[13] | v[9]) != v[9] ||
            r[8] != (v[3] == 2 ? "Ready" : v[3] == 1 ? "Partial" : "Blocked")) return false;
        for (int i = 2; i <= 5; i++) if (v[i] != Bits(v[i+7])) return false;
        for (int i = 0; i <= 1; i++) {
            uint a = v[15+2*i], b = v[16+2*i];
            if ((v[9] & (1u << i)) != 0 ? b == 0 || a < b : a != 0 || b != 0) return false;
        }
        Pair p = Get(r[0],r[1]);
        if (p.Layout != "Unknown") { p.Layout = "Conflict"; p.Info = null; return false; }
        p.Layout = r[8]; p.Info = r;
        return true;
    }
    // A pipeline decision can happen before a single draw is executed. Keep
    // unknown pairs even if they never reach the timing or command tables.
    bool Decision(string[] r) {
        if (!Hex(r[0]) || !Hex(r[1]) || r[3] != "runtime" || r[4].Length == 0 || r[4].Length > 48) return false;
        foreach (char c in r[4]) if (!(c >= 'a' && c <= 'z' || c >= '0' && c <= '9' || c == '_')) return false;
        Pair p = Get(r[0],r[1]);
        p.Decisions++;
        p.NewPair |= r[4] == "unknown_pair";
        p.Reduced |= r[4] == "compact_accepted" || r[4] == "stores_accepted";
        p.Indexed |= r[4] == "indexed_accepted";
        p.Standard |= r[4] == "standard_accepted";
        return true;
    }
    bool Work(string[] r) {
        uint d,i,o,s;
        if (!Hex(r[0]) || !Hex(r[1]) || !Number(r[2],out d) || !Number(r[3],out i) ||
            !Number(r[4],out o) || !Number(r[5],out s) || (long)d+i == 0 || o > (long)d+i || s > (long)d+i) return false;
        Pair p = Get(r[0],r[1]);
        p.Workers++; p.Direct += d; p.Indirect += i; p.Ordered += o; p.Shared += s;
        return true;
    }
    bool Tile(string[] r) {
        long stamp,epoch;
        uint direct,groups,stride,vertices,small,faces,mask,mismatch,local;
        if (!Hex(r[2]) || !Hex(r[3]) || !Int64.TryParse(r[0],NumberStyles.None,Inv,out stamp) ||
            stamp <= 0 || stamp > 253402300799999L || !Int64.TryParse(r[1],NumberStyles.None,Inv,out epoch) ||
            !Number(r[4],out direct) || direct > 1 || !Number(r[5],out groups) ||
            !Number(r[6],out stride) || stride < 512 || !Number(r[7],out vertices) || vertices == 0 || vertices > 128 ||
            !Number(r[8],out small) || small > 1 || !Number(r[9],out faces) || faces > 128 ||
            !Number(r[12],out mask) || !Number(r[13],out mismatch) || mismatch > 128 ||
            !Number(r[14],out local) || local > 1 ||
            (r[15]!="0" && r[15]!="1") || (r[16]!="0" && r[16]!="1") ||
            (r[15]=="1")!=(mask!=0 && mismatch==0 && faces>0)) return false;
        if (groups == 0) {
            if (faces != 0 || r[10] != "-" || r[11] != "-" || mask != 0 || mismatch != 0) return false;
        } else {
            if (faces == 0 ? r[10] != "-" || r[11] != "-" : !Hex(r[10])) return false;
            // The native readback clips the first group's body to 32 KiB.
            if (r[11] != "-" && (stride > 32768 || !Hex(r[11]))) return false;
            if (mask != 0 && (local == 0 || (mismatch == 0 && (Bits(mask) > faces || Bits(mask)*4 < faces)))) return false;
        }
        Pair p = Get(r[2],r[3]);
        Samples t = p.Tiles ?? (p.Tiles = new Samples());
        t.Rows++;
        // A generic fallback index program does not stamp the reserved
        // header. Reject hit attribution across the entire run if any
        // specialization was missing or the counter receipt was lost.
        if (!EnableMask) { mask = 0; local = 0; }
        if (groups == 0) { t.Culled++; return true; }
        if (mismatch != 0) { t.BadRows++; t.BadFaces += (int)mismatch; return true; }
        if (faces == 0) { t.Empty++; return true; }
        t.Visible++; t.Faces += (int)faces; t.Direct += (int)direct; t.Local += (int)local; t.Epochs.Add(epoch);
        if (mask != 0) { t.HitRows++; t.HitFaces+=(int)faces; t.HitBlocks += Bits(mask); t.HitUnion |= mask; }
        if (p.Info != null && (r[6] == p.Info[15] || r[6] == p.Info[16] || r[6] == p.Info[17] || r[6] == p.Info[18])) t.Stride++;
        string key = r[10] + ":" + r[6] + ":" + r[7] + ":" + r[8] + ":" + r[9];
        t.Shapes.Add(key,epoch);
        if (r[11] != "-") { t.Complete++; t.Bodies.Add(r[11]+":"+key,epoch); }
        int nearby = 0;
        for (int i = 0; i < markers.Length; i++) if (Near(markers[i],stamp)) nearby |= 1 << i;
        if (nearby == 1) t.Road++;
        else if (nearby == 2) t.Guardrail++;
        else if (nearby == 4) t.Reference++;
        else if (nearby != 0) t.Conflict++;
        return true;
    }
    static int Compare(Pair a, Pair b) {
        int order = Nullable.Compare(b.Cost,a.Cost);
        if (order == 0) order = Nullable.Compare(b.Compute + b.Raster,a.Compute + a.Raster);
        if (order == 0) order = b.Recurrence.CompareTo(a.Recurrence);
        if (order == 0) order = (b.Direct+b.Indirect).CompareTo(a.Direct+a.Indirect);
        if (order == 0) order = String.CompareOrdinal(a.Key,b.Key);
        return order;
    }
    public void Build(string folder, string segment) {
        foreach (var list in markers) list.Sort();
        Table catalog = new Table(), counts = new Table(), tiles = new Table();
        catalog.Read(Path.Combine(folder,"patrick-catalog24.csv"),Catalog,65536,Layout);
        Table audit = new Table();
        audit.Read(Path.Combine(folder,"native.assets.csv"),Audit,65536,Decision);
        counts.Read(Path.Combine(folder,"patrick-pairs23.txt"),Commands,65536,Work);
        tiles.Read(Path.Combine(folder,"patrick-tiles23.txt"),Tiles,32768,Tile);

        var ranked = new List<Pair>(pairs.Values);
        ranked.Sort(Compare);
        int rank = 0, observed = 0, listed = 0, ready = 0, partial = 0, blocked = 0, outside = 0;
        int timed = 0, both = 0, counted = 0, sampled = 0, shapes = 0, bodies = 0;
        int decisions = 0, learned = 0, reduced = 0, indexed = 0, standard = 0;
        long commands = 0, matched = 0;
        Samples total = new Samples(), empty = new Samples();
        using (var output = new StreamWriter(Path.Combine(folder,"test24-candidates.csv"),false,Encoding.ASCII)) {
            output.WriteLine("Rank,Mesh,Pixel,Observed,Layout,VariantMask,ReadyMask,CompactMask,IndexedMask,StoresMask,"+
                "PipelineRows,RuntimeUnknownPair,ReducedAccepted,IndexedAccepted,StandardAccepted,"+
                "TimingSegment,TimingCoverage,ManualPairComputeMs,ManualPairRasterMs,ManualPairTotalMs,MeasuredStageMs,"+
                "CommandRows,Direct,Indirect,Ordered,Shared,SampleRows,Culled,Empty,Visible,VisibleDirect,Local,KnownStride,"+
                "LiveFaces,HitSamples,HitBlocks,MatchedFaces,HitMaskUnion,MismatchSamples,MismatchFaces,VisibleEpochs,RepeatedShapes,TopShape,TopShapeEpochs,"+
                "CompleteBodies,RepeatedBodies,TopBody,TopBodyEpochs,NearRoad,NearGuardrail,NearReference,ConflictingWindows,AuthorizesReplay");
            foreach (Pair p in ranked) {
                if (p.Seen) {
                    observed++;
                    if (p.Layout == "Ready") ready++;
                    else if (p.Layout == "Partial") partial++;
                    else if (p.Layout == "Blocked") blocked++;
                    else if (p.Layout == "Unknown" && catalog.State == "Read") outside++;
                }
                if (p.Info != null) listed++;
                if (p.Decisions > 0) decisions++;
                if (p.NewPair) learned++;
                if (p.Reduced) reduced++;
                if (p.Indexed) indexed++;
                if (p.Standard) standard++;
                if (p.Cost.HasValue) timed++;
                if (p.Compute.HasValue && p.Raster.HasValue) both++;
                if (p.Workers > 0) counted++;
                commands += p.Direct+p.Indirect;
                if (p.Layout == "Ready" || p.Layout == "Partial") matched += p.Direct+p.Indirect;
                Samples t = p.Tiles ?? empty;
                if (p.Tiles != null) sampled++;
                if (t.Shapes.Repeated > 0) shapes++;
                if (t.Bodies.Repeated > 0) bodies++;
                total.Faces += t.Faces; total.Visible += t.Visible; total.Culled += t.Culled; total.Empty += t.Empty;
                total.Local += t.Local; total.Stride += t.Stride; total.Complete += t.Complete;
                total.HitFaces+=t.HitFaces; total.HitRows += t.HitRows; total.HitBlocks += t.HitBlocks;
                total.BadRows += t.BadRows; total.BadFaces += t.BadFaces;
                total.Road += t.Road; total.Guardrail += t.Guardrail;
                total.Reference += t.Reference; total.Conflict += t.Conflict;
                string status = p.ComputeRows > 1 || p.RasterRows > 1 ? "Duplicate" :
                    p.Compute.HasValue && p.Raster.HasValue ? "Complete" : p.Compute.HasValue ? "ComputeOnly" :
                    p.Raster.HasValue ? "RasterOnly" : "Missing";
                string layout = p.Layout == "Unknown" && catalog.State == "Read" ? "Outside" : p.Layout;
                string[] info = p.Info;
                output.WriteLine(String.Join(",",new object[] {
                    ++rank,p.Key,p.Seen,layout,info == null ? ",,,," : String.Join(",",info,9,5),
                    p.Decisions,p.Decisions == 0 ? ",,," : String.Join(",",p.NewPair,p.Reduced,p.Indexed,p.Standard),
                    p.Timed ? segment : "",status,Ms(p.Compute),Ms(p.Raster),Ms(p.Compute+p.Raster),Ms(p.Cost),
                    p.Workers,p.Workers == 0 ? ",,," : String.Join(",",p.Direct,p.Indirect,p.Ordered,p.Shared),
                    t.Rows,t.Culled,t.Empty,t.Visible,t.Direct,t.Local,t.Stride,t.Faces,t.HitRows,t.HitBlocks,t.HitFaces,t.HitUnion,
                    t.BadRows,t.BadFaces,t.Epochs.Count,t.Shapes.Repeated,t.Shapes.Top,t.Shapes.Max,
                    t.Complete,t.Bodies.Repeated,t.Bodies.Top,t.Bodies.Max,t.Road,t.Guardrail,t.Reference,t.Conflict,false
                }));
            }
        }
        using (var output = new StreamWriter(Path.Combine(folder,"test24-hybrid.csv"),false,Encoding.ASCII)) {
            output.WriteLine("CatalogState,CatalogRows,CatalogRejected,CommandState,CommandRows,CommandRejected,SampleState,SampleRows,SampleRejected,"+
                "PipelineState,PipelineRows,PipelineRejected,PipelinePairs,UnknownPairDecisions,ReducedPairs,IndexedPairs,StandardPairs,"+
                "CatalogPairs,UnionPairs,ObservedPairs,ObservedReady,ObservedPartial,ObservedBlocked,OutsideCatalog,CommandPairs,Commands,CommandsWithPreparedReader,"+
                "TimingSegment,TimedPairs,BothStages,SamplePairs,Culled,Empty,Visible,Local,KnownStride,LiveFaces,HitSamples,HitBlocks,MatchedFaces,MismatchSamples,MismatchFaces,"+
                "PairsRepeatingShape,CompleteBodies,PairsRepeatingBody,RoadMarkers,GuardrailMarkers,ReferenceMarkers,NearRoad,NearGuardrail,NearReference,ConflictingWindows,AuthorizesReplay");
            output.WriteLine(String.Join(",",new object[] {
                catalog.State,catalog.Good,catalog.Bad,counts.State,counts.Good,counts.Bad,tiles.State,tiles.Good,tiles.Bad,
                audit.State,audit.Good,audit.Bad,decisions,learned,reduced,indexed,standard,
                listed,rank,observed,ready,partial,blocked,catalog.State == "Read" ? outside.ToString(Inv) : "",
                counted,commands,matched,segment,timed,both,sampled,total.Culled,total.Empty,total.Visible,total.Local,total.Stride,
                total.Faces,total.HitRows,total.HitBlocks,total.HitFaces,total.BadRows,total.BadFaces,shapes,total.Complete,bodies,
                markers[0].Count,markers[1].Count,markers[2].Count,total.Road,total.Guardrail,total.Reference,total.Conflict,false
            }));
        }
    }
}
}
'@
}
function Read-HybridTable23([string]$Path,[long]$Limit) {
    if ([IO.File]::Exists($Path) -and [IO.FileInfo]::new($Path).Length -le $Limit) {
        Import-Csv -LiteralPath $Path
    }
}
$join=[Patrick.Test24.Hybrid]::new()
$counts=@(Read-HybridTable23 "$Output\probe-totals.csv" 1MB)
$join.EnableMask=($counts.Count -eq 1 -and $counts[0].hybrid23_compiled_total -match '^[1-9]\d*$' -and
    $counts[0].hybrid23_fallback_total -eq '0' -and $meta.LocalReuseRequested -eq 'True')
foreach ($row in (Read-HybridTable23 "$Output\events.csv" 512KB)) {
    if ($row.Event -cnotin 'Road','Guardrail','Reference' -or $row.UTC -notmatch '(Z|[+-]\d\d:\d\d)$') { continue }
    $stamp=[DateTimeOffset]::MinValue
    if ([DateTimeOffset]::TryParse($row.UTC,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$stamp)) {
        $join.Marker($row.Event,$stamp.ToUnixTimeMilliseconds())
    }
}
# Pair timing is a cost of the entire stage in the manual drive. Never
# apportion this cost to a meshlet or a marker. Samples span the session.
$segment=''
$manual=@(Read-HybridTable23 "$Output\test24-draws.csv" 1MB | Where-Object Segment -CMatch '^Manual\d+-\d+$')
$captures=@(Read-HybridTable23 "$Output\test24-capture.csv" 256KB)
if ($manual.Count -eq 1 -and $captures.Count -eq 1 -and $captures[0].BenchmarkEligible -eq 'True' -and
    $captures[0].Segment -ceq $manual[0].Segment -and $manual[0].WindowsUsed -match '^[1-9]\d*$' -and
    $manual[0].WindowsUsed -eq $manual[0].WindowsSeen) {
    $segment=$manual[0].Segment
    # The dashboard is a top-40 subset. The full stage table shares the
    # frame denominator and supplies the rest. Never count a stage twice.
    $shortlist=@{}
    foreach ($file in 'mesh-pipelines.csv','mesh-sensitivity.csv') {
        $full=$file -eq 'mesh-sensitivity.csv'
        foreach ($item in (Read-HybridTable23 "$Output\$segment\$file" 4MB)) {
            $label=if ($full) { $item.Program } else { $item.Stage }
            $value=if ($full) { $item.MeanMs } else { $item.MsPerFrame }
            if ($label -cnotmatch '^mesh (compute|raster): \[mesh ([0-9a-f]{16}), pixel ([0-9a-f]{16})\]$') { continue }
            $stage=$Matches[1]; $mesh=$Matches[2]; $pixel=$Matches[3]
            if ($full -and $shortlist.ContainsKey($label)) { continue }
            if (!$full) { $shortlist[$label]=$true }
            if ($item.TimingStatus -eq 'OK' -and $value -match '^[0-9]{1,6}(\.[0-9]{1,12})?([eE]-[0-9]{1,2})?$') {
                $join.Timing($mesh,$pixel,$stage,$value)
            }
        }
    }
}
$join.Build($Output,$segment)
