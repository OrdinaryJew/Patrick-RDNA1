// Windows PowerShell 5.1. Enumerate directory metadata without allocating
// a PowerShell pipeline object for every shader. Only native code accepts
// a shader, validates its contents or decides whether the driver can reuse it.
using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace Patrick.Test17
{
    public sealed class CacheIndex
    {
        public int Shaders, Assets, Warm, Blobs, Invalid;
        public long AssetBytes, LatestInput;
        public string Inputs;
        private readonly HashSet<string> entries = new HashSet<string>(StringComparer.Ordinal);

        static IEnumerable<FileInfo> Files(string path, bool game)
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
                        if (!game && folder.FullName == path && folder.Name != "PatrickLayouts16"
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

        public static CacheIndex Scan(string root, bool assetsOnly)
        {
            var result = new CacheIndex();
            root = new DirectoryInfo(root).FullName;
            string layouts = Path.Combine(root, "PatrickLayouts16");
            if (assetsOnly && !Directory.Exists(layouts)) return result;
            foreach (FileInfo f in Files(assetsOnly ? layouts : root, false))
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
                    if (f.Length <= 32) { result.Invalid++; continue; }
                    if (asset) { result.Assets++; result.AssetBytes += f.Length; }
                    else result.Shaders++;
                }
                else if (shader && parts.Length == 2 && f.Name.StartsWith("warmed-pipelines-v1-",
                    StringComparison.Ordinal) && f.Name.EndsWith(".bin", StringComparison.Ordinal) && f.Length > 0)
                    result.Warm++;
                else
                {
                    if (parts.Length >= 3 && Array.IndexOf(parts,"blobs") >= 0 && f.Length > 0) result.Blobs++;
                    continue;
                }
                result.entries.Add(relative + "|" + f.Length + "|" + f.LastWriteTimeUtc.Ticks);
            }
            return result;
        }

        // Restrict the input scan to the same files as native discovery.
        // A full native rescan remains available for same-size, preserved-time edits.
        public static CacheIndex Sources(string exe, string settings)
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
            using (var sha = SHA256.Create())
                result.Inputs = Convert.ToBase64String(sha.ComputeHash(Encoding.UTF8.GetBytes(
                    exe + "\n" + settings + "\n" + String.Join("\n",rows))));
            return result;
        }

        // A required set, not just a count. Extra files written during play are fine.
        // No line in this local index is ever interpreted as a filesystem path.
        public bool Covers(string file, string inputs)
        {
            using (var reader = new StreamReader(file))
            {
                if (reader.ReadLine() != "Patrick17/1 " + inputs) return false;
                int n;
                if (!Int32.TryParse(reader.ReadLine(),out n) || n < 2 || n > entries.Count) return false;
                for (int i=0; i<n; ++i)
                {
                    string row = reader.ReadLine();
                    if (row == null || !entries.Contains(row)) return false;
                }
                return reader.ReadLine() == "END" && reader.ReadLine() == null;
            }
        }

        public void Save(string file, string inputs)
        {
            string temp = file + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                using (var writer = new StreamWriter(new FileStream(temp,FileMode.CreateNew,FileAccess.Write)))
                {
                    writer.WriteLine("Patrick17/1 " + inputs);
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
