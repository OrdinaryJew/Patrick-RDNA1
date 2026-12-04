using System.Text.RegularExpressions;
using PatrickLauncher.Wpf.Models;

namespace PatrickLauncher.Wpf.Services;

public sealed class ConfigurationValidationService
{
    private static readonly Regex VariableName = new("^VICTORY_[A-Z0-9_]+$", RegexOptions.Compiled | RegexOptions.IgnoreCase);

    public IReadOnlyList<string> Validate(UserSettings settings)
    {
        var errors = new List<string>();
        if (settings.CardBuffersMb is < 64 or > 16384)
            errors.Add("Card buffer budget must be between 64 and 16384 MB.");
        if (settings.CardBuffersMinKb is < 1 or > 1048576)
            errors.Add("Minimum card-buffer size (KB) must be between 1 and 1048576, or blank.");
        if (settings.CardBuffersMinMb is < 1 or > 16384)
            errors.Add("Minimum card-buffer size (MB) must be between 1 and 16384, or blank.");
        if (settings.CardBuffersMinKb.HasValue && settings.CardBuffersMinMb.HasValue)
            errors.Add("Choose either the minimum size in KB or MB, not both.");
        if (settings.IdleLists is < 1 or > 512)
            errors.Add("Idle command lists must be between 1 and 512.");
        if (settings.StagingPool is not ("0" or "1" or "alt"))
            errors.Add("Staging pool must be 0, 1, or alt.");

        foreach (var pair in settings.CustomEnvironmentVariables)
        {
            if (!VariableName.IsMatch(pair.Key)) errors.Add($"Invalid environment variable name: {pair.Key}");
            if (pair.Value.Contains('\0')) errors.Add($"Environment variable {pair.Key} contains an invalid character.");
        }
        return errors;
    }
}
