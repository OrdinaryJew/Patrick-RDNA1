// Windows PowerShell 5.1 Add-Type. Run under the Patrick launch/cache mutex.
// Each file is a candidate only. The destination's native check and keyed
// lookup still validate its content and compatibility before use.
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;

namespace Patrick.Test19
{
    public sealed class Transfer
    {
        public long Shaders, Assets, Moved, Bytes, Existing, Skipped;
    }

    public static class Seed
    {
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CreateHardLinkW(string newName, string existingName, IntPtr reserved);

        private sealed class Shard
        {
            public DirectoryInfo Source, Target;
            public bool IsAsset;
        }

        private static bool Key(string text, int length)
        {
            if (text.Length != length) return false;
            foreach (char c in text)
                if (!(c >= '0' && c <= '9') && !(c >= 'a' && c <= 'f')) return false;
            return true;
        }

        // Inspect the root and ancestors first so a missing child underneath
        // a junction cannot be mistaken for a fresh destination.
        private static bool Plain(DirectoryInfo dir)
        {
            var parents = new Stack<DirectoryInfo>();
            for (var p = dir; p != null; p = p.Parent) parents.Push(p);
            foreach (var parent in parents)
            {
                FileAttributes attributes;
                try { attributes = File.GetAttributes(parent.FullName); }
                catch (DirectoryNotFoundException) { return false; }
                catch (FileNotFoundException) { return false; }
                if ((attributes & (FileAttributes.Directory | FileAttributes.ReparsePoint)) != FileAttributes.Directory)
                    throw new IOException("Refusing redirected or non-directory cache path: " + parent.FullName);
            }
            return true;
        }

        private static void Collect(List<Shard> work, DirectoryInfo source, DirectoryInfo target, string name)
        {
            var from = new DirectoryInfo(Path.Combine(source.FullName, name));
            var to = new DirectoryInfo(Path.Combine(target.FullName, name));
            Plain(to);
            if (!Plain(from)) return;
            foreach (var dir in from.EnumerateDirectories())
            {
                if (!Key(dir.Name, 2)) continue;
                var output = new DirectoryInfo(Path.Combine(to.FullName, dir.Name));
                if (!Plain(dir)) continue;
                Plain(output);
                work.Add(new Shard { Source = dir, Target = output, IsAsset = name == "PatrickLayouts16" });
            }
        }

        // Source and destination must be distinct local generation roots.
        // CreateHardLinkW is create-only. Never remove, replace or copy a
        // collision. Cache writers must publish by rename, not in-place writes.
        public static Transfer Link(string source, string target, Action<int, int, long> progress)
        {
            return LinkRequired(source, target, progress, null);
        }

        // A changed translator invalidates source-bound keys. Only consider
        // entries explicitly requested by the destination in that case.
        // Manifest strings are filter values only, never filesystem paths.
        public static Transfer LinkRequired(string source, string target, Action<int, int, long> progress, string manifest)
        {
            HashSet<string> wanted = null;
            if (manifest != null)
            {
                // A truncated, duplicate or malformed inventory cannot
                // authorize linking records from a different translator.
                if (!File.Exists(manifest)) return new Transfer();
                wanted = new HashSet<string>(StringComparer.Ordinal);
                using (var reader = File.OpenText(manifest))
                {
                    string header = reader.ReadLine();
                    int count;
                    if (header == null || !header.StartsWith("Patrick17/2 ", StringComparison.Ordinal) ||
                        !Int32.TryParse(reader.ReadLine(), out count) || count < 2)
                        return new Transfer();
                    for (int i = 0; i < count; ++i)
                    {
                        string line = reader.ReadLine();
                        if (line == null) return new Transfer();
                        string[] parts = line.Split('|');
                        long bytes, ticks;
                        if (parts.Length != 3 || !wanted.Add(parts[0]) ||
                            !Int64.TryParse(parts[1], out bytes) || bytes <= 32 ||
                            !Int64.TryParse(parts[2], out ticks) || ticks < 0 || ticks > DateTime.MaxValue.Ticks)
                            return new Transfer();
                    }
                    if (reader.ReadLine() != "END" || reader.ReadLine() != null) return new Transfer();
                }
            }
            return Stage(source, target, progress, wanted, false);
        }

        // The caller has checked both hardware buckets. Keep the source
        // name until the native checker and the inventory check both pass.
        public static Transfer StagePipelines(string source, string target, Action<int, int, long> progress)
        {
            return Stage(source, target, progress, null, true);
        }

        private static Transfer Stage(string source, string target, Action<int, int, long> progress,
            HashSet<string> wanted, bool pipelines)
        {
            var result = new Transfer();
            var from = new DirectoryInfo(source);
            var to = new DirectoryInfo(target);
            if (from.Root.FullName.Length != 3 ||
                !String.Equals(from.Root.FullName, to.Root.FullName, StringComparison.OrdinalIgnoreCase))
                return result;
            string left = from.FullName.TrimEnd('\\', '/') + "\\";
            string right = to.FullName.TrimEnd('\\', '/') + "\\";
            if (left.StartsWith(right, StringComparison.OrdinalIgnoreCase) ||
                right.StartsWith(left, StringComparison.OrdinalIgnoreCase))
                throw new IOException("Cache roots must be disjoint.");
            if (!Plain(from)) return result;
            Plain(to);

            // No manifests or mutable creation logs enter this work list.
            var work = new List<Shard>();
            if (pipelines) Collect(work, from, to, Path.Combine("pipelines", "blobs"));
            else
            {
                Collect(work, from, to, "shaders");
                Collect(work, from, to, "PatrickLayouts16");
            }
            int done = 0;
            foreach (var shard in work)
            {
                if (!Plain(shard.Source)) throw new IOException("Cache source disappeared.");
                bool ready = Plain(shard.Target);
                foreach (var file in shard.Source.EnumerateFiles())
                {
                    if (!Key(file.Name, pipelines ? 30 : 62)) continue;
                    if (wanted != null && !wanted.Contains(Path.Combine(
                        shard.IsAsset ? "PatrickLayouts16" : "shaders", shard.Source.Name, file.Name))) continue;
                    if ((file.Attributes & (FileAttributes.ReparsePoint | FileAttributes.Directory)) != 0)
                    {
                        result.Skipped++;
                        continue;
                    }
                    long bytes = file.Length;
                    if (bytes <= 32 || bytes > (256L << 20))
                    {
                        result.Skipped++;
                        continue;
                    }
                    if (!ready)
                    {
                        Directory.CreateDirectory(shard.Target.FullName);
                        if (!Plain(shard.Target)) throw new IOException("Cache destination disappeared.");
                        ready = true;
                    }
                    string dest = Path.Combine(shard.Target.FullName, file.Name);
                    if (CreateHardLinkW(dest, file.FullName, IntPtr.Zero))
                    {
                        if (pipelines) result.Moved++;
                        else if (shard.IsAsset) result.Assets++;
                        else result.Shaders++;
                        result.Bytes += bytes;
                    }
                    else
                    {
                        int error = Marshal.GetLastWin32Error();
                        if (error == 80 || error == 183) result.Existing++;
                        else
                        {
                            result.Skipped++;
                            // Unsupported filesystem, different volume, invalid
                            // operation, denied access or exhausted space. Stop after one miss.
                            if (error == 1 || error == 5 || error == 17 || error == 50 ||
                                error == 87 || error == 112 || error == 120 || error == 1314) return result;
                        }
                    }
                }
                done++;
                if (progress != null) progress(done, work.Count, result.Shaders + result.Assets + result.Moved);
            }
            return result;
        }
    }
}
