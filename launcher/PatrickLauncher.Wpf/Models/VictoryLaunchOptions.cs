namespace PatrickLauncher.Wpf.Models;

/// <summary>
/// Launch profile for the Victory build shipped with this Patrick release.
/// Values here are taken from this repository's README run-settings section.
/// </summary>
public sealed class VictoryLaunchOptions
{
    public string ConsoleProfile { get; init; } = "series-s";
    public bool ExecuteGame { get; init; } = true;

    public IReadOnlyDictionary<string, string> EnvironmentVariables { get; init; }
        = VictoryRunSettings.DocumentedEnvironment;
}
