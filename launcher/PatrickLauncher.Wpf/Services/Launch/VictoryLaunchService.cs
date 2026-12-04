using System.IO;
using System.Diagnostics;
using PatrickLauncher.Wpf.Models;

namespace PatrickLauncher.Wpf.Services;

public sealed class VictoryLaunchService : IDisposable
{
    private Process? process;

    public bool IsRunning => process is { HasExited: false };

    public Process Start(string enginePath, string gameExecutable, VictoryLaunchOptions options)
    {
        if (IsRunning)
            throw new InvalidOperationException("The Victory engine is already running.");

        var startInfo = new ProcessStartInfo
        {
            FileName = enginePath,
            WorkingDirectory = Path.GetDirectoryName(enginePath)!,
            UseShellExecute = false
        };

        startInfo.ArgumentList.Add("run");
        startInfo.ArgumentList.Add(gameExecutable);

        if (options.ExecuteGame)
            startInfo.ArgumentList.Add("--execute");

        // Keep the Victory console attached and visible. Hiding/minimizing it
        // has been observed to prevent the game from booting reliably.
        startInfo.ArgumentList.Add("--console");

        startInfo.ArgumentList.Add(options.ConsoleProfile);

        foreach (var setting in options.EnvironmentVariables)
            startInfo.Environment[setting.Key] = setting.Value;

        // Leave VICTORY_MOUSE at Victory's default (enabled) so its host input
        // layer can recenter the pointer and provide mouse-look as a right-stick
        // fallback. Advanced user overrides are still applied above.

        process = Process.Start(startInfo)
            ?? throw new InvalidOperationException("Windows could not start victory.exe.");

        return process;
    }

    public void Dispose()
    {
        process?.Dispose();
        process = null;
    }
}
