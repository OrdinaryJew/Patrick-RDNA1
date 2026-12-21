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
    private const string RuntimeHash = "9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7";
    private static readonly string InstallRoot = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Patrick");
    internal static readonly string RuntimeRoot = Path.Combine(InstallRoot, "Runtimes", "Patrick-1.0.1-5806dd79");
    internal static readonly string UserDataRoot = Path.Combine(InstallRoot, "UserData");
    internal static readonly string DataRoot = Path.Combine(UserDataRoot, "data");
    internal static readonly string CacheRoot = Path.Combine(UserDataRoot, "cache-1.0.1-5806dd79");

    internal static Task EnsureInstalledAsync() => Task.Run(EnsureInstalled);
    private static string Hash(string path)
    {
        using var stream = File.OpenRead(path);
        return Convert.ToHexString(SHA256.HashData(stream));
    }

    private static void ValidateRuntime(string root, Dictionary<string,string> expected)
    {
        foreach (string required in new[] { "vodka.exe", "SDL3.dll", "Launch-LARP-NoMesh.ps1", "Test16.ps1", "Run-Patrick-Test16.ps1", "Get-Patrick-Test16LogPath.ps1", "test16-runtime-build.txt", ".patrick-test16-v080-candidate", "test16-artifact.json" })
            if (!expected.ContainsKey(required)) throw new InvalidDataException("Missing runtime entry: " + required + "; manifest entries: " + string.Join(", ", System.Linq.Enumerable.Take(expected.Keys, 10)));
        if (!string.Equals(expected["vodka.exe"], RuntimeHash, StringComparison.OrdinalIgnoreCase))
            throw new InvalidDataException("Wrong runtime release identity.");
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
        using var mutex = new Mutex(false, @"Local\PatrickRuntime101");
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
            Directory.CreateDirectory(CacheRoot);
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
