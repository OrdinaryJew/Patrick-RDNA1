using System;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;

namespace PatrickLauncher.Wpf;

internal static class RuntimeInstaller
{
    private const string ResourceName = "PatrickLauncher.Wpf.RuntimeBundle.zip";
    private const string RuntimeVersion = "vodka-legacy-0.8.8-patrick-test-bundle-1";
    private static readonly string InstallRoot = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Patrick");
    internal static readonly string RuntimeRoot = Path.Combine(InstallRoot, "Runtimes", "VodkaNoMesh");
    internal static readonly string UserDataRoot = Path.Combine(InstallRoot, "UserData");
    internal static readonly string DataRoot = Path.Combine(UserDataRoot, "data");
    internal static readonly string CacheRoot = Path.Combine(UserDataRoot, "cache");
    internal static readonly string LogsRoot = Path.Combine(UserDataRoot, "logs");
    private static readonly string VersionFile = Path.Combine(RuntimeRoot, ".patrick-runtime-version");

    internal static Task EnsureInstalledAsync() => Task.Run(EnsureInstalled);

    private static void EnsureInstalled()
    {
        Directory.CreateDirectory(InstallRoot);
        MigratePersistentData();
        Directory.CreateDirectory(UserDataRoot);
        if (IsCurrentAndHealthy()) return;

        using Stream resource = Assembly.GetExecutingAssembly().GetManifestResourceStream(ResourceName)
            ?? throw new InvalidOperationException("The bundled Vodka NoMesh runtime was not embedded in Patrick.exe. Rebuild using Build-Patrick.ps1.");

        string work = Path.Combine(Path.GetTempPath(), "PatrickRuntime-" + Guid.NewGuid().ToString("N"));
        string archivePath = Path.Combine(work, "runtime.zip");
        string stage = Path.Combine(work, "stage");
        Directory.CreateDirectory(stage);
        try
        {
            using (var output = new FileStream(archivePath, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                resource.CopyTo(output);
            ZipFile.ExtractToDirectory(archivePath, stage, overwriteFiles: false);

            string stagedRoot = Directory.Exists(Path.Combine(stage, "VodkaNoMesh"))
                ? Path.Combine(stage, "VodkaNoMesh") : stage;
            ValidateRuntime(stagedRoot);
            Directory.CreateDirectory(RuntimeRoot);
            CopyRuntime(stagedRoot, RuntimeRoot);
            File.WriteAllText(VersionFile, RuntimeVersion);

            if (!IsCurrentAndHealthy())
                throw new InvalidDataException("Runtime installation completed, but required files failed validation.");
        }
        finally
        {
            try { Directory.Delete(work, recursive: true); } catch { }
        }
    }

    private static bool IsCurrentAndHealthy()
    {
        try
        {
            return File.Exists(VersionFile) &&
                string.Equals(File.ReadAllText(VersionFile).Trim(), RuntimeVersion, StringComparison.Ordinal) &&
                File.Exists(Path.Combine(RuntimeRoot, "vodka.exe")) &&
                File.Exists(Path.Combine(RuntimeRoot, "Launch-LARP-NoMesh.ps1")) &&
                File.Exists(Path.Combine(RuntimeRoot, "SDL3.dll"));
        }
        catch { return false; }
    }

    private static void ValidateRuntime(string root)
    {
        string[] required = { "vodka.exe", "Launch-LARP-NoMesh.ps1", "SDL3.dll" };
        string[] missing = required.Where(name => !File.Exists(Path.Combine(root, name))).ToArray();
        if (missing.Length > 0)
            throw new InvalidDataException("The bundled runtime is incomplete. Missing: " + string.Join(", ", missing));
    }

    private static void MigratePersistentData()
    {
        // One-time, non-destructive migration from the old runtime-local save folder.
        string oldData = Path.Combine(RuntimeRoot, "data");
        if (Directory.Exists(oldData) && !Directory.Exists(DataRoot))
        {
            string backupRoot = Path.Combine(InstallRoot, "Backups", "Before-UserData-Migration-" + DateTime.Now.ToString("yyyyMMdd-HHmmss"));
            CopyDirectory(oldData, backupRoot);
            Directory.CreateDirectory(Path.GetDirectoryName(DataRoot)!);
            CopyDirectory(oldData, DataRoot);
        }
        Directory.CreateDirectory(DataRoot);
        Directory.CreateDirectory(CacheRoot);
        Directory.CreateDirectory(LogsRoot);
    }

    private static void CopyDirectory(string source, string destination)
    {
        Directory.CreateDirectory(destination);
        foreach (string directory in Directory.EnumerateDirectories(source, "*", SearchOption.AllDirectories))
            Directory.CreateDirectory(Path.Combine(destination, Path.GetRelativePath(source, directory)));
        foreach (string file in Directory.EnumerateFiles(source, "*", SearchOption.AllDirectories))
        {
            string target = Path.Combine(destination, Path.GetRelativePath(source, file));
            Directory.CreateDirectory(Path.GetDirectoryName(target)!);
            if (!File.Exists(target)) File.Copy(file, target, overwrite: false);
        }
    }

    private static void CopyRuntime(string source, string destination)
    {
        string[] preserved = { "cache", "data", "logs" };
        foreach (string dir in Directory.EnumerateDirectories(source, "*", SearchOption.AllDirectories))
        {
            string relative = Path.GetRelativePath(source, dir);
            if (relative.Split(Path.DirectorySeparatorChar).Any(p => preserved.Contains(p, StringComparer.OrdinalIgnoreCase))) continue;
            Directory.CreateDirectory(Path.Combine(destination, relative));
        }
        foreach (string file in Directory.EnumerateFiles(source, "*", SearchOption.AllDirectories))
        {
            string relative = Path.GetRelativePath(source, file);
            if (relative.Split(Path.DirectorySeparatorChar).Any(p => preserved.Contains(p, StringComparer.OrdinalIgnoreCase))) continue;
            string target = Path.Combine(destination, relative);
            Directory.CreateDirectory(Path.GetDirectoryName(target)!);
            File.Copy(file, target, overwrite: true);
        }
    }
}
