// Windows PowerShell 5.1. Check the complete old tree before deleting any
// files. Never accept an arbitrary cleanup root or recurse through a link.
using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;

namespace Patrick.Test20
{
    public static class CacheCleanup
    {
        static void Plain(FileSystemInfo item)
        {
            if ((item.Attributes & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Refusing redirected previous test entry " + item.Name);
        }

        static void Owned(DirectoryInfo folder, int previous)
        {
            Plain(folder);
            var tag = new FileInfo(Path.Combine(folder.FullName, ".patrick-cache"));
            Plain(tag);
            if (File.ReadAllText(tag.FullName) != "Patrick-102-T" + previous + "/" + folder.Name)
                throw new IOException("Unrecognized previous test cache owner");
        }

        static void Inspect(DirectoryInfo folder)
        {
            Plain(folder);
            foreach (var entry in folder.EnumerateFileSystemInfos())
            {
                Plain(entry);
                if (entry is DirectoryInfo) Inspect((DirectoryInfo)entry);
                else if ((entry.Attributes & FileAttributes.ReadOnly) != 0)
                    throw new IOException("Read-only file in previous test");
            }
        }

        static void Empty(DirectoryInfo folder)
        {
            folder.Refresh();
            Plain(folder);
            foreach (var item in folder.EnumerateFileSystemInfos())
            {
                Plain(item);
                if (item is DirectoryInfo) Empty((DirectoryInfo)item);
                else item.Delete();
            }
            folder.Delete(false);
        }

        // The exclusive launcher mutex is held. Do not use names from
        // observed inputs, cache inventories or the runtime as delete paths.
        public static long Retire(string source, bool transferred, int previous)
        {
            if (previous != 19 && previous != 20 && previous != 21 && previous != 22 && previous != 23) throw new IOException("Unsupported donor test");
            var root = new DirectoryInfo(Path.Combine(Environment.GetEnvironmentVariable("LOCALAPPDATA"),
                "Patrick", "Prerelease-1.0.2", "Test" + previous));
            for (DirectoryInfo p = root; p != null; p = p.Parent) Plain(p);
            string leaf = previous == 19 ? "9a21601ea512-PatrickUnified" :
                previous == 20 ? "8523f2102581-PatrickUnified" :
                previous == 21 ? "8d8e4c97b6c6-PatrickUnified" :
                previous == 22 ? "1dcabc99b4f4-PatrickUnified" : "8c29af91fb7a-PatrickUnified";
            var caches = new DirectoryInfo(Path.Combine(root.FullName, "Caches"));
            var donor = new DirectoryInfo(Path.Combine(caches.FullName, leaf));
            Plain(caches);
            Owned(donor, previous);
            var active = new FileInfo(Path.Combine(donor.FullName, "active.txt"));
            Plain(active);
            string selected = File.ReadAllText(active.FullName);
            if (!Regex.IsMatch(selected, @"\Alocal-[0-9a-f]{12}\z") ||
                !String.Equals(new DirectoryInfo(source).FullName, Path.Combine(donor.FullName, selected), StringComparison.OrdinalIgnoreCase) ||
                Directory.Exists(source) == transferred)
                throw new IOException("previous test source selection changed");
            foreach (var item in root.EnumerateFileSystemInfos())
            {
                Plain(item);
                if (!(item is DirectoryInfo) || (item.Name != "Runs" && item.Name != "Caches"))
                    throw new IOException("Unrecognized contents in previous test");
                if (item.Name != "Runs") continue;
                foreach (var run in ((DirectoryInfo)item).EnumerateFileSystemInfos())
                {
                    Plain(run);
                    if (!(run is DirectoryInfo) || !Regex.IsMatch(run.Name, @"\A\d{8}-\d{6}-\d{3}-[a-f0-9]{6}\z"))
                        throw new IOException("Unrecognized previous test run");
                    var capture = new DirectoryInfo(Path.Combine(run.FullName, "Capture"));
                    if (!capture.Exists) continue;
                    Plain(capture);
                    if (!File.Exists(Path.Combine(capture.FullName, "report-complete.txt")) &&
                        !File.Exists(Path.Combine(capture.FullName, "recovery-saved.txt")))
                        throw new IOException("Recover the interrupted previous test capture first");
                }
            }
            foreach (var entry in caches.EnumerateFileSystemInfos())
            {
                if (!(entry is DirectoryInfo) || (entry.Name != leaf && entry.Name != "Packages"))
                    throw new IOException("Additional previous test cache requires separate migration");
                Owned((DirectoryInfo)entry, previous);
            }
            foreach (var sibling in donor.EnumerateDirectories())
                if (sibling.Name != selected)
                    throw new IOException("Additional local previous test generation retained");
            Inspect(root);
            var drive = new DriveInfo(root.Root.FullName);
            long before = drive.AvailableFreeSpace;
            Empty(root);
            return Math.Max(0L, drive.AvailableFreeSpace - before);
        }
    }
}
