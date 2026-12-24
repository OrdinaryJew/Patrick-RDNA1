using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
using System.Globalization;

// Read only the uncompressed RDF3 counter layout seen in the Test 11 trace.
// Reject unfamiliar or inconsistent counters instead of reporting false zeros.
public static class PatrickCacheCounters {
    class Record {
        public string Name;
        public double Total;
        public int[] Children;
        public long Samples;
        public double[] Values;
    }

    static void Require(bool valid) {
        if (!valid) throw new InvalidDataException("Unrecognized AMD counter layout");
    }

    public static string[] Read(string path) { return Report(path, false); }
    public static string[] ReadWindows(string path) { return Report(path, true); }

    static string[] Report(string path, bool windows) {
        var records = new Dictionary<int, Record>();
        using (var stream = File.OpenRead(path))
        using (var reader = new BinaryReader(stream)) {
            Require(Encoding.ASCII.GetString(reader.ReadBytes(8)) == "AMD_RDF " && reader.ReadInt32() == 3);
            stream.Position = 16;
            long start = reader.ReadInt64(), size = reader.ReadInt64();
            Require(start >= 32 && start <= stream.Length && size > 0 && size % 64 == 0 &&
                    size <= stream.Length - start && size <= 64L * 500000);
            long work = 0;
            for (long pos = start; pos < start + size; pos += 64) {
                stream.Position = pos;
                if (Encoding.ASCII.GetString(reader.ReadBytes(16)).TrimEnd('\0') != "DerivedSpmCtr") continue;
                Require(reader.ReadInt32() == 0 && reader.ReadInt32() == 1);
                long header = reader.ReadInt64(), hs = reader.ReadInt64(), offset = reader.ReadInt64(), len = reader.ReadInt64();
                Require(hs == 24 && header >= 32 && header <= start - hs &&
                        offset >= 32 && offset <= start && len >= 0 && len <= start - offset);
                stream.Position = header;
                int session = reader.ReadInt32();
                int id = reader.ReadInt32(), count = reader.ReadInt32();
                reader.ReadInt32();
                if (windows) Require(session == 0);
                int nameLen = reader.ReadInt32(), descLen = reader.ReadInt32();
                Require(count >= 0 && count <= 128 && nameLen > 0 && nameLen < 256 && descLen >= 0);
                long bytes = len - count * 4L - nameLen - descLen;
                work += bytes;
                Require(bytes > 0 && bytes % 8 == 0 && work <= 256L * 1024 * 1024);
                var row = new Record { Samples = bytes / 8, Children = new int[count] };
                stream.Position = offset;
                if (windows) row.Values = new double[row.Samples];
                for (int n = 0; n < row.Samples; n++) {
                    double value = reader.ReadDouble();
                    row.Total += value;
                    if (windows) row.Values[n] = value;
                }
                for (int k = 0; k < count; k++) row.Children[k] = reader.ReadInt32();
                row.Name = Encoding.ASCII.GetString(reader.ReadBytes(nameLen));
                records.Add(id, row);
            }
        }
        var lines = new List<string> { windows ?
            "Counter,Window,StartSample,Samples,Requests,Hits,Misses,WeightedHitPct,PeakRequests,PeakMisses" :
            "Counter,Samples,Requests,Hits,Misses,WeightedHitPct" };
        var names = new List<string>();
        long samples = 0;
        foreach (var parent in records.Values) {
            if (parent.Children.Length != 3 || !parent.Name.EndsWith(" cache hit", StringComparison.Ordinal)) continue;
            var req = records[parent.Children[0]];
            var hits = records[parent.Children[1]];
            var miss = records[parent.Children[2]];
            Require(req.Name == "Requests" && hits.Name == "Hits" && miss.Name == "Misses" &&
                    req.Samples == hits.Samples && hits.Samples == miss.Samples &&
                    hits.Total >= 0 && miss.Total >= 0 && req.Total == hits.Total + miss.Total && !Double.IsInfinity(req.Total));
            if (Array.IndexOf(new [] {"L0 cache hit","L1 cache hit","L2 cache hit","Scalar cache hit","Instruction cache hit"},parent.Name) < 0) continue;
            if (windows) {
                Require(!names.Contains(parent.Name) && parent.Samples == req.Samples &&
                        (samples == 0 || samples == req.Samples));
                names.Add(parent.Name);
                samples = req.Samples;
                AddWindows(lines, parent, req, hits, miss);
                continue;
            }
            if (req.Total == 0) continue;
            lines.Add(String.Format(CultureInfo.InvariantCulture,"{0},{1},{2},{3},{4},{5:F3}",
                parent.Name, req.Samples, req.Total, hits.Total, miss.Total, 100.0 * hits.Total / req.Total));
        }
        Require(lines.Count > 1);
        return lines.ToArray();
    }

    // Sample indices are zero-based. SPM samples need not be evenly spaced.
    // Keep partial tails for accounting, but rank only equal-sized windows.
    const int Width = 256;
    static bool Count(double value) {
        // A window sum must still be an exact integer in a double.
        return value >= 0 && value <= (1L << 53) / Width && value == Math.Truncate(value);
    }

    static void AddWindows(List<string> lines, Record parent, Record req, Record hit, Record miss) {
        int length = req.Values.Length;
        int count = (length + Width - 1) / Width;
        var requests = new double[count];
        var misses = new double[count];
        double peakRequests = 0, peakMisses = 0;
        for (int i = 0; i < length; i++) {
            double r = req.Values[i], h = hit.Values[i], m = miss.Values[i];
            Require(Count(r) && Count(h) && Count(m) && r == h + m);
            double pct = r > 0 ? 100.0 * h / r : 0;
            Require(Math.Abs(parent.Values[i] - pct) < 0.001);
            int w = i / Width;
            requests[w] += r;
            misses[w] += m;
            if ((i + 1) % Width == 0) {
                peakRequests = Math.Max(peakRequests, requests[w]);
                peakMisses = Math.Max(peakMisses, misses[w]);
            }
        }
        for (int w = 0; w < count; w++) {
            int n = Math.Min(Width, length - w * Width);
            double r = requests[w], m = misses[w], h = r - m;
            string pct = r == 0 ? "" : (100.0 * h / r).ToString("F3", CultureInfo.InvariantCulture);
            lines.Add(String.Format(CultureInfo.InvariantCulture, "{0},{1},{2},{3},{4},{5},{6},{7},{8},{9}",
                parent.Name, w, w * Width, n, r, h, m, pct,
                n == Width && r > 0 && r == peakRequests, n == Width && m > 0 && m == peakMisses));
        }
    }
}
