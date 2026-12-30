using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.Json;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Threading;

namespace PatrickLauncher.Wpf;

internal static class RuntimeInstaller
{
    private const string ResourceName = "PatrickLauncher.Wpf.RuntimeBundle.zip";
    private static readonly string InstallRoot = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Patrick");
    internal static readonly string RuntimeRoot = Path.Combine(InstallRoot, "Runtimes", "Patrick-1.0.2-Navi");
    internal static readonly string UserDataRoot = Path.Combine(InstallRoot, "UserData");
    internal static readonly string DataRoot = Path.Combine(UserDataRoot, "data");
    internal static Task EnsureInstalledAsync() => Task.Run(EnsureInstalled);
    private static string Hash(string path)
    {
        using var stream = File.OpenRead(path);
        return Convert.ToHexString(SHA256.HashData(stream));
    }

    private static void ValidateRuntime(string root, Dictionary<string,string> expected)
    {
        foreach (string required in new[] {
            "Native/PatrickRuntime.exe", "Native/PatrickAmd.exe", "Native/preset/settings.ini",
            "Native/preset/stock_s/settings.ini", "Native/preset/stock_x/settings.ini",
            "launcher/Drive.ps1", "launcher/Session.ps1", "launcher/Prepare-Shaders.ps1",
            "launcher/Shared.ps1", "engine/navi.json", "build.json"
        }) if (!expected.ContainsKey(required)) throw new InvalidDataException("Missing runtime entry " + required);
        if (!Directory.Exists(root)) throw new DirectoryNotFoundException(root);
        var folders = new Stack<string>();
        folders.Push(root);
        while (folders.TryPop(out var dir))
        {
            if ((File.GetAttributes(dir) & FileAttributes.ReparsePoint) != 0)
                throw new InvalidDataException("Unexpected runtime directory link.");
            foreach (string path in Directory.EnumerateFileSystemEntries(dir))
            {
                var attributes = File.GetAttributes(path);
                if ((attributes & FileAttributes.ReparsePoint) != 0)
                    throw new InvalidDataException("Unexpected runtime link.");
                if ((attributes & FileAttributes.Directory) != 0) { folders.Push(path); continue; }
                string name = Path.GetRelativePath(root, path).Replace('\\','/');
                if (name != "bundle-files.json" && !expected.ContainsKey(name))
                    throw new InvalidDataException("Unexpected runtime file " + name);
            }
        }
        string prefix = Path.GetFullPath(root) + Path.DirectorySeparatorChar;
        foreach (var file in expected)
        {
            if (Path.IsPathRooted(file.Key) || file.Key.Contains('\\'))
                throw new InvalidDataException("Invalid runtime manifest path.");
            string path = Path.GetFullPath(Path.Combine(root, file.Key));
            if (!path.StartsWith(prefix, StringComparison.OrdinalIgnoreCase) || !File.Exists(path)
                || !string.Equals(Hash(path), file.Value, StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException("Runtime checksum mismatch: " + file.Key);
        }
    }

    private static void EnsureInstalled()
    {
        using var mutex = new Mutex(false, @"Local\PatrickRuntime102");
        bool taken = false;
        try
        {
            try { taken = mutex.WaitOne(TimeSpan.FromSeconds(90)); }
            catch (AbandonedMutexException) { taken = true; }
            if (!taken) throw new IOException("Another Patrick installation is active.");
            Directory.CreateDirectory(Path.GetDirectoryName(RuntimeRoot)!);
            using Stream resource = Assembly.GetExecutingAssembly().GetManifestResourceStream(ResourceName)
                ?? throw new InvalidOperationException("Runtime bundle is absent. Use Build-Patrick.ps1.");
            // Read the trusted embedded manifest even on subsequent starts, never trust an edited installed manifest.
            using var archive = new ZipArchive(resource, ZipArchiveMode.Read, leaveOpen: false);
            var entry = archive.GetEntry("bundle-files.json") ?? throw new InvalidDataException("Embedded manifest missing.");
            Dictionary<string,string> expected;
            using (var input = entry.Open())
            using (var reader = new StreamReader(input))
                expected = new Dictionary<string,string>(JsonSerializer.Deserialize<Dictionary<string,string>>(reader.ReadToEnd())
                    ?? throw new InvalidDataException("Invalid embedded manifest."), StringComparer.OrdinalIgnoreCase);
            bool healthy = false;
            try { ValidateRuntime(RuntimeRoot, expected); healthy = true; } catch (Exception ex) when (ex is IOException or InvalidDataException) { }
            if (!healthy)
            {
                string stage = RuntimeRoot + ".stage-" + Guid.NewGuid().ToString("N");
                string? previous = null;
                try
                {
                    Directory.CreateDirectory(stage);
                    archive.ExtractToDirectory(stage, overwriteFiles: false);
                    ValidateRuntime(stage, expected);
                    if (Directory.Exists(RuntimeRoot))
                    {
                        previous = RuntimeRoot + ".previous-" + Guid.NewGuid().ToString("N");
                        Directory.Move(RuntimeRoot, previous);
                    }
                    try { Directory.Move(stage, RuntimeRoot); }
                    catch
                    {
                        if (previous is not null && !Directory.Exists(RuntimeRoot)) Directory.Move(previous, RuntimeRoot);
                        throw;
                    }
                }
                finally { if (Directory.Exists(stage)) Directory.Delete(stage, recursive: true); }
            }
            MigratePersistentData();

        }
        finally { if (taken) mutex.ReleaseMutex(); }
    }

    private static void MigratePersistentData()
    {
        // Prior launcher user-data location is unchanged. Never overwrite data or package it.
        string oldData = Path.Combine(InstallRoot, "Runtimes", "VodkaNoMesh", "data");
        if (!Directory.Exists(DataRoot) && Directory.Exists(oldData))
        {
            string temporary = DataRoot + ".migration-" + Guid.NewGuid().ToString("N");
            Directory.CreateDirectory(temporary);
            foreach (string file in Directory.EnumerateFiles(oldData, "*", SearchOption.AllDirectories))
            {
                string destination = Path.Combine(temporary, Path.GetRelativePath(oldData, file));
                Directory.CreateDirectory(Path.GetDirectoryName(destination)!);
                File.Copy(file, destination, overwrite: false);
            }
            Directory.Move(temporary, DataRoot);
        }
        Directory.CreateDirectory(DataRoot);
    }
}
