// Invoked under Patrick's launch mutex following a successful preparation.
// Never construct delete paths from manifest data. Shader/layout keys remain
// under the native key-bound replacement protocol in CacheIndex.Retire28.
using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Patrick.Test62
{
    public sealed class Cleanup
    {
        const string Family = "3edca40b7952-PatrickUnified";
        const string Id = "[a-f0-9]{32}";
        static readonly Regex Local = new Regex(@"\Alocal-[a-f0-9]{12}\z");
        static readonly Regex Bucket = new Regex(@"\A[a-f0-9]{2}\z");
        static readonly Regex Blob = new Regex(@"\A[a-f0-9]{30}\z");
        static readonly Regex Work = new Regex(
            @"\A(?:(patrick-(?:index17\.txt|bake24\.csv))\." + Id + @"\.tmp|" +
            @"(patrick-priority19\.txt)\." + Id + @"\.tmp(?:\.bak)?|" +
            @"(patrick-catalog24\.(?:txt|csv))\." + Id + @"(?:\.old)?|" +
            @"(patrick-(?:compile36|compute37|compute39|compute40)\.txt)\." + Id + @"\.tmp(?:\.old)?)\z");
        static readonly Regex GeometryWork = new Regex(
            @"\A(?:(active24\.bin|private24\.bin|observations29\.index|observations33\.index|topology34\.index)\." + Id + @"\.tmp|" +
            @"(pc-index25\.bin)\." + Id + @"(?:\.txt|\.old|\.bak)?|" +
            @"(receipt24\.txt|patrick-discovery(?:2[4-9]|3[0-9]|4[0-9]|5[0-9]|6[0-2])\.index)\." + Id + @"(?:\.old)?|" +
            @"(pc-surface38\.local|pc-probes42\.local|patrick-highlight42\.png|patrick-direct44\.png)\." + Id + @"\.partial(?:\.old)?)\z");
        static readonly Regex OldComparison = new Regex(@"\Apatrick-discovery(?:2[4-9]|3[0-9]|4[0-9]|5[0-9]|60)\.index\z");
        readonly DirectoryInfo root, active;
        readonly List<FileInfo> pending = new List<FileInfo>();
        public int Scanned, Removed, Deferred;
        public long Bytes;

        static void Plain(FileSystemInfo item)
        {
            if ((item.Attributes & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Redirected cache entry. Retaining files.");
        }

        static void Parents(DirectoryInfo folder)
        {
            for (var d=folder; d!=null; d=d.Parent) Plain(d);
        }

        static bool Published(DirectoryInfo dir, string name)
        {
            var f = new FileInfo(Path.Combine(dir.FullName,name));
            if (!f.Exists) return false;
            Plain(f);
            return true;
        }

        static bool Finished(FileInfo file, Regex rule)
        {
            var m=rule.Match(file.Name);
            if (!m.Success) return false;
            for (int i=1; i<m.Groups.Count; ++i)
                if (m.Groups[i].Success) return Published(file.Directory,m.Groups[i].Value);
            return false;
        }

        void Selected()
        {
            Parents(active);
            var marker = new FileInfo(Path.Combine(root.FullName,".patrick-cache"));
            var pointer = new FileInfo(Path.Combine(root.FullName,"active.txt"));
            Plain(marker);
            Plain(pointer);
            if (marker.Length>128 || File.ReadAllText(marker.FullName)!="Patrick-102-T30/"+Family ||
                pointer.Length>64 || File.ReadAllText(pointer.FullName)!=active.Name ||
                File.Exists(root.FullName+".migrate") || File.Exists(Path.Combine(root.FullName,"transfer29.txt")) ||
                File.Exists(Path.Combine(active.FullName,"patrick-retire28.txt")))
                throw new IOException("Cache selection or maintenance state changed.");
        }

        public Cleanup(string cache)
        {
            var local = Environment.GetEnvironmentVariable("LOCALAPPDATA");
            if (String.IsNullOrEmpty(local) || !Path.IsPathRooted(local)) throw new IOException("No local cache root.");
            root = new DirectoryInfo(Path.Combine(local,"Patrick","Prerelease-1.0.2","SharedCache",Family));
            active = new DirectoryInfo(cache);
            if (!Local.IsMatch(active.Name) || !String.Equals(active.Parent.FullName,root.FullName,
                StringComparison.OrdinalIgnoreCase)) throw new IOException("Unexpected active cache.");
            Selected();
        }

        // Only old two-drive *comparison reports* carry P24D1. Neither the
        // discovery archive nor T61's migration index is eligible.
        static bool Comparison(FileInfo file)
        {
            if (file.Length < 94 || file.Length > 10*1024*1024) return false;
            string text = File.ReadAllText(file.FullName,Encoding.ASCII);
            if (text.Length<94 || text[44]!='\n' || !Regex.IsMatch(text.Substring(45,47),@"\AP24D1,[a-f0-9]{40}\n\z")) return false;
            using (var sha=SHA256.Create())
                return Convert.ToBase64String(sha.ComputeHash(Encoding.ASCII.GetBytes(text.Substring(45))))==text.Substring(0,44);
        }

        public void Inspect(bool replayReady)
        {
            foreach (var file in active.EnumerateFiles())
            {
                Plain(file);
                if (Finished(file,Work)) pending.Add(file);
                else if (replayReady && file.Name=="patrick-replay28.txt" && file.Length<=2048 &&
                    File.ReadAllText(file.FullName).StartsWith("PatrickReplay28/1 ",StringComparison.Ordinal)) pending.Add(file);
                else if (replayReady && Regex.IsMatch(file.Name,@"\Areplay28-"+Id+@"\.tmp(?:\.previous)?\z")) pending.Add(file);
            }
            var geo=new DirectoryInfo(Path.Combine(active.FullName,"PatrickGeometry24"));
            Parents(geo);
            foreach (var file in geo.EnumerateFiles())
            {
                Plain(file);
                if (Finished(file,GeometryWork) ||
                    (file.Name=="pc-proof37.rotate41.partial" && Published(geo,"pc-proof37.local")) ||
                    (file.Name=="pc-surface38.rotate41.partial" && Published(geo,"pc-surface38.local")) ||
                    (file.Name=="pc-hits40.rejected" && Published(geo,"pc-hits40.local")) ||
                    (OldComparison.IsMatch(file.Name) && Comparison(file))) pending.Add(file);
            }
            Pipelines(active,false);
        }

        // The launcher validates both ledgers and driver buckets before
        // considering a superseded driver. Leave all shader entries, warm
        // lists, pipeline descriptions, receipts and private geometry intact.
        public void InspectRetiredDriver(string other)
        {
            var dir=new DirectoryInfo(other);
            if (!Local.IsMatch(dir.Name) || dir.Name==active.Name ||
                !String.Equals(dir.Parent.FullName,root.FullName,StringComparison.OrdinalIgnoreCase))
                throw new IOException("Invalid driver generation.");
            Parents(dir);
            Pipelines(dir,true);
        }

        void Pipelines(DirectoryInfo folder,bool retired)
        {
            var blobs=new DirectoryInfo(Path.Combine(folder.FullName,"pipelines","blobs"));
            if (!blobs.Exists) return;
            Parents(blobs);
            foreach (var bucket in blobs.EnumerateDirectories())
            {
                if (!Bucket.IsMatch(bucket.Name)) continue;
                Plain(bucket);
                foreach (var f in bucket.EnumerateFiles())
                {
                    if (!Blob.IsMatch(f.Name)) continue;
                    Plain(f);
                    ++Scanned;
                    // VICBLOB1 requires a 32-byte header plus a payload.
                    // Live usable files need no per-file open on a warm scan.
                    if (f.Length<=32 || retired) pending.Add(f);
                }
            }
        }

        public void Commit()
        {
            Selected();
            foreach (var file in pending)
            {
                try
                {
                    long length=file.Length, stamp=file.LastWriteTimeUtc.Ticks;
                    Parents(file.Directory);
                    file.Refresh();
                    Plain(file);
                    if (file.Length!=length || file.LastWriteTimeUtc.Ticks!=stamp || file.IsReadOnly)
                    { ++Deferred; continue; }
                    // A busy file stays in place. Permit deletion only via
                    // the selected name, never write through a hard link.
                    using (var handle=new FileStream(file.FullName,FileMode.Open,FileAccess.Read,FileShare.Delete))
                    {
                        if (handle.Length!=length) { ++Deferred; continue; }
                        if (length>32 && Blob.IsMatch(file.Name))
                        {
                            using (var reader=new BinaryReader(handle,Encoding.ASCII,true))
                            {
                                if (Encoding.ASCII.GetString(reader.ReadBytes(8))!="VICBLOB1" ||
                                    reader.ReadUInt64()!=(ulong)(length-32)) { ++Deferred; continue; }
                            }
                        }
                        file.Delete();
                    }
                    ++Removed;
                    Bytes+=length;
                }
                catch (IOException) { ++Deferred; }
                catch (UnauthorizedAccessException) { ++Deferred; }
            }
        }
    }
}
