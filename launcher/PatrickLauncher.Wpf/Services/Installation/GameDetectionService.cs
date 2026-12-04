using System.IO;

namespace PatrickLauncher.Wpf.Services;

public sealed class GameDetectionService
{
    public const string GameExecutableName = "game_scarlett_master.exe";

    public bool IsGameFolder(string? folder)
    {
        if (string.IsNullOrWhiteSpace(folder) || !Directory.Exists(folder))
            return false;

        return File.Exists(Path.Combine(folder, GameExecutableName));
    }

    public string? FindGameFolder(string startDirectory)
    {
        if (string.IsNullOrWhiteSpace(startDirectory))
            return null;

        DirectoryInfo? current = new(Path.GetFullPath(startDirectory));
        while (current is not null)
        {
            if (IsGameFolder(current.FullName))
                return current.FullName;

            current = current.Parent;
        }

        return null;
    }

    public string GetGameExecutable(string gameFolder) =>
        Path.Combine(gameFolder, GameExecutableName);
}
