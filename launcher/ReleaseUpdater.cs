using System;
using System.Diagnostics;
using System.IO;
using System.Net.Http;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.Json;
using System.Threading.Tasks;

namespace PatrickLauncher.Wpf;

internal sealed record PatrickRelease(Version Version, string Tag, Uri DownloadUri, string PageUrl, string Sha256, Uri? ChecksumUri);

internal static class ReleaseUpdater
{
    private const string LatestReleaseApi = "https://api.github.com/repos/OrdinaryJew/Patrick-RDNA1/releases/latest";
    private static readonly HttpClient Http = CreateClient();

    private static HttpClient CreateClient()
    {
        var client = new HttpClient();
        client.DefaultRequestHeaders.UserAgent.ParseAdd("Patrick-RDNA1-Updater");
        client.Timeout = TimeSpan.FromMinutes(5);
        return client;
    }

    internal static Version GetCurrentVersion()
    {
        string? value = Assembly.GetExecutingAssembly().GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion;
        if (string.IsNullOrWhiteSpace(value)) value = Assembly.GetExecutingAssembly().GetName().Version?.ToString() ?? "0.1.0";
        value = value.Split('+')[0].TrimStart('v', 'V');
        return Version.TryParse(value, out var version) ? version : new Version(0, 1, 0);
    }

    internal static async Task<PatrickRelease?> GetLatestReleaseAsync()
    {
        using var response = await Http.GetAsync(LatestReleaseApi);
        if ((int)response.StatusCode == 404) return null;
        response.EnsureSuccessStatusCode();
        using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        var root = json.RootElement;
        string tag = root.GetProperty("tag_name").GetString() ?? "";
        string page = root.GetProperty("html_url").GetString() ?? "https://github.com/OrdinaryJew/Patrick-RDNA1/releases";
        string versionText = tag.TrimStart('v', 'V');
        if (!Version.TryParse(versionText, out var version))
            throw new InvalidDataException($"Release tag '{tag}' is not a version tag such as v1.2.3.");

        string? assetUrl = null;
        string assetHash = "";
        string? checksumUrl = null;
        foreach (var asset in root.GetProperty("assets").EnumerateArray())
        {
            string assetName = asset.GetProperty("name").GetString() ?? "";
            if (string.Equals(assetName, "Patrick.exe", StringComparison.OrdinalIgnoreCase))
            {
                assetUrl = asset.GetProperty("browser_download_url").GetString();
                if (asset.TryGetProperty("digest", out var digest) && digest.ValueKind == JsonValueKind.String)
                    assetHash = digest.GetString() ?? "";
            }
            else if (string.Equals(assetName, "Patrick.exe.sha256", StringComparison.OrdinalIgnoreCase))
            {
                string? url = asset.GetProperty("browser_download_url").GetString();
                if (!string.IsNullOrWhiteSpace(url)) checksumUrl = url;
            }
        }
        if (string.IsNullOrWhiteSpace(assetUrl))
            throw new InvalidDataException("The latest GitHub Release does not contain a Patrick.exe asset. Source ZIP files and GitHub Actions artifacts are not installable updates.");
        return new PatrickRelease(version, tag, new Uri(assetUrl), page, assetHash.StartsWith("sha256:", StringComparison.OrdinalIgnoreCase) ? assetHash.Substring(7) : "", checksumUrl is null ? null : new Uri(checksumUrl));
    }

