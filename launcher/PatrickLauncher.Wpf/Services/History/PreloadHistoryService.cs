using System.IO;
using System.Text.Json;

namespace PatrickLauncher.Wpf.Services;

/// <summary>Remembers successful full shader-cache warm-ups for a game installation.</summary>
public sealed class PreloadHistoryService
{
    private readonly string historyPath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Patrick", "preload-history.json");

    public bool WasFullyPreloaded(string gameFolder, string gameExecutable, string engineExecutable)
    {
        try
        {
            if (!File.Exists(historyPath)) return false;
            var record = JsonSerializer.Deserialize<PreloadRecord>(File.ReadAllText(historyPath));
            if (record is null) return false;

            string normalizedFolder = Path.GetFullPath(gameFolder).TrimEnd(Path.DirectorySeparatorChar);
            return string.Equals(record.GameFolder, normalizedFolder, StringComparison.OrdinalIgnoreCase)
                && record.GameExecutableFingerprint == Fingerprint(gameExecutable)
                && record.EngineFingerprint == Fingerprint(engineExecutable);
        }
        catch
        {
            return false;
        }
    }

    public void MarkFullyPreloaded(string gameFolder, string gameExecutable, string engineExecutable)
    {
        string normalizedFolder = Path.GetFullPath(gameFolder).TrimEnd(Path.DirectorySeparatorChar);
        var record = new PreloadRecord
        {
            GameFolder = normalizedFolder,
            GameExecutableFingerprint = Fingerprint(gameExecutable),
            EngineFingerprint = Fingerprint(engineExecutable),
            CompletedUtc = DateTime.UtcNow
        };

        Directory.CreateDirectory(Path.GetDirectoryName(historyPath)!);
        string temporary = historyPath + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(record, new JsonSerializerOptions { WriteIndented = true }));
        File.Move(temporary, historyPath, overwrite: true);
    }

    private static string Fingerprint(string path)
    {
        var info = new FileInfo(path);
        if (!info.Exists) return "missing";
        return $"{info.Length}:{info.LastWriteTimeUtc.Ticks}";
    }

    private sealed class PreloadRecord
    {
        public string GameFolder { get; set; } = string.Empty;
        public string GameExecutableFingerprint { get; set; } = string.Empty;
        public string EngineFingerprint { get; set; } = string.Empty;
        public DateTime CompletedUtc { get; set; }
    }
}
