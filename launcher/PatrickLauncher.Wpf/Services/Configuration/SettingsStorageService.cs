using System.IO;
using System.Text.Json;
using System.Text.Json.Serialization;
using PatrickLauncher.Wpf.Models;

namespace PatrickLauncher.Wpf.Services;

public sealed class SettingsStorageService
{
    private readonly string settingsPath;
    private readonly JsonSerializerOptions jsonOptions = new()
    {
        WriteIndented = true,
        Converters = { new JsonStringEnumConverter() }
    };

    public SettingsStorageService(string? path = null)
    {
        settingsPath = path ?? Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Patrick", "settings.json");
    }

    public string SettingsPath => settingsPath;

    public UserSettings Load()
    {
        try
        {
            if (!File.Exists(settingsPath)) return new UserSettings();
            using FileStream stream = File.OpenRead(settingsPath);
            return JsonSerializer.Deserialize<UserSettings>(stream, jsonOptions) ?? new UserSettings();
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException)
        {
            // Keep the launcher usable if the settings file is damaged or inaccessible.
            return new UserSettings();
        }
    }

    public void Save(UserSettings settings)
    {
        string directory = Path.GetDirectoryName(settingsPath)!;
        Directory.CreateDirectory(directory);
        string temporary = settingsPath + ".tmp";
        try
        {
            using (FileStream stream = new(temporary, FileMode.Create, FileAccess.Write, FileShare.None))
                JsonSerializer.Serialize(stream, settings, jsonOptions);
            File.Move(temporary, settingsPath, overwrite: true);
        }
        finally
        {
            if (File.Exists(temporary)) File.Delete(temporary);
        }
    }
}