    internal static async Task DownloadAndInstallAsync(PatrickRelease release, int parentProcessId)
    {
        string exePath = Environment.ProcessPath ?? throw new InvalidOperationException("Windows did not report the current Patrick.exe path.");
        string work = Path.Combine(Path.GetTempPath(), "PatrickUpdate-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(work);
        string downloadPath = Path.Combine(work, "Patrick.new.exe");
        using (var response = await Http.GetAsync(release.DownloadUri, HttpCompletionOption.ResponseHeadersRead))
        {
            response.EnsureSuccessStatusCode();
            await using var input = await response.Content.ReadAsStreamAsync();
            await using var output = new FileStream(downloadPath, FileMode.CreateNew, FileAccess.Write, FileShare.None);
            await input.CopyToAsync(output);
        }
        var info = new FileInfo(downloadPath);
        if (info.Length < 5 * 1024 * 1024)
            throw new InvalidDataException("The downloaded Patrick.exe is unexpectedly small. The installed application was not changed.");

        string expectedHash = release.Sha256;
        if (string.IsNullOrWhiteSpace(expectedHash) && release.ChecksumUri is not null)
        {
            string checksumText = await Http.GetStringAsync(release.ChecksumUri);
            expectedHash = checksumText.Trim().Split(new[] { ' ', '\t', '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries)[0];
        }
        if (string.IsNullOrWhiteSpace(expectedHash) || expectedHash.Length != 64 || !System.Text.RegularExpressions.Regex.IsMatch(expectedHash, "^[0-9a-fA-F]{64}$"))
            throw new InvalidDataException("This release does not provide a usable SHA-256 checksum. The installed application was not changed.");
        using (var sha = SHA256.Create())
        using (var stream = File.OpenRead(downloadPath))
        {
            string actual = Convert.ToHexString(await sha.ComputeHashAsync(stream)).ToLowerInvariant();
            if (!string.Equals(actual, expectedHash, StringComparison.OrdinalIgnoreCase))
                throw new InvalidDataException("The downloaded EXE failed SHA-256 verification. The installed application was not changed.");
        }

        string helper = Path.Combine(work, "Update-Patrick.ps1");
        string backupPath = exePath + ".previous";
        string script = $@"
$ErrorActionPreference = 'Stop'
$parent = {parentProcessId}
$source = '{EscapePs(downloadPath)}'
$target = '{EscapePs(exePath)}'
$backup = '{EscapePs(backupPath)}'
$work = '{EscapePs(work)}'
try {{
  if (Get-Process -Id $parent -ErrorAction SilentlyContinue) {{ Wait-Process -Id $parent -Timeout 90 -ErrorAction Stop }}
  if (!(Test-Path -LiteralPath $source)) {{ throw 'Downloaded EXE is missing.' }}
  if (Test-Path -LiteralPath $backup) {{ Move-Item -LiteralPath $backup -Destination ($backup + '.' + [guid]::NewGuid().ToString('N')) }}
  if (Test-Path -LiteralPath $target) {{ Move-Item -LiteralPath $target -Destination $backup -Force }}
  try {{ Move-Item -LiteralPath $source -Destination $target -Force }} catch {{
    if (Test-Path -LiteralPath $backup) {{ Move-Item -LiteralPath $backup -Destination $target -Force }}
    throw
  }}
  Start-Process -FilePath $target
  Start-Sleep -Seconds 2
  # Preserve the previous EXE for manual rollback.
}} catch {{
  Add-Type -AssemblyName PresentationFramework
  [System.Windows.MessageBox]::Show('Patrick update failed. Your previous EXE will be restored if possible.' + [Environment]::NewLine + $_.Exception.Message, 'Patrick Updater') | Out-Null
  if (!(Test-Path -LiteralPath $target) -and (Test-Path -LiteralPath $backup)) {{ Move-Item -LiteralPath $backup -Destination $target -Force }}
  if (Test-Path -LiteralPath $target) {{ Start-Process -FilePath $target }}
}} finally {{ Start-Sleep -Seconds 2; Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }}
";
        await File.WriteAllTextAsync(helper, script);
        var start = new ProcessStartInfo("powershell.exe") { UseShellExecute = false, CreateNoWindow = true };
        start.ArgumentList.Add("-NoProfile"); start.ArgumentList.Add("-ExecutionPolicy"); start.ArgumentList.Add("Bypass");
        start.ArgumentList.Add("-WindowStyle"); start.ArgumentList.Add("Hidden"); start.ArgumentList.Add("-File"); start.ArgumentList.Add(helper);
        _ = Process.Start(start) ?? throw new InvalidOperationException("Could not start the Patrick updater helper.");
    }

    private static string EscapePs(string value) => value.Replace("'", "''");
}
