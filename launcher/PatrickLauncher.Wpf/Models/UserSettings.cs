using System.Text.Json.Serialization;

namespace PatrickLauncher.Wpf.Models;

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum VictoryProfile
{
    Baseline,
    LowVram,
    SixteenGbRam,
    Custom
}

public sealed class UserSettings
{
    public int SchemaVersion { get; set; } = 1;
    public VictoryProfile SelectedProfile { get; set; } = VictoryProfile.Baseline;
    public bool AutoDetectGameFolder { get; set; } = true;
    public bool MinimizeOnLaunch { get; set; }
    public bool ShowPerformanceOverlay { get; set; } = false;
    public string DisplayMode { get; set; } = "1920x1080";
    public bool StartFullscreen { get; set; } = false;

    // Memory-related settings are documented Victory environment variables.
    public int CardBuffersMb { get; set; } = 1280;
    public int? CardBuffersMinKb { get; set; } = 64;
    public int? CardBuffersMinMb { get; set; }
    public int IdleLists { get; set; } = 32;
    public string StagingPool { get; set; } = "0";

    // Explicit advanced overrides. Only VICTORY_* variables are accepted.
    public Dictionary<string, string> CustomEnvironmentVariables { get; set; }
        = new(StringComparer.OrdinalIgnoreCase);

    public UserSettings Clone() => new()
    {
        SchemaVersion = SchemaVersion,
        SelectedProfile = SelectedProfile,
        AutoDetectGameFolder = AutoDetectGameFolder,
        MinimizeOnLaunch = MinimizeOnLaunch,
        ShowPerformanceOverlay = ShowPerformanceOverlay,
        DisplayMode = DisplayMode,
        StartFullscreen = StartFullscreen,
        CardBuffersMb = CardBuffersMb,
        CardBuffersMinKb = CardBuffersMinKb,
        CardBuffersMinMb = CardBuffersMinMb,
        IdleLists = IdleLists,
        StagingPool = StagingPool,
        CustomEnvironmentVariables = new Dictionary<string, string>(CustomEnvironmentVariables, StringComparer.OrdinalIgnoreCase)
    };
}
