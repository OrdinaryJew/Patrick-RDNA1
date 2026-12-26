// Windows PowerShell 5.1 / .NET Framework. Only the native producer's fixed
// numeric format is accepted. On format changes the caller uses Import-Csv.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;

namespace Patrick.Test17
{
    public sealed class Dispatch
    {
        public string Program, Queue, Kind, X, Y, Z, MaxRecords;
        public double Ms, Spans, Longest;
    }

    public sealed class Interval
    {
        public long Stamp, Frames;
        public double? Start;
        public double End, Main, Async, MeshCS, Raster, Compact, Prepare,
            Compute, Pass39, Pass22, Ambient, Gaps, Draws, Corner27, CornerSpans27;
        public bool Valid = true;
        public readonly Hashtable Programs = new Hashtable(StringComparer.OrdinalIgnoreCase);
        public readonly Hashtable Pipelines = new Hashtable(StringComparer.OrdinalIgnoreCase);
        public readonly Hashtable Spans = new Hashtable(StringComparer.OrdinalIgnoreCase);
        public readonly Hashtable Longest = new Hashtable(StringComparer.OrdinalIgnoreCase);
        public readonly Hashtable Samples = new Hashtable(StringComparer.OrdinalIgnoreCase);

        private static readonly Regex Program = new Regex(
            @"^compute ([a-fA-F0-9]{16})(?: |$)", RegexOptions.CultureInvariant);
        private static readonly Regex Shape = new Regex(
            @"^compute ([a-fA-F0-9]{16}) (direct ([0-9]+)x([0-9]+)x([0-9]+)|indirect max([0-9]+))(?: \(compute queue\))?$",
            RegexOptions.CultureInvariant);

        private static void Accumulate(Hashtable table, string key, double value)
        {
            table[key] = (double)(table[key] ?? 0.0) + value;
        }

        private void AddShape(string name, bool asyncQueue, double ms, double spans, double longest)
        {
            Match shape = Shape.Match(name);
            if (!shape.Success) return;
            GroupCollection g = shape.Groups;
            string queue = asyncQueue ? "Compute" : "Main";
            string program = g[1].Value.ToLowerInvariant();
            string key = queue + " " + program + " " + g[2].Value;
            Dispatch sample = (Dispatch)Samples[key];
            if (sample == null)
            {
                sample = new Dispatch {
                    Program = program, Queue = queue, Kind = g[6].Success ? "indirect" : "direct",
                    X = g[3].Success ? g[3].Value : null, Y = g[4].Success ? g[4].Value : null,
                    Z = g[5].Success ? g[5].Value : null, MaxRecords = g[6].Success ? g[6].Value : null
                };
                Samples[key] = sample;
            }
            sample.Ms += ms;
            sample.Spans += spans;
            sample.Longest = Math.Max(sample.Longest, longest);
        }

        internal void Add(string name, double ms, double spans, double longest)
        {
            // Keep queue overlap and parent gap accounting identical to test3/Analyze.
            if (name.StartsWith("between lists:", StringComparison.Ordinal)) return;
            bool asyncQueue = name.EndsWith(" (compute queue)", StringComparison.Ordinal);
            bool compute = name.StartsWith("compute ", StringComparison.Ordinal);
            if (compute) AddShape(name, asyncQueue, ms, spans, longest);
            if (asyncQueue) { Async += ms; return; }
            Main += ms;
            if (name == "between lists") Gaps += ms;
            if (name.StartsWith("draws:", StringComparison.Ordinal)) Draws += ms;

            string key = null;
            bool meshCompute = name.StartsWith("mesh compute:", StringComparison.Ordinal);
            bool meshRaster = name.StartsWith("mesh raster:", StringComparison.Ordinal);
            if (meshCompute || meshRaster)
            {
                key = name;
                Accumulate(Pipelines, key, ms);
            }
            else if (compute)
            {
                Match program = Program.Match(name);
                if (program.Success)
                {
                    key = program.Groups[1].Value;
                    Accumulate(Programs, key, ms);
                }
            }
            if (key != null)
            {
                Accumulate(Spans, key, spans);
                Longest[key] = Math.Max((double)(Longest[key] ?? 0.0), longest);
            }
            if (meshCompute || name == "mesh emulation compute") MeshCS += ms;
            else if (name == "mesh corner27 raster")
            {
                Raster += ms;
                Corner27 += ms;
                CornerSpans27 += spans;
            }
            else if (meshRaster || name == "mesh emulation raster") Raster += ms;
            else if (name == "mesh emulation compact") Compact += ms;
            else if (name == "mesh emulation prepare") Prepare += ms;
            else if (compute)
            {
                Compute += ms;
                if (name.StartsWith("compute 39f0e9aeb156a61c", StringComparison.Ordinal)) Pass39 += ms;
                if (name.StartsWith("compute 22f4971293b8fdcc", StringComparison.Ordinal)) Pass22 += ms;
            }
            else if (name.StartsWith("layer: ambient ", StringComparison.Ordinal)) Ambient += ms;
        }
    }

    public static class Phases
    {
        private const string Header = "elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms";

        private static double Number(string s)
        {
            return double.Parse(s, NumberStyles.AllowDecimalPoint, CultureInfo.InvariantCulture);
        }

        public static Interval[] Read(string file, double origin)
        {
            var windows = new List<Interval>();
            Interval current = null;
            using (var reader = new StreamReader(file))
            {
                if (reader.ReadLine() != Header) throw new FormatException("Unexpected phase header");
                string line;
                while ((line = reader.ReadLine()) != null)
                {
                    if (line.Length == 0) continue;
                    // Only the label may contain commas. Reject unfamiliar quoting
                    // before returning any results, allowing a complete retry.
                    int a = line.IndexOf(',');
                    int b = line.IndexOf(',', a + 1);
                    int e = line.LastIndexOf(',');
                    int d = line.LastIndexOf(',', e - 1);
                    int c = line.LastIndexOf(',', d - 1);
                    if (a <= 0 || b <= a || c <= b + 1) throw new FormatException("Malformed phase");
                    long stamp = long.Parse(line.Substring(0, a), NumberStyles.None, CultureInfo.InvariantCulture);
                    long n = long.Parse(line.Substring(a + 1, b - a - 1), NumberStyles.None, CultureInfo.InvariantCulture);
                    string name = line.Substring(b + 1, c - b - 1);
                    if (name.Length >= 2 && name[0] == '"' && name[name.Length - 1] == '"')
                        name = name.Substring(1, name.Length - 2);
                    else if (name.IndexOf(',') >= 0) throw new FormatException("Unquoted phase");
                    if (name.IndexOf('"') >= 0) throw new FormatException("Unexpected quoted phase");
                    if (current == null || current.Stamp != stamp)
                    {
                        current = new Interval {
                            Stamp = stamp, Frames = n, Start = current == null ? (double?)null : current.End,
                            End = origin + stamp / 1000.0
                        };
                        windows.Add(current);
                    }
                    if (current.Frames != n) current.Valid = false;
                    current.Add(name, Number(line.Substring(c + 1, d - c - 1)),
                        Number(line.Substring(d + 1, e - d - 1)), Number(line.Substring(e + 1)));
                }
            }
            return windows.ToArray();
        }
    }
}
