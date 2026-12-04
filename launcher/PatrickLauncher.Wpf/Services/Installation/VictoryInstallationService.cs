using System.IO;
using System.Reflection;

namespace PatrickLauncher.Wpf.Services;

public sealed class VictoryInstallationService
{
    public const string EngineExecutableName = "victory.exe";
    private const string EmbeddedResourceName = "PatrickLauncher.Resources.victory.exe";

    public string GetEnginePath(string gameFolder) =>
        Path.Combine(gameFolder, "Patrick", EngineExecutableName);

    public bool IsInstalled(string gameFolder)
    {
        string path = GetEnginePath(gameFolder);
        return File.Exists(path) && new FileInfo(path).Length > 0;
    }

    public async Task<bool> InstallIfMissingAsync(string gameFolder, CancellationToken cancellationToken = default)
    {
        if (IsInstalled(gameFolder))
            return true;

        string destination = GetEnginePath(gameFolder);
        string directory = Path.GetDirectoryName(destination)!;
        Directory.CreateDirectory(directory);

        await using Stream resource = Assembly.GetExecutingAssembly()
            .GetManifestResourceStream(EmbeddedResourceName)
            ?? throw new InvalidOperationException(
                "The Victory executable is not embedded. Rebuild Patrick with Resources\\victory.exe present.");

        string temporaryPath = destination + ".installing";
        try
        {
            await using (var output = new FileStream(
                temporaryPath, FileMode.Create, FileAccess.Write, FileShare.None,
                bufferSize: 1024 * 128, useAsync: true))
            {
                await resource.CopyToAsync(output, cancellationToken).ConfigureAwait(false);
                await output.FlushAsync(cancellationToken).ConfigureAwait(false);
            }

            var info = new FileInfo(temporaryPath);
            if (info.Length == 0)
                throw new InvalidDataException("The embedded Victory executable is empty.");

            File.Move(temporaryPath, destination, overwrite: true);
            return IsInstalled(gameFolder);
        }
        finally
        {
            if (File.Exists(temporaryPath))
                File.Delete(temporaryPath);
        }
    }
}
