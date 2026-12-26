// Runs under Windows PowerShell 5.1. Only aggregate counts leave this cache.
// study-*.bin and active24.bin are consecutive little-endian P24G records.
// The archive stores CPU-produced R16 indices after each complete mesh group.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test24
{
    public static class Bake
    {
        const int MaxBytes = 64 * 1024 * 1024, MaxRows = 65536, MaxWeight = 32768;
        const int Header = 64, Indices = 768, MaxKey = 2048, MaxPending = 8 * 1024 * 1024;
        const int MaxBlocked = 262144;
        const ulong Offset = 14695981039346656037UL, Prime = 1099511628211UL;
        const uint Record = 0x47343250, Metadata = 0x4D343250; // P24G, P24M
        static readonly byte[] Empty = new byte[0];

        static void Plain(string path)
        {
            if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Refusing redirected geometry files.");
        }
        static bool Exists(string path)
        {
            if (!File.Exists(path)) return false;
            Plain(path);
            return true;
        }
        static uint U32(byte[] b, int n)
        {
            return (uint)(b[n] | b[n + 1] << 8 | b[n + 2] << 16 | b[n + 3] << 24);
        }
        static void Put(byte[] b, int n, ulong value, int size)
        {
            for (int i = 0; i < size; ++i) { b[n + i] = (byte)value; value >>= 8; }
        }
        static ulong Hash(ulong h, byte[] b, int start, int end)
        {
            for (int i = start; i < end; ++i) h = unchecked((h ^ b[i]) * Prime);
            return h;
        }
        static ulong Checksum(byte[] h, byte[] key, byte[] raw, byte[] ib)
        {
            ulong v = Hash(Offset, h, 0, 56);
            v = Hash(v, key, 0, key.Length);
            v = Hash(v, raw, 0, raw.Length);
            return Hash(v, ib, 0, ib.Length);
        }
        static bool Same(byte[] a, byte[] b)
        {
            if (a.Length != b.Length) return false;
            for (int i = 0; i < a.Length; ++i) if (a[i] != b[i]) return false;
            return true;
        }

        // Mirror tiles23::examine exactly. Position consists of four floats.
        // Out-of-range vertex references are invalid even for a zero stride.
        public static int BuildIndices(byte[] raw, int vertices, int stride, int pos, byte[] output)
        {
            if (raw.Length < 512 || raw.Length > 32768 || vertices < 1 || vertices > 128 ||
                stride < 0 || stride > 32768 || pos < 0 || pos > 32768 ||
                pos + (vertices - 1) * stride + 16 > raw.Length || output.Length != Indices)
                return -1;
            bool[] valid = new bool[128];
            for (int v = 0; v < vertices; ++v)
            {
                int p = pos + v * stride;
                valid[v] = true;
                for (int i = p; i < p + 16; i += 4)
                    if ((U32(raw, i) & 0x7f800000u) == 0x7f800000u) valid[v] = false;
            }
            int live = 0;
            for (int f = 0; f < 128; ++f)
            {
                uint w = U32(raw, f * 4);
                int a = (int)(w & 127), b = (int)((w >> 10) & 127), c = (int)((w >> 20) & 127);
                bool keep = (w & 0x98060180u) == 0 && valid[a] && valid[b] && valid[c];
                if (keep) ++live;
                // Values are in [0,128]. All high bytes of the R16 stream are 0.
                int k = f * 6;
                output[k] = keep ? (byte)(a + 1) : (byte)0;
                output[k + 2] = keep ? (byte)(b + 1) : (byte)0;
                output[k + 4] = keep ? (byte)(c + 1) : (byte)0;
                output[k + 1] = output[k + 3] = output[k + 5] = 0;
            }
            return live;
        }

        sealed class Row : IEquatable<Row>
        {
            public byte[] H, Key, Raw;
            public int Weight, Live, Order;
            public ulong First;
            public bool Repeated, Direct, Pending;
            public string Fingerprint;
            // A hash accelerates lookup only. A hit requires identical keys,
            // descriptors, shader IDs, dispatch shape and every geometry byte.
            public override int GetHashCode()
            {
                ulong h = Hash(Offset, H, 0, 20);
                h = Hash(h, H, 24, 48);
                h = Hash(h, Key, 0, Key.Length);
                return unchecked((int)Hash(h, Raw, 0, Raw.Length));
            }
            public override bool Equals(object other) { return Equals(other as Row); }
            public bool Equals(Row other)
            {
                if (other == null || !Same(Key, other.Key)) return false;
                for (int i = 0; i < 48; ++i)
                    if ((i < 20 || i >= 24) && H[i] != other.H[i]) return false;
                return Same(Raw, other.Raw);
            }
        }

        sealed class Pending { public ulong Epoch; public byte[] Key; }

        sealed class Builder : IDisposable
        {
            readonly Dictionary<Row, Row> rows = new Dictionary<Row, Row>();
            readonly Dictionary<string, Row> owners = new Dictionary<string, Row>(StringComparer.Ordinal);
            readonly HashSet<string> blocked = new HashSet<string>(StringComparer.Ordinal);
            readonly Dictionary<int, Pending> previous = new Dictionary<int, Pending>();
            readonly byte[] ib = new byte[Indices];
            bool blockAll;
            int observed, interrupted, rejected, prior, conflicts, culled;
            int records, stable, faces, evicted, pending, length;
            readonly SHA256 fingerprint = SHA256.Create();
            public void Dispose() { fingerprint.Dispose(); }
            string Fingerprint(byte[] key)
            {
                return Convert.ToBase64String(fingerprint.ComputeHash(key));
            }
            void Block(string id)
            {
                // The digest is only a veto, never proof of identity. On
                // overflow, forbid keyed dispatches rather than forget a veto.
                if (blockAll || blocked.Contains(id)) return;
                if (blocked.Count >= MaxBlocked) blockAll = true;
                else blocked.Add(id);
            }
            static bool ValidKey(byte[] h, byte[] key)
            {
                if (key.Length < 16 || key.Length > MaxKey) return false;
                for (int i = 0; i < 16; ++i) if (key[i] != h[i + 4]) return false;
                return true;
            }
            void Accept(byte[] h, byte[] key, byte[] raw, byte[] indices, int index, bool priorFile)
            {
                ulong epoch = BitConverter.ToUInt64(h, 48);
                int weight = 1;
                bool carried = false;
                if (priorFile)
                {
                    if (epoch < 1 || epoch > MaxWeight) { ++rejected; return; }
                    weight = (int)epoch;
                    Pending saved;
                    if (key.Length == 0 && previous.TryGetValue(index, out saved))
                    {
                        key = saved.Key;
                        epoch = saved.Epoch;
                        carried = true;
                    }
                }
                string id = key.Length == 0 ? null : Fingerprint(key);
                int live = BuildIndices(raw, (int)U32(h, 8), (int)U32(h, 12), (int)U32(h, 16), ib);
                if (live <= 0 || U32(h, 44) == 0 || (priorFile && !Same(indices, ib)))
                {
                    if (id != null) Block(id);
                    if (live == 0) ++culled;
                    else ++rejected;
                    return;
                }
                if (priorFile) ++prior;
                else ++observed;
                if (id != null && (!ValidKey(h, key) || U32(h, 40) != 1 || U32(h, 44) != 1 ||
                    (priorFile && !carried && weight < 2)))
                {
                    Block(id);
                    key = Empty;
                    id = null;
                }
                var row = new Row { H = h, Raw = raw, Key = key, Live = live, First = epoch,
                    Weight = weight, Fingerprint = id, Order = rows.Count,
                    Repeated = priorFile && !carried && id != null };
                Row found;
                if (id != null)
                {
                    if (owners.TryGetValue(id, out found))
                    {
                        if (!found.Equals(row) && !blockAll && !blocked.Contains(id))
                        {
                            ++conflicts;
                            Block(id);
                        }
                    }
                    else owners.Add(id, row);
                }
                if (rows.TryGetValue(row, out found))
                {
                    found.Weight = Math.Min(MaxWeight, found.Weight + weight);
                    found.Repeated |= row.Repeated || found.First != epoch;
                }
                else rows.Add(row, row);
            }

            public void Read(string path, bool active)
            {
                using (var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
                using (var reader = new BinaryReader(stream))
                {
                    if (stream.Length > MaxBytes) throw new IOException("Geometry input exceeds 64 MiB.");
                    int index = 0;
                    while (stream.Position < stream.Length)
                    {
                        if (index >= (active ? MaxRows : 32768))
                            throw new IOException("Geometry record limit exceeded.");
                        byte[] h = reader.ReadBytes(Header);
                        if (h.Length != Header || U32(h, 0) != Record ||
                            U32(h, 4) < 512 || U32(h, 4) > 32768 || U32(h, 20) > MaxKey)
                        { ++interrupted; break; }
                        int k = (int)U32(h, 20), n = (int)U32(h, 4);
                        if (stream.Length - stream.Position < k + n + (active ? Indices : 0))
                        { ++interrupted; break; }
                        byte[] key = reader.ReadBytes(k), raw = reader.ReadBytes(n);
                        byte[] indices = active ? reader.ReadBytes(Indices) : Empty;
                        if (Checksum(h, key, raw, indices) != BitConverter.ToUInt64(h, 56))
                        { ++rejected; ++interrupted; break; }
                        Accept(h, key, raw, indices, index++, active);
                    }
                }
            }

            // Pending keys are private and never sent to the renderer.
            // Bind them to the exact prior archive. A changed archive loses
            // pending observations but still inherits all conflict vetoes.
            public void LoadEvidence(string file, string active)
            {
                if (!Exists(file)) return;
                try
                {
                    long size = new FileInfo(file).Length;
                    if (size < 80 || size > MaxPending + MaxBlocked * 32 + 80) throw new InvalidDataException();
                    byte[] bytes = File.ReadAllBytes(file);
                    int end = bytes.Length - 32;
                    using (var sha = SHA256.Create())
                    using (var input = new MemoryStream(bytes, 0, end, false))
                    using (var reader = new BinaryReader(input))
                    {
                        byte[] check = sha.ComputeHash(bytes, 0, end);
                        for (int i = 0; i < 32; ++i) if (check[i] != bytes[end+i]) throw new InvalidDataException();
                        if (reader.ReadUInt32() != Metadata) throw new InvalidDataException();
                        int n = reader.ReadInt32(), count = reader.ReadInt32();
                        blockAll = reader.ReadInt32() != 0;
                        if (n < 0 || n > MaxBlocked || count < 0 || count > MaxRows) throw new InvalidDataException();
                        byte[] digest = reader.ReadBytes(32);
                        for (int i = 0; i < n; ++i)
                        {
                            byte[] id = reader.ReadBytes(32);
                            if (id.Length != 32) throw new InvalidDataException();
                            blocked.Add(Convert.ToBase64String(id));
                        }
                        if (!Exists(active) || count == 0) return;
                        using (var stream = File.OpenRead(active))
                            if (!Same(digest, sha.ComputeHash(stream))) return;
                        for (int i = 0; i < count; ++i)
                        {
                            int index = reader.ReadInt32();
                            ulong epoch = reader.ReadUInt64();
                            int len = reader.ReadInt32();
                            if (index < 0 || index >= MaxRows || previous.ContainsKey(index) || len < 16 || len > MaxKey)
                                throw new InvalidDataException();
                            byte[] key = reader.ReadBytes(len);
                            if (key.Length != len) throw new InvalidDataException();
                            previous.Add(index, new Pending { Epoch = epoch, Key = key });
                        }
                        if (input.Position != end) throw new InvalidDataException();
                    }
                }
                catch (Exception e)
                {
                    if (!(e is EndOfStreamException) && !(e is InvalidDataException)) throw;
                    // Unknown veto state cannot safely authorize keyed replay.
                    previous.Clear(); blockAll = true; ++rejected;
                }
            }

            public void Compile(string archive, string evidence)
            {
                var all = new List<Row>(rows.Values);
                foreach (Row r in all)
                {
                    bool eligible = !blockAll && r.Fingerprint != null && !blocked.Contains(r.Fingerprint);
                    r.Direct = eligible && r.Repeated;
                    r.Pending = eligible && !r.Repeated;
                }
                all.Sort(delegate(Row a, Row b) {
                    int c = b.Weight.CompareTo(a.Weight);
                    if (c == 0) c = b.Direct.CompareTo(a.Direct);
                    return c == 0 ? a.Order.CompareTo(b.Order) : c;
                });
                // Every live key has survived conflict detection across the
                // entire input set, including rows evicted from the output.
                using (var pendingData = new MemoryStream())
                using (var notes = new BinaryWriter(pendingData))
                using (var sha = SHA256.Create())
                {
                    using (var output = new FileStream(archive, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        foreach (Row r in all)
                        {
                            byte[] key = r.Direct ? r.Key : Empty;
                            int bytes = Header + key.Length + r.Raw.Length + Indices;
                            if (records >= MaxRows || length + bytes > MaxBytes) { ++evicted; continue; }
                            if (r.Pending && pendingData.Length + 16 + r.Key.Length <= MaxPending)
                            {
                                notes.Write(records); notes.Write(r.First); notes.Write(r.Key.Length); notes.Write(r.Key);
                                ++pending;
                            }
                            byte[] h = r.H;
                            if (BuildIndices(r.Raw, (int)U32(h, 8), (int)U32(h, 12), (int)U32(h, 16), ib) != r.Live)
                                throw new InvalidDataException("Geometry changed during compilation.");
                            Put(h, 20, (ulong)key.Length, 4);
                            Put(h, 48, (ulong)r.Weight, 8);
                            Put(h, 56, Checksum(h, key, r.Raw, ib), 8);
                            output.Write(h, 0, Header);
                            output.Write(key, 0, key.Length);
                            output.Write(r.Raw, 0, r.Raw.Length);
                            output.Write(ib, 0, Indices);
                            ++records;
                            if (r.Direct) ++stable;
                            faces += r.Live;
                            length += bytes;
                        }
                        output.Flush(true);
                    }
                    using (var data = new MemoryStream())
                    using (var writer = new BinaryWriter(data))
                    {
                        writer.Write(Metadata); writer.Write(blocked.Count); writer.Write(pending); writer.Write(blockAll ? 1 : 0);
                        using (var input = File.OpenRead(archive)) writer.Write(sha.ComputeHash(input));
                        foreach (string id in blocked) writer.Write(Convert.FromBase64String(id));
                        pendingData.WriteTo(data);
                        writer.Write(sha.ComputeHash(data.GetBuffer(), 0, (int)data.Length));
                        using (var output = new FileStream(evidence, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                        {
                            data.WriteTo(output);
                            output.Flush(true);
                        }
                    }
                }
            }

            public void Report(string output, int spools, long elapsed)
            {
                int[] counts = { 1, spools, observed, interrupted, rejected, prior, conflicts, stable,
                    records - stable, records, faces, length, evicted, (int)Math.Min(int.MaxValue, elapsed),
                    pending, blocked.Count, blockAll ? 1 : 0, culled };
                using (var file = new FileStream(output, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                using (var writer = new StreamWriter(file, Encoding.ASCII))
                {
                    writer.WriteLine("Schema,Spools,Observed,Interrupted,Rejected,Previous,Conflicts,StableKeys,TopologyOnly,Records,LiveFaces,ArchiveBytes,Evicted,ElapsedMs,PendingKeys,BlockedKeys,BlockAll,SkippedEmpty");
                    writer.WriteLine(String.Join(",", Array.ConvertAll(counts, delegate(int n) { return n.ToString(CultureInfo.InvariantCulture); })));
                }
            }
        }

        static void Publish(string file, string destination)
        {
            if (Exists(destination)) File.Replace(file, destination, null);
            else File.Move(file, destination);
        }

        public static void Run(string cache, string[] inputs)
        {
            if (!Path.IsPathRooted(cache) || !Regex.IsMatch(Path.GetFileName(cache), @"\Alocal-[a-f0-9]{12}\z"))
                throw new IOException("Expected an absolute local Patrick generation.");
            string dir = Path.Combine(cache, "PatrickGeometry24");
            for (DirectoryInfo d = new DirectoryInfo(dir); d != null; d = d.Parent) Plain(d.FullName);
            if (inputs.Length > 4) throw new IOException("More than four geometry spools. Retained inputs.");
            var unique = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (string name in inputs)
            {
                if (!Regex.IsMatch(name, @"\Astudy-[0-9]{1,10}-[0-9]{1,20}\.bin\z") || !unique.Add(name))
                    throw new IOException("Unexpected study file.");
                Plain(Path.Combine(dir, name));
            }
            string active = Path.Combine(dir, "active24.bin"), meta = Path.Combine(dir, "private24.bin");
            string report = Path.Combine(cache, "patrick-bake24.csv");
            string suffix = "." + Guid.NewGuid().ToString("N") + ".tmp";
            var watch = Stopwatch.StartNew();
            using (var builder = new Builder())
            {
                bool old = Exists(active);
                if (old && new FileInfo(active).Length > MaxBytes) throw new IOException("Geometry archive exceeds 64 MiB.");
                builder.LoadEvidence(meta, active);
                if (old) builder.Read(active, true);
                foreach (string name in inputs) builder.Read(Path.Combine(dir, name), false);
                try
                {
                    builder.Compile(active + suffix, meta + suffix);
                    builder.Report(report + suffix, inputs.Length, watch.ElapsedMilliseconds);
                    // An interrupted publication cannot promote a partial key.
                    // Publish vetoes first and the public receipt last.
                    Publish(meta + suffix, meta);
                    Publish(active + suffix, active);
                    Publish(report + suffix, report);
                    foreach (string name in inputs)
                    {
                        string path = Path.Combine(dir, name);
                        Plain(path);
                        File.Delete(path);
                    }
                }
                finally
                {
                    File.Delete(meta + suffix);
                    File.Delete(active + suffix);
                    File.Delete(report + suffix);
                }
            }
        }
    }
}
