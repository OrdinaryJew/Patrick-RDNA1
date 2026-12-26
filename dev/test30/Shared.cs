// Windows PowerShell 5.1. A directory rename retains every file, including
// archived geometry and shader records unknown to the current launcher.
// The migration proof compares names, sizes and write times on both sides.
// Content validation is still done by the normal shader and geometry readers.
using System;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test30
{
    public sealed class SharedInventory
    {
        public long Files, Bytes;
        public string Digest;
        static readonly Regex Folder = new Regex(@"\Alocal-[a-f0-9]{12}\z");
        static readonly Regex Metadata = new Regex(
            @"\A(?:active\.txt|observed16\.csv|local-[0-9a-f]{12}\.(?:previous|tmp)|[0-9a-f]{32}\.tmp(?:\.bak)?)\z");

        static void Plain(FileSystemInfo item)
        {
            if ((item.Attributes & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Refusing redirected cache entry " + item.Name);
        }

        void Visit(DirectoryInfo dir, BinaryWriter writer, int depth)
        {
            if (depth > 24) throw new IOException("Unexpected cache directory depth.");
            Plain(dir);
            FileSystemInfo[] entries = dir.GetFileSystemInfos();
            Array.Sort(entries, (a,b) => StringComparer.Ordinal.Compare(a.Name,b.Name));
            foreach (FileSystemInfo entry in entries)
            {
                Plain(entry);
                var child = entry as DirectoryInfo;
                if (depth == 0)
                {
                    // The owner stamp is replaced atomically and checked separately.
                    if (entry.Name == ".patrick-cache" && child == null) continue;
                    var allowed = child != null ? Folder : Metadata;
                    if (!allowed.IsMatch(entry.Name))
                        throw new IOException("Unexpected entry in the Patrick inventory root: " + entry.Name);
                }
                writer.Write(depth);
                writer.Write(entry.Name);
                writer.Write(child != null);
                if (child != null) { Visit(child, writer, depth + 1); continue; }
                var f = (FileInfo)entry;
                checked { ++Files; Bytes += f.Length; }
                writer.Write(f.Length);
                writer.Write(f.LastWriteTimeUtc.Ticks);
                // Include the selection, index and the PC geometry receipt.
                // Never rehash the large cache of native payloads for a rename.
                if (f.Name == "active.txt" || f.Name == "patrick-index17.txt" ||
                    f.Name == "pc-index25.txt" || f.Name == "patrick-replay29.txt")
                {
                    if (f.Length > 128L * 1024 * 1024) throw new IOException("Oversized Patrick cache metadata.");
                    using (var input = f.OpenRead())
                    using (var sha = SHA256.Create()) writer.Write(sha.ComputeHash(input));
                }
            }
        }

        public static SharedInventory Inspect(string root)
        {
            var result = new SharedInventory();
            using (var sha = SHA256.Create())
            using (var stream = new CryptoStream(Stream.Null, sha, CryptoStreamMode.Write))
            using (var writer = new BinaryWriter(new BufferedStream(stream, 65536), Encoding.UTF8))
            {
                result.Visit(new DirectoryInfo(root), writer, 0);
                writer.Flush();
                stream.FlushFinalBlock();
                result.Digest = BitConverter.ToString(sha.Hash).Replace("-", "");
            }
            return result;
        }

        // Only the small journal and the ownership marker are written. Stage
        // outside the inventory so an interrupted write cannot alter its digest.
        public static void Publish(string parent, string path, string text, bool replace)
        {
            string tmp = Path.Combine(parent, Guid.NewGuid().ToString("N") + ".moving");
            bool created = false;
            try
            {
                using (var f = new FileStream(tmp, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                {
                    created = true;
                    byte[] bytes = Encoding.ASCII.GetBytes(text);
                    f.Write(bytes, 0, bytes.Length);
                    f.Flush(true);
                }
                if (replace) File.Replace(tmp, path, null);
                else File.Move(tmp, path);
                created = false;
            }
            finally { if (created) File.Delete(tmp); }
        }
    }
}
