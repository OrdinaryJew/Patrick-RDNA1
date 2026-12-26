// Windows PowerShell 5.1. Enumerate directory metadata without allocating
// a PowerShell pipeline object for every shader. Only native code accepts
// a shader, validates its contents or decides whether the driver can reuse it.
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace Patrick.Test17
{
    public sealed class CacheIndex
    {
        public int Shaders, Assets, Warm, Blobs, Invalid;
        public long AssetBytes, LatestInput, BlobBytes;
        public string Inputs, PreviousInputs;
        private readonly List<string> broken28 = new List<string>();
        private readonly HashSet<string> entries = new HashSet<string>(StringComparer.Ordinal);

        static IEnumerable<FileInfo> Files(string path, bool game, bool entireTree = false)
        {
            var stack = new Stack<DirectoryInfo>();
            stack.Push(new DirectoryInfo(path));
            while (stack.Count > 0)
            {
                DirectoryInfo folder = stack.Pop();
                if ((folder.Attributes & FileAttributes.ReparsePoint) != 0)
                    throw new IOException("Redirected folder " + folder.FullName);
                foreach (FileSystemInfo item in folder.EnumerateFileSystemInfos())
                {
                    if ((item.Attributes & FileAttributes.ReparsePoint) != 0)
                    {
                        if (game) continue; // Native discovery does not follow links.
                        throw new IOException("Redirected cache entry " + item.FullName);
                    }
                    if (item is DirectoryInfo)
                    {
                        if (!game && !entireTree && folder.FullName == path && folder.Name != "PatrickLayouts16"
                            && item.Name != "shaders" && item.Name != "PatrickLayouts16" && item.Name != "pipelines")
                            continue;
                        stack.Push((DirectoryInfo)item);
                    }
                    else yield return (FileInfo)item;
                }
            }
        }

        static bool Hex(string name, int length)
        {
            if (name.Length != length) return false;
            foreach (char c in name)
                if (!(c >= '0' && c <= '9') && !(c >= 'a' && c <= 'f')) return false;
            return true;
        }

        // The native warm bucket covers the adapter, driver, console, wave
        // mode and stub shader. Never guess between multiple driver versions.
        public static string DriverBucket(string root)
        {
            const string prefix = "warmed-pipelines-v1-";
            var dir = new DirectoryInfo(Path.Combine(root, "shaders"));
            if (!dir.Exists || Redirected(dir)) return null;
            string bucket = null;
            foreach (var f in dir.EnumerateFiles(prefix + "*.bin"))
            {
                if (bucket != null || Redirected(f) || f.Length < 96 ||
                    f.Length > (1048576L + 2) * 32 || f.Length % 32 != 0 ||
                    f.Name.Length != prefix.Length + 64 + 4) return null;
                bucket = f.Name.Substring(prefix.Length, 64);
                if (!Hex(bucket, 64)) return null;
                using (var reader = new BinaryReader(f.OpenRead()))
                {
                    var bytes = reader.ReadBytes(32);
                    if (BitConverter.ToString(bytes).Replace("-", "").ToLowerInvariant() != bucket)
                        return null;
                }
            }
            return bucket;
        }

        static bool Redirected(FileSystemInfo item)
        {
            return (item.Attributes & FileAttributes.ReparsePoint) != 0;
        }

        static bool PipelineHeader(FileInfo f)
        {
            if (f.Length <= 32 || Redirected(f)) return false;
            using (var reader = new BinaryReader(f.OpenRead()))
            {
                return Encoding.ASCII.GetString(reader.ReadBytes(8)) == "VICBLOB1"
                    && reader.ReadUInt64() == (ulong)(f.Length - 32)
                    && reader.ReadBytes(16).Length == 16;
            }
        }

        public sealed class Transfer
        {
            public int Moved, Existing, Skipped;
            public long Bytes;
        }

        // Call under the launcher mutex, with both parents checked for links.
        // Only move the ordinary Windows cache. Never import replay manifests,
        // PIX captures, driver fingerprint lists or any shader/layout files.
        public static Transfer MovePipelines(string source, string target, string bucket, Action<int,int,long> progress)
        {
            var result = new Transfer();
            var from = new DirectoryInfo(Path.Combine(source, "pipelines", "blobs"));
            var to = new DirectoryInfo(Path.Combine(target, "pipelines", "blobs"));
            if (!from.Exists || Redirected(from) || Redirected(from.Parent) ||
                (to.Parent.Exists && Redirected(to.Parent)) || (to.Exists && Redirected(to)) ||
                !String.Equals(from.Root.FullName, to.Root.FullName, StringComparison.OrdinalIgnoreCase) ||
                String.Equals(from.FullName, to.FullName, StringComparison.OrdinalIgnoreCase) ||
                String.IsNullOrEmpty(bucket) || DriverBucket(source) != bucket || DriverBucket(target) != bucket)
                return result;

            int current = 0;
            var shards = from.GetDirectories();
            foreach (var shard in shards)
            {
                if (progress != null) progress(++current, shards.Length, result.Moved);
                if (!Hex(shard.Name, 2) || Redirected(shard)) continue;
                var dest = new DirectoryInfo(Path.Combine(to.FullName, shard.Name));
                if (dest.Exists && Redirected(dest)) { result.Skipped++; continue; }
                foreach (var f in shard.EnumerateFiles())
                {
                    if (!Hex(f.Name, 30)) continue;
                    string path = Path.Combine(dest.FullName, f.Name);
                    if (File.Exists(path)) { result.Existing++; continue; }
                    try
                    {
                        // A native lookup still verifies the complete shader/state
                        // key, payload checksum and D3D driver acceptance.
                        if (!PipelineHeader(f)) { result.Skipped++; continue; }
                        long bytes = f.Length;
                        if (!dest.Exists) { dest.Create(); dest.Refresh(); }
                        if (Redirected(dest)) { result.Skipped++; break; }
                        File.Move(f.FullName, path); // same volume, no overwrite
                        result.Moved++;
                        result.Bytes += bytes;
                    }
                    catch (IOException) { result.Skipped++; }
                    catch (UnauthorizedAccessException) { result.Skipped++; }
                }
            }
            return result;
        }

        // Invoked only after the native content check has completed, and only
        // for a known, marked cache. Never delete a directory recursively.
        public static Transfer Retire(string source, string target, bool obsolete, Action<int,int,long> progress)
        {
            var report = new Transfer();
            source = new DirectoryInfo(source).FullName;
            target = new DirectoryInfo(target).FullName;
            if (String.Equals(source, target, StringComparison.OrdinalIgnoreCase))
                throw new IOException("The selected cache cannot be retired");
            foreach (string name in new [] { "pipelines", "shaders", "PatrickLayouts16" })
            {
                bool driver = name == "pipelines";
                string folder = driver ? Path.Combine(name, "blobs") : name;
                var dir = new DirectoryInfo(Path.Combine(source, folder));
                if (!dir.Exists || Redirected(dir) || Redirected(dir.Parent)) continue;
                var buckets = dir.GetDirectories();
                int n = 0;
                foreach (var bucket in buckets)
                {
                    if (progress != null) progress(++n, buckets.Length, report.Moved);
                    if (!Hex(bucket.Name, 2) || Redirected(bucket)) continue;
                    var dst = new DirectoryInfo(Path.Combine(target, folder, bucket.Name));
                    if (dst.Exists && Redirected(dst)) continue;
                    foreach (var f in bucket.EnumerateFiles())
                    {
                        if (Redirected(f) || !Hex(f.Name, driver ? 30 : 62)) continue;
                        // Exact verified replacements only, except the superseded
                        // Test 17 translator whose output keys have all changed.
                        if (driver || !obsolete)
                        {
                            var replacement = new FileInfo(Path.Combine(dst.FullName, f.Name));
                            if (!replacement.Exists || Redirected(replacement) || replacement.Length <= 32) continue;
                        }
                        try
                        {
                            long length = f.Length;
                            f.Delete();
                            report.Moved++;
                            report.Bytes += length;
                        }
                        catch (IOException) { report.Skipped++; }
                        catch (UnauthorizedAccessException) { report.Skipped++; }
                    }
                    try { bucket.Delete(false); } catch (IOException) { } catch (UnauthorizedAccessException) { }
                }
            }
            return report;
        }

        public static CacheIndex Scan(string root, bool assetsOnly)
        {
            return Scan(root, assetsOnly, false);
        }

        // Check every descendant for links when transferring a whole local
        // generation, even outside the three known cache payload folders.
        public static CacheIndex Scan(string root, bool assetsOnly, bool entireTree)
        {
            var result = new CacheIndex();
            root = new DirectoryInfo(root).FullName;
            string layouts = Path.Combine(root, "PatrickLayouts16");
            if (assetsOnly && !Directory.Exists(layouts)) return result;
            foreach (FileInfo f in Files(assetsOnly ? layouts : root, false, entireTree))
            {
                string relative = f.FullName.Substring(root.Length + 1);
                string[] parts = relative.Split(Path.DirectorySeparatorChar);
                if (parts.Length < 2) continue;
                bool asset = parts[0] == "PatrickLayouts16";
                bool shader = parts[0] == "shaders";
                if (asset && assetsOnly)
                {
                    result.Assets++;
                    result.AssetBytes += f.Length;
                    continue;
                }
                if ((asset || shader) && parts.Length == 3 && Hex(parts[1],2) && Hex(f.Name,62))
                {
                    // Native entries include a 32-byte integrity trailer.
                    if (f.Length <= 32) { result.Invalid++; result.broken28.Add(relative); continue; }
                    if (asset) { result.Assets++; result.AssetBytes += f.Length; }
                    else result.Shaders++;
                }
                else if (shader && parts.Length == 2 && f.Name.StartsWith("warmed-pipelines-v1-",
                    StringComparison.Ordinal) && f.Name.EndsWith(".bin", StringComparison.Ordinal) && f.Length > 0)
                    result.Warm++;
                else
                {
                    if (parts.Length == 4 && parts[0] == "pipelines" && parts[1] == "blobs"
                        && Hex(parts[2], 2) && Hex(f.Name, 30) && f.Length > 32) { result.Blobs++; result.BlobBytes += f.Length; }
                    continue;
                }
                result.entries.Add(relative + "|" + f.Length + "|" + f.LastWriteTimeUtc.Ticks);
            }
            return result;
        }

        // Restrict the input scan to the same files as native discovery.
        // Option 1 additionally verifies payloads in the native checker.
        public static CacheIndex Sources(string exe, string settings)
        {
            return Sources(exe, settings, null);
        }

        // Fingerprint both pins from one enumeration and one driver query.
        public static CacheIndex Sources(string exe, string settings, string previous)
        {
            var result = new CacheIndex();
            string dir = new DirectoryInfo(Path.GetDirectoryName(exe)).FullName;
            var rows = new List<string>();
            foreach (FileInfo f in Files(dir,true))
            {
                if (f.Length > (2L << 30)) continue;
                long ticks = f.LastWriteTimeUtc.Ticks;
                result.LatestInput = Math.Max(result.LatestInput,ticks);
                rows.Add(f.FullName.Substring(dir.Length+1) + "|" + f.Length + "|" + ticks);
            }
            rows.Sort(StringComparer.Ordinal);
            string listing = "\n" + String.Join("\n", rows);
            using (var sha = SHA256.Create())
            {
                result.Inputs = Convert.ToBase64String(sha.ComputeHash(Encoding.UTF8.GetBytes(
                    exe + "\n" + settings + listing)));
                if (previous != null)
                    result.PreviousInputs = Convert.ToBase64String(sha.ComputeHash(Encoding.UTF8.GetBytes(
                        exe + "\n" + previous + listing)));
            }
            return result;
        }

        // A required set, not just a count. Extra files written during play are fine.
        // No line in this local index is ever interpreted as a filesystem path.
        public bool Covers(string file, string inputs)
        {
            using (var reader = new StreamReader(file))
            {
                string header = reader.ReadLine();
                if (header == null || !header.StartsWith("Patrick17/2 ", StringComparison.Ordinal)) return false;
                if (!String.IsNullOrEmpty(inputs) && header != "Patrick17/2 " + inputs) return false;
                int n;
                if (!Int32.TryParse(reader.ReadLine(),out n) || n < 2 || n > entries.Count) return false;
                var seen = new HashSet<string>(StringComparer.Ordinal);
                for (int i=0; i<n; ++i)
                {
                    string row = reader.ReadLine();
                    if (row == null || !entries.Contains(row) || !seen.Add(row)) return false;
                }
                return reader.ReadLine() == "END" && reader.ReadLine() == null;
            }
        }

        // Use only after native content verification. Moving or regenerating
        // a record can change its timestamp. A driver warm list can also grow.
        public bool CoversVerified(string file, string inputs)
        {
            return CheckRequired(file, inputs, false) == true;
        }

        // A valid, unchanged prior inventory must not silently shrink during
        // repair. Missing or obsolete metadata instead requires a fresh scan.
        public bool PriorRequiredPresent(string file, string inputs)
        {
            return CheckRequired(file, inputs, true) != false;
        }

        // Null means the old inventory cannot establish a requirement. Parse
        // the entire manifest before reporting any missing key. Never use
        // paths in the manifest to open, replace or delete files.
        private bool? CheckRequired(string file, string inputs, bool keysOnly)
        {
            if (String.IsNullOrEmpty(inputs) || !File.Exists(file)) return null;
            var required = new Dictionary<string, long>(StringComparer.Ordinal);
            int remaining = 0;
            using (var reader = new StreamReader(file))
            {
                if (reader.ReadLine() != "Patrick17/2 " + inputs) return null;
                int n;
                if (!Int32.TryParse(reader.ReadLine(), NumberStyles.None, CultureInfo.InvariantCulture, out n)
                    || n < 2) return null;
                for (int i = 0; i < n; ++i)
                {
                    string row = reader.ReadLine();
                    if (row == null) return null;
                    string[] fields = row.Split('|');
                    long size, ticks;
                    if (fields.Length != 3 || required.ContainsKey(fields[0])
                        || !Int64.TryParse(fields[1], NumberStyles.None, CultureInfo.InvariantCulture, out size)
                        || !Int64.TryParse(fields[2], NumberStyles.None, CultureInfo.InvariantCulture, out ticks)
                        || ticks > DateTime.MaxValue.Ticks || size <= 32) return null;
                    string[] parts = fields[0].Split(Path.DirectorySeparatorChar);
                    bool warm = parts.Length == 2 && parts[0] == "shaders";
                    if (warm)
                    {
                        const string prefix = "warmed-pipelines-v1-";
                        string name = parts[1];
                        if (name.Length != prefix.Length + 64 + 4 ||
                            !name.StartsWith(prefix, StringComparison.Ordinal) ||
                            !name.EndsWith(".bin", StringComparison.Ordinal) ||
                            !Hex(name.Substring(prefix.Length, 64), 64) ||
                            size % 32 != 0 || size > (1048576L + 2) * 32) return null;
                    }
                    else if (parts.Length != 3 || (parts[0] != "shaders" && parts[0] != "PatrickLayouts16")
                        || !Hex(parts[1], 2) || !Hex(parts[2], 62)) return null;
                    required.Add(fields[0], warm ? 0 : size);
                    if (!keysOnly || !warm) remaining++;
                }
                if (reader.ReadLine() != "END" || reader.ReadLine() != null) return null;
            }

            foreach (string entry in entries)
            {
                int bar = entry.IndexOf('|');
                if (bar < 0) continue;
                string key = entry.Substring(0, bar);
                long expected;
                if (!required.TryGetValue(key, out expected) || (keysOnly && expected == 0)) continue;
                if (!keysOnly && expected != 0)
                {
                    long actual;
                    if (!Int64.TryParse(entry.Split('|')[1], NumberStyles.None, CultureInfo.InvariantCulture, out actual)
                        || actual != expected) return false;
                }
                required.Remove(key);
                if (--remaining == 0) return true;
            }
            return remaining == 0;
        }

        // Test 28. Active gameplay appends variant observations and can grow
        // the warm list. Neither is an identity for another shader. The ABI,
        // game, driver, preparation receipt, layout audit and frozen pair
        // list must still agree before trusting even one inventory row.
        public sealed class Changes28
        {
            public int Unchanged, Missing;
            public string Previous;
            public readonly List<string> Check = new List<string>();
            internal Dictionary<string,string> Required;
        }

        static string Request28(string relative)
        {
            string[] p = relative.Split(Path.DirectorySeparatorChar);
            if (p.Length == 3 && Hex(p[1], 2) && Hex(p[2], 62))
            {
                if (p[0] == "shaders") return "shader " + p[1] + p[2];
                if (p[0] == "PatrickLayouts16") return "layout " + p[1] + p[2];
            }
            const string prefix = "warmed-pipelines-v1-";
            if (p.Length == 2 && p[0] == "shaders" && p[1].Length == prefix.Length + 68 &&
                p[1].StartsWith(prefix, StringComparison.Ordinal) && p[1].EndsWith(".bin", StringComparison.Ordinal))
            {
                string key = p[1].Substring(prefix.Length,64);
                if (Hex(key,64)) return "warm " + key;
            }
            return null;
        }

        static string RowKey28(string row)
        {
            if (String.IsNullOrEmpty(row) || row.Length > 160) return null;
            string[] p = row.Split('|');
            long size, ticks;
            if (p.Length != 3 || !Int64.TryParse(p[1], NumberStyles.None, CultureInfo.InvariantCulture, out size) ||
                !Int64.TryParse(p[2], NumberStyles.None, CultureInfo.InvariantCulture, out ticks) ||
                size <= 32 || ticks > DateTime.MaxValue.Ticks) return null;
            return Request28(p[0]);
        }

        public Changes28 Compare28(string file, string stamp)
        {
            var manifest = new FileInfo(file);
            if (!manifest.Exists || Redirected(manifest) || manifest.Length > 128L*1024*1024) return null;
            var result = new Changes28();
            var required = new Dictionary<string,string>(StringComparer.Ordinal);
            using (var reader = manifest.OpenText())
            {
                string header = reader.ReadLine();
                const string prefix = "Patrick17/2 ";
                if (header == null || !header.StartsWith(prefix, StringComparison.Ordinal)) return null;
                result.Previous = header.Substring(prefix.Length);
                // The game digest is base64 and can itself contain '/'.
                string[] now = stamp.Split('/'), old = result.Previous.Split('/');
                if (now.Length < 5 || now.Length != old.Length) return null;
                for (int i=0; i<now.Length; ++i)
                    if (i != now.Length-2 && now[i] != old[i]) return null;
                int n;
                if (!Int32.TryParse(reader.ReadLine(), NumberStyles.None, CultureInfo.InvariantCulture, out n)
                    || n < 2 || n > 800000) return null;
                for (int i=0; i<n; ++i)
                {
                    string row = reader.ReadLine();
                    string key = RowKey28(row);
                    if (key == null || required.ContainsKey(key)) return null;
                    required.Add(key,row);
                }
                if (reader.ReadLine() != "END" || reader.ReadLine() != null) return null;
            }
            result.Required = required;
            int present = 0;
            foreach (string row in entries)
            {
                string current = RowKey28(row);
                if (current == null) return null;
                string prior;
                if (required.TryGetValue(current,out prior)) present++;
                if (row == prior) result.Unchanged++;
                else result.Check.Add(current);
            }
            foreach (string broken in broken28)
            {
                string request = Request28(broken);
                if (request == null) return null;
                result.Check.Add(request);
            }
            result.Missing = required.Count - present;
            return result;
        }

        // Only independent old->new pairs may enter the read-only native
        // verifier. Never derive an arbitrary path from a journal or index.
        static string Address28(string root, string key)
        {
            string[] words = key.Split(' ');
            if (words.Length != 2 || !Hex(words[1],64) || (words[0] != "shader" && words[0] != "layout"))
                throw new IOException("Invalid cache key");
            return Path.Combine(root,words[0] == "shader" ? "shaders" : "PatrickLayouts16",
                                words[1].Substring(0,2),words[1].Substring(2));
        }

        static bool Same28(string root, string key, string expected)
        {
            var file = new FileInfo(Address28(root,key));
            if (!file.Exists || Redirected(file) || Redirected(file.Directory) || Redirected(file.Directory.Parent))
                return false;
            return expected == file.FullName.Substring(root.Length+1) + "|" + file.Length + "|" + file.LastWriteTimeUtc.Ticks;
        }

        public Transfer Retire28(string root, string runtime, string stamp)
        {
            var report = new Transfer();
            root = new DirectoryInfo(root).FullName;
            string journal = Path.Combine(root,"patrick-retire28.txt");
            string index = Path.Combine(root,"patrick-index17.txt");
            var plan = Compare28(index,stamp);
            if (plan == null || plan.Missing != 0 || Invalid != 0) throw new IOException("Unconfirmed inventory");
            var actual = new Dictionary<string,string>(StringComparer.Ordinal);
            foreach (string row in entries) actual.Add(RowKey28(row),row);
            var requested = new Dictionary<string,string[]>(StringComparer.Ordinal);
            var seen = new HashSet<string>(StringComparer.Ordinal);
            foreach (string row in File.ReadLines(journal))
            {
                string[] f = row.Split(',');
                if (f.Length != 3 || (f[0] != "S" && f[0] != "A") || !Hex(f[1],64) || !Hex(f[2],64) || f[1] == f[2])
                { report.Skipped++; continue; } // includes an interrupted final line
                string tag = f[0] == "S" ? "shader " : "layout ";
                string before = tag + f[1], after = tag + f[2];
                if (seen.Contains(before) || seen.Contains(after) || !actual.ContainsKey(before) || !actual.ContainsKey(after))
                    continue;
                if (!Same28(root,before,actual[before]) || !Same28(root,after,actual[after])) continue;
                seen.Add(before);
                seen.Add(after);
                requested.Add(row,new string[]{before,after});
            }
            if (requested.Count == 0) return report;

            string list = Path.Combine(runtime,"verify28-" + Guid.NewGuid().ToString("N") + ".txt");
            var accepted = new HashSet<string>(StringComparer.Ordinal);
            try
            {
                using (var w = new StreamWriter(new FileStream(list,FileMode.CreateNew,FileAccess.Write)))
                    foreach (string row in requested.Keys) w.WriteLine(row);
                var info = new System.Diagnostics.ProcessStartInfo(Path.Combine(runtime,"vodka.exe"),
                                        "patrick-check-cache \"" + root + "\"");
                info.WorkingDirectory = runtime;
                info.UseShellExecute = false;
                info.CreateNoWindow = true;
                info.RedirectStandardOutput = true;
                info.RedirectStandardError = true;
                info.EnvironmentVariables.Remove("PATRICK_CHECK_DELTA28");
                info.EnvironmentVariables["PATRICK_RETIRE_VERIFY28"] = list;
                using (var child = System.Diagnostics.Process.Start(info))
                {
                    var error = child.StandardError.ReadToEndAsync();
                    bool complete = false, bad = false;
                    string line;
                    while ((line=child.StandardOutput.ReadLine()) != null)
                    {
                        if (!line.StartsWith("PATRICK_",StringComparison.Ordinal)) continue;
                        if (complete) bad = true;
                        if (line.StartsWith("PATRICK_SAFE ",StringComparison.Ordinal))
                        {
                            string receipt = line.Substring("PATRICK_SAFE ".Length);
                            if (!requested.ContainsKey(receipt) || !accepted.Add(receipt)) bad = true;
                        }
                        else if (line == "PATRICK_END " + requested.Count + " " + accepted.Count) complete = true;
                        else bad = true;
                    }
                    child.WaitForExit();
                    error.Wait();
                    if (bad || !complete || child.ExitCode != 0) throw new IOException("Incomplete replacement proof");
                }
            }
            finally { File.Delete(list); }

            report.Skipped += requested.Count-accepted.Count;
            var next = new CacheIndex();
            foreach (string match in accepted)
            {
                string[] pair = requested[match];
                if (!Same28(root,pair[0],actual[pair[0]]) || !Same28(root,pair[1],actual[pair[1]]))
                    throw new IOException("Replacement changed before publication");
                plan.Required.Remove(pair[0]);
                plan.Required[pair[1]] = actual[pair[1]];
            }
            if (accepted.Count == 0 || plan.Required.Count < 2) return report;
            foreach (string row in plan.Required.Values) next.entries.Add(row);
            // Replace the requirement first. A crash can leave an extra file,
            // never a selector requiring a file that has already been removed.
            next.Save(index,plan.Previous);
            foreach (string match in accepted)
            {
                string[] pair = requested[match];
                if (!Same28(root,pair[0],actual[pair[0]]) || !Same28(root,pair[1],actual[pair[1]]))
                { report.Skipped++; continue; }
                var file = new FileInfo(Address28(root,pair[0]));
                long size = file.Length;
                file.Delete();
                report.Moved++;
                report.Bytes += size;
            }
            return report;
        }

        public void Save(string file, string inputs)
        {
            string temp = file + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                using (var writer = new StreamWriter(new FileStream(temp,FileMode.CreateNew,FileAccess.Write)))
                {
                    writer.WriteLine("Patrick17/2 " + inputs);
                    writer.WriteLine(entries.Count);
                    foreach (string row in entries) writer.WriteLine(row);
                    writer.WriteLine("END");
                }
                if (File.Exists(file)) File.Replace(temp,file,null);
                else File.Move(temp,file);
            }
            finally { if (File.Exists(temp)) File.Delete(temp); }
        }
    }
}
