using PatrickLauncher.Wpf.Models;

namespace PatrickLauncher.Wpf.Services;

/// <summary>Loads, saves, presets, validates, and translates user settings into Victory launch options.</summary>
public sealed class VictorySettingsService
{
    private readonly SettingsStorageService storage;
    private readonly ConfigurationValidationService validator;

    public VictorySettingsService(SettingsStorageService? storage = null, ConfigurationValidationService? validator = null)
    {
        this.storage = storage ?? new SettingsStorageService();
        this.validator = validator ?? new ConfigurationValidationService();
    }

    public string SettingsPath => storage.SettingsPath;
    public UserSettings Load() => storage.Load();
    public IReadOnlyList<string> Validate(UserSettings settings) => validator.Validate(settings);
    public void Save(UserSettings settings)
    {
        var errors = Validate(settings);
        if (errors.Count > 0) throw new ArgumentException(string.Join(Environment.NewLine, errors));
        storage.Save(settings);
    }

    public UserSettings CreateProfile(VictoryProfile profile)
    {
        var settings = new UserSettings { SelectedProfile = profile };
        switch (profile)
        {
            case VictoryProfile.Baseline:
                // Exact values from the bundled Victory README's Run settings.
                break;
            case VictoryProfile.LowVram:
                // Documented controls: cap card-resident title-buffer copies and
                // return the minimum buffer size to the engine's documented 16 MB setting.
                settings.CardBuffersMb = 512;
                settings.CardBuffersMinKb = null;
                settings.CardBuffersMinMb = 16;
                break;
            case VictoryProfile.SixteenGbRam:
                // Experimental VRAM-first tradeoff: allow more title-buffer copies
                // to live in dedicated GPU memory instead of host memory.
                settings.CardBuffersMb = 1536;
                settings.CardBuffersMinKb = 64;
                settings.CardBuffersMinMb = null;
                break;
            case VictoryProfile.Custom:
                settings = Load();
                settings.SelectedProfile = VictoryProfile.Custom;
                break;
        }
        return settings;
    }

    public VictoryLaunchOptions GetLaunchOptions(UserSettings settings)
    {
        var environment = VictoryRunSettings.DocumentedEnvironment.ToDictionary(
            pair => pair.Key, pair => pair.Value, StringComparer.OrdinalIgnoreCase);

        environment["VICTORY_CARD_BUFFERS_MB"] = settings.CardBuffersMb.ToString();
        environment.Remove("VICTORY_CARD_BUFFERS_MIN_KB");
        environment.Remove("VICTORY_CARD_BUFFERS_MIN_MB");
        if (settings.CardBuffersMinKb.HasValue)
            environment["VICTORY_CARD_BUFFERS_MIN_KB"] = settings.CardBuffersMinKb.Value.ToString();
        if (settings.CardBuffersMinMb.HasValue)
            environment["VICTORY_CARD_BUFFERS_MIN_MB"] = settings.CardBuffersMinMb.Value.ToString();
        environment["VICTORY_IDLE_LISTS"] = settings.IdleLists.ToString();
        environment["VICTORY_STAGING_POOL"] = settings.StagingPool;
        // Match the game's reported display mode to the selected host-window dimensions.
        environment["VICTORY_DISPLAY_MODE"] = settings.DisplayMode;

        foreach (var pair in settings.CustomEnvironmentVariables)
            environment[pair.Key] = pair.Value;

        return new VictoryLaunchOptions
        {
            EnvironmentVariables = environment
        };
    }
}
