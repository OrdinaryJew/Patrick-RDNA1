using System.Diagnostics;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Text.RegularExpressions;
using Microsoft.Win32;
using PatrickLauncher.Wpf.Models;
using PatrickLauncher.Wpf.Services;

namespace PatrickLauncher.Wpf;

public partial class LauncherWindow : Window
{
    private readonly GameDetectionService gameDetection = new();
    private readonly VictoryInstallationService engineInstallation = new();
    private readonly VictoryLaunchService launchService = new();
    private readonly VictorySettingsService settingsService = new();
    private readonly SystemDiagnosticsService diagnosticsService = new();
    private readonly PreloadHistoryService preloadHistory = new();

    private UserSettings userSettings;
    private string selectedGameFolder = string.Empty;
    private bool menuOpen;
    private bool initializingSettings = true;
    private Process? preloadProcess;
    private PerformanceOverlayWindow? performanceOverlay;
    private VictoryWindowSizingService? windowSizing;

    public LauncherWindow()
    {
        InitializeComponent();
        userSettings = settingsService.Load();
        PopulateSettingsControls();
        initializingSettings = false;

        if (userSettings.AutoDetectGameFolder)
            AutoDetectGameFolder();
        else
            ValidateGameFolder();

        RefreshDiagnostics();
    }

    private void BrowseFolder_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFolderDialog
        {
            Title = $"Select the folder containing {GameDetectionService.GameExecutableName}",
            Multiselect = false
        };

        if (dialog.ShowDialog() == true)
            SetGameFolder(dialog.FolderName);
    }

    private void SetGameFolder(string folder)
    {
        try
        {
            selectedGameFolder = Path.GetFullPath(folder.Trim());
            GameFolderText.Text = selectedGameFolder;

            if (gameDetection.IsGameFolder(selectedGameFolder))
            {
                bool installed = engineInstallation.InstallIfMissingAsync(selectedGameFolder)
                    .GetAwaiter().GetResult();
                if (!installed)
                    SetStatus("GAME FOUND - ENGINE INSTALLATION NEEDED", Brushes.Orange);
            }

            ValidateGameFolder();
        }
        catch (Exception ex)
        {
            SetStatus("ENGINE INSTALLATION FAILED", Brushes.OrangeRed);
            MessageBox.Show(
                "Patrick found the selected folder but could not install Victory.\n\n" + ex.Message,
                "Patrick Installation", MessageBoxButton.OK, MessageBoxImage.Error);
        }
    }

    private void AutoDetectGameFolder()
    {
        string? detected = gameDetection.FindGameFolder(AppContext.BaseDirectory);
        if (detected is not null)
            SetGameFolder(detected);
        else
        {
            selectedGameFolder = string.Empty;
            GameFolderText.Text = "No game folder selected";
            ValidateGameFolder();
        }
    }

    private void ValidateGameFolder()
    {
        bool folderExists = Directory.Exists(selectedGameFolder);
        bool gameExists = folderExists && gameDetection.IsGameFolder(selectedGameFolder);
        bool engineExists = gameExists && engineInstallation.IsInstalled(selectedGameFolder);

        LaunchButton.IsEnabled = gameExists && engineExists && !launchService.IsRunning;
        PreloadButton.IsEnabled = gameExists && engineExists && !launchService.IsRunning && preloadProcess is null;

        if (!folderExists)
            SetStatus("SELECT YOUR GAME FOLDER", Brushes.Plum);
        else if (!gameExists)
            SetStatus("GAME EXECUTABLE NOT FOUND", Brushes.OrangeRed);
        else if (!engineExists)
            SetStatus("GAME FOUND - VICTORY ENGINE NOT FOUND", Brushes.OrangeRed);
        else
            SetStatus("GAME FILES DETECTED  |  ENGINE READY", Brushes.LightGreen);
    }

    private void SetStatus(string message, Brush color)
    {
        GameStatus.Text = message;
        GameStatus.Foreground = color;
    }

    private void PreloadButton_Click(object sender, RoutedEventArgs e)
    {
        if (preloadProcess is not null || !PreloadButton.IsEnabled) return;

        string enginePath = engineInstallation.GetEnginePath(selectedGameFolder);
        string gamePath = gameDetection.GetGameExecutable(selectedGameFolder);
        if (preloadHistory.WasFullyPreloaded(selectedGameFolder, gamePath, enginePath))
        {
            MessageBoxResult rescan = MessageBox.Show(
                "Patrick has already completed a full shader scan for this game installation. The translations discovered by that scan are saved in Victory's persistent shader cache, so running the same scan again is normally unnecessary.\n\n" +
                "The game may still discover additional shaders during gameplay. If the game executable or Victory engine has changed, or you want to run the scan again anyway, choose Run Scan Again.",
                "Shader Cache Already Warmed", MessageBoxButton.YesNo, MessageBoxImage.Information);
            if (rescan != MessageBoxResult.Yes) return;
        }
        else
        {
            MessageBoxResult choice = MessageBox.Show(
                "Patrick will scan the selected game folder and translate shader programs it can find into Victory's on-disk shader cache. This can take a while.\n\n" +
                "You can cancel the preload at any time and launch the game immediately. Any shader translations already completed will remain cached, and the game can continue building the rest during play.\n\n" +
                "Note: this is shader-cache warm-up, not a guarantee that every graphics pipeline is pre-created.",
                "Preload Shaders", MessageBoxButton.OKCancel, MessageBoxImage.Information);
            if (choice != MessageBoxResult.OK) return;
        }

        try
        {
            string engine = engineInstallation.GetEnginePath(selectedGameFolder);
            var startInfo = new ProcessStartInfo
            {
                FileName = engine,
                WorkingDirectory = Path.GetDirectoryName(engine)!,
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true
            };
            startInfo.ArgumentList.Add("translate");
            startInfo.ArgumentList.Add(selectedGameFolder);
            startInfo.ArgumentList.Add("--warm");
            startInfo.ArgumentList.Add("all");
            foreach (var setting in settingsService.GetLaunchOptions(userSettings).EnvironmentVariables)
                startInfo.Environment[setting.Key] = setting.Value;

            preloadProcess = new Process { StartInfo = startInfo, EnableRaisingEvents = true };
            preloadProcess.OutputDataReceived += PreloadOutputReceived;
            preloadProcess.ErrorDataReceived += PreloadOutputReceived;
            preloadProcess.Exited += PreloadProcess_Exited;
            if (!preloadProcess.Start())
                throw new InvalidOperationException("Windows could not start the Victory shader warm-up process.");

            PreloadStatusText.Text = "Shader-cache warm-up is running. You can cancel and launch at any time.";
            PreloadProgressBar.Visibility = Visibility.Visible;
            PreloadProgressBar.IsIndeterminate = true;
            PreloadProgressDetailsText.Text = "Shaders rendered: waiting for first update  |  Elapsed: 0 s  |  Estimated remaining: unavailable until Victory reports a total";
            PreloadActionPanel.Visibility = Visibility.Visible;
            PreloadButton.IsEnabled = false;
            LaunchButton.IsEnabled = false;
            preloadProcess.BeginOutputReadLine();
            preloadProcess.BeginErrorReadLine();
        }
        catch (Exception ex)
        {
            preloadProcess?.Dispose();
            preloadProcess = null;
            PreloadActionPanel.Visibility = Visibility.Collapsed;
            PreloadStatusText.Text = "Could not start shader preload: " + ex.Message;
            ValidateGameFolder();
        }
    }

    private void PreloadOutputReceived(object sender, DataReceivedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(e.Data)) return;
        Dispatcher.BeginInvoke(() =>
        {
            if (preloadProcess is null) return;

            Match progress = Regex.Match(e.Data,
                @"warm-up\s+(?<count>[\d,]+)\s+shaders so far,\s+(?<seconds>[\d.]+)\s+s",
                RegexOptions.IgnoreCase);
            if (progress.Success)
            {
                string count = progress.Groups["count"].Value;
                string seconds = progress.Groups["seconds"].Value;
                PreloadStatusText.Text = "Shader-cache warm-up in progress...";
                PreloadProgressDetailsText.Text =
                    $"Shaders rendered: {count}  |  Elapsed: {seconds} s  |  Estimated remaining: unavailable (Victory does not report the total)";
                return;
            }

            Match summary = Regex.Match(e.Data,
                @"(?<asked>all|[\d,]+) hashes asked,\s*(?<found>[\d,]+) found:\s*(?<translated>[\d,]+) translated now,\s*(?<cached>[\d,]+) in the cache already,\s*(?<failed>[\d,]+) do not translate;\s*(?<seconds>[\d.]+) s on (?<threads>\d+) threads(?<stopped>.*)",
                RegexOptions.IgnoreCase);
            if (summary.Success)
            {
                PreloadStatusText.Text = "Shader-cache scan finished.";
                PreloadProgressDetailsText.Text =
                    $"Hashes: {summary.Groups["asked"].Value}  |  Found: {summary.Groups["found"].Value}  |  Newly cached: {summary.Groups["translated"].Value}  |  Already cached: {summary.Groups["cached"].Value}  |  Not translated: {summary.Groups["failed"].Value}  |  Time: {summary.Groups["seconds"].Value} s" +
                    (string.IsNullOrWhiteSpace(summary.Groups["stopped"].Value) ? string.Empty : "  |  " + summary.Groups["stopped"].Value.Trim());
            }
        });
    }

    private void PreloadProcess_Exited(object? sender, EventArgs e)
    {
        int exitCode = -1;
        try { if (sender is Process process) exitCode = process.ExitCode; } catch { }
        Dispatcher.BeginInvoke(() =>
        {
            bool completed = exitCode == 0;
            if (completed)
            {
                try
                {
                    preloadHistory.MarkFullyPreloaded(
                        selectedGameFolder,
                        gameDetection.GetGameExecutable(selectedGameFolder),
                        engineInstallation.GetEnginePath(selectedGameFolder));
                }
                catch (Exception ex)
                {
                    PreloadStatusText.Text = "Shader scan finished, but Patrick could not save its scan history: " + ex.Message;
                }
            }
            if (string.IsNullOrWhiteSpace(PreloadStatusText.Text) || !PreloadStatusText.Text.StartsWith("Shader scan finished, but", StringComparison.Ordinal))
                PreloadStatusText.Text = completed
                    ? "Shader scan finished. Completed translations are stored in Victory's cache for future launches."
                    : $"Shader scan stopped or ended with an error (exit code {exitCode}). Completed translations remain cached.";
            PreloadProgressBar.IsIndeterminate = false;
            PreloadProgressBar.Visibility = Visibility.Collapsed;
            CleanupPreloadProcess();
            PreloadActionPanel.Visibility = Visibility.Collapsed;
            ValidateGameFolder();
        });
    }

    private void CancelPreload_Click(object sender, RoutedEventArgs e)
    {
        StopPreloadProcess();
        PreloadStatusText.Text = "Preload cancelled. Any completed shader translations remain cached.";
        PreloadProgressBar.IsIndeterminate = false;
        PreloadProgressBar.Visibility = Visibility.Collapsed;
        PreloadActionPanel.Visibility = Visibility.Collapsed;
        ValidateGameFolder();
    }

    private void LaunchDuringPreload_Click(object sender, RoutedEventArgs e)
    {
        StopPreloadProcess();
        PreloadStatusText.Text = "Preload stopped. Completed shader translations remain cached; launching the game now.";
        PreloadProgressBar.IsIndeterminate = false;
        PreloadProgressBar.Visibility = Visibility.Collapsed;
        PreloadActionPanel.Visibility = Visibility.Collapsed;
        LaunchButton_Click(sender, e);
    }

    private void StopPreloadProcess()
    {
        try
        {
            if (preloadProcess is { HasExited: false } process)
            {
                process.Kill(entireProcessTree: true);
                process.WaitForExit(5000);
            }
        }
        catch (InvalidOperationException) { }
        catch (System.ComponentModel.Win32Exception) { }
        CleanupPreloadProcess();
    }

    private void CleanupPreloadProcess()
    {
        if (preloadProcess is null) return;
        try { preloadProcess.Dispose(); } catch { }
        preloadProcess = null;
    }

    private void LaunchButton_Click(object sender, RoutedEventArgs e)
    {
        string game = gameDetection.GetGameExecutable(selectedGameFolder);
        string engine = engineInstallation.GetEnginePath(selectedGameFolder);

        if (!gameDetection.IsGameFolder(selectedGameFolder) || !engineInstallation.IsInstalled(selectedGameFolder))
        {
            MessageBox.Show(
                $"Patrick cannot find both required files.\n\nGame: {game}\nVictory: {engine}\n\n" +
                "Select the folder containing game_scarlett_master.exe.",
                "Patrick Launcher", MessageBoxButton.OK, MessageBoxImage.Warning);
            ValidateGameFolder();
            return;
        }

        try
        {
            var errors = settingsService.Validate(userSettings);
            if (errors.Count > 0)
                throw new InvalidOperationException(string.Join(Environment.NewLine, errors));

            Process process = launchService.Start(engine, game, settingsService.GetLaunchOptions(userSettings));
            windowSizing?.Dispose();
            var dimensions = userSettings.DisplayMode.Split('x');
            int width = int.TryParse(dimensions.ElementAtOrDefault(0), out int parsedWidth) ? parsedWidth : 1920;
            int height = int.TryParse(dimensions.ElementAtOrDefault(1), out int parsedHeight) ? parsedHeight : 1080;
            windowSizing = new VictoryWindowSizingService(process, width, height, userSettings.StartFullscreen);
            windowSizing.Start();
            if (userSettings.ShowPerformanceOverlay)
            {
                performanceOverlay?.Close();
                performanceOverlay = new PerformanceOverlayWindow(process, userSettings.SelectedProfile.ToString());
                performanceOverlay.Show();
            }
            LaunchButton.IsEnabled = false;
            LaunchButton.Content = "ENGINE RUNNING";
            SetStatus("STARTING VICTORY ENGINE...", Brushes.LightGreen);

            process.EnableRaisingEvents = true;
            process.Exited += (_, _) => Dispatcher.Invoke(() =>
            {
                windowSizing?.Dispose();
                windowSizing = null;
                LaunchButton.Content = "▶    LAUNCH GAME";
                ValidateGameFolder();
            });

            if (userSettings.MinimizeOnLaunch)
                WindowState = WindowState.Minimized;
        }
        catch (Exception ex)
        {
            MessageBox.Show("Patrick could not start Victory.\n\n" + ex.Message,
                "Patrick Launch Error", MessageBoxButton.OK, MessageBoxImage.Error);
            LaunchButton.Content = "▶    LAUNCH GAME";
            ValidateGameFolder();
        }
    }

    private void MenuButton_Click(object sender, RoutedEventArgs e)
    {
        menuOpen = !menuOpen;
        MenuDismissOverlay.Visibility = menuOpen ? Visibility.Visible : Visibility.Collapsed;
        AnimateSidebar(menuOpen ? 218 : 0, 220);
    }

    private void HomeButton_Click(object sender, RoutedEventArgs e) => ShowPage(HomePage);
    private void SettingsButton_Click(object sender, RoutedEventArgs e) => ShowPage(SettingsPage);
    private void AboutButton_Click(object sender, RoutedEventArgs e) => ShowPage(AboutPage);

    private void ShowPage(UIElement page)
    {
        HomePage.Visibility = Visibility.Collapsed;
        SettingsPage.Visibility = Visibility.Collapsed;
        AboutPage.Visibility = Visibility.Collapsed;
        page.Visibility = Visibility.Visible;
        CloseMenu();
        if (ReferenceEquals(page, SettingsPage)) RefreshDiagnostics();
    }

    private void CloseMenu()
    {
        menuOpen = false;
        MenuDismissOverlay.Visibility = Visibility.Collapsed;
        AnimateSidebar(0, 180);
    }

    private void MenuDismissOverlay_MouseDown(object sender, System.Windows.Input.MouseButtonEventArgs e)
    {
        CloseMenu();
        e.Handled = true;
    }

    private void AnimateSidebar(double width, int durationMs)
    {
        var animation = new DoubleAnimation
        {
            To = width,
            Duration = TimeSpan.FromMilliseconds(durationMs),
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseOut }
        };
        Sidebar.BeginAnimation(FrameworkElement.WidthProperty, animation);
    }

    private void ProfileComboBox_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (initializingSettings || ProfileComboBox.SelectedItem is not ComboBoxItem item ||
            !Enum.TryParse(item.Tag?.ToString(), out VictoryProfile profile)) return;

        if (profile == VictoryProfile.Custom)
        {
            userSettings = userSettings.Clone();
            userSettings.SelectedProfile = VictoryProfile.Custom;
        }
        else
        {
            UserSettings previous = userSettings;
            UserSettings preset = settingsService.CreateProfile(profile);
            preset.AutoDetectGameFolder = previous.AutoDetectGameFolder;
            preset.MinimizeOnLaunch = previous.MinimizeOnLaunch;
            preset.ShowPerformanceOverlay = previous.ShowPerformanceOverlay;
            preset.CustomEnvironmentVariables = new Dictionary<string, string>(
                previous.CustomEnvironmentVariables, StringComparer.OrdinalIgnoreCase);
            userSettings = preset;
        }
        PopulateSettingsControls();
        PersistSettingsFromControls();
    }

    private void PopulateSettingsControls()
    {
        initializingSettings = true;
        AutoDetectCheckBox.IsChecked = userSettings.AutoDetectGameFolder;
        MinimizeOnLaunchCheckBox.IsChecked = userSettings.MinimizeOnLaunch;
        PerformanceOverlayCheckBox.IsChecked = userSettings.ShowPerformanceOverlay;
        StartFullscreenCheckBox.IsChecked = userSettings.StartFullscreen;
        bool resolutionMatched = false;
        foreach (ComboBoxItem item in ResolutionComboBox.Items)
        {
            if (string.Equals(item.Tag?.ToString(), userSettings.DisplayMode, StringComparison.OrdinalIgnoreCase))
            { ResolutionComboBox.SelectedItem = item; resolutionMatched = true; break; }
        }
        if (!resolutionMatched)
        {
            ResolutionComboBox.SelectedIndex = 0;
            userSettings.DisplayMode = "1920x1080";
        }
        CardBuffersMbTextBox.Text = userSettings.CardBuffersMb.ToString();
        CardBuffersMinKbTextBox.Text = userSettings.CardBuffersMinKb?.ToString() ?? string.Empty;
        CardBuffersMinMbTextBox.Text = userSettings.CardBuffersMinMb?.ToString() ?? string.Empty;
        IdleListsTextBox.Text = userSettings.IdleLists.ToString();

        foreach (ComboBoxItem item in ProfileComboBox.Items)
        {
            if (string.Equals(item.Tag?.ToString(), userSettings.SelectedProfile.ToString(), StringComparison.OrdinalIgnoreCase))
            {
                ProfileComboBox.SelectedItem = item;
                break;
            }
        }
        foreach (ComboBoxItem item in StagingPoolComboBox.Items)
        {
            if (string.Equals(item.Tag?.ToString(), userSettings.StagingPool, StringComparison.OrdinalIgnoreCase))
            {
                StagingPoolComboBox.SelectedItem = item;
                break;
            }
        }

        AdvancedEnvironmentTextBox.Text = string.Join(Environment.NewLine,
            userSettings.CustomEnvironmentVariables.OrderBy(x => x.Key).Select(x => $"{x.Key}={x.Value}"));
        ProfileDescriptionText.Text = GetProfileDescription(userSettings.SelectedProfile);
        initializingSettings = false;
    }

    private static string GetProfileDescription(VictoryProfile profile) => profile switch
    {
        VictoryProfile.Baseline => "Reference profile: the documented Victory README run settings, including 1280 MB card-buffer budget, 64 KB minimum, 32 idle lists, and staging pool disabled.",
        VictoryProfile.LowVram => "Experimental: caps the card-buffer copy budget at 512 MB and uses a 16 MB minimum buffer size. This can shift more copies into system RAM and may reduce performance.",
        VictoryProfile.SixteenGbRam => "Experimental VRAM-first tradeoff: raises the card-buffer budget to 1536 MB while retaining the 64 KB minimum. This may reduce host-memory copies but consumes more dedicated VRAM.",
        _ => "Custom profile: adjust the documented controls below and add verified VICTORY_* overrides in Advanced."
    };

    private void SettingsCheckBox_Changed(object sender, RoutedEventArgs e)
    {
        if (!initializingSettings) PersistSettingsFromControls();
    }

    private void DisplaySettings_Changed(object sender, RoutedEventArgs e)
    {
        if (!initializingSettings && IsLoaded) PersistSettingsFromControls();
    }

    private void SettingsInput_LostFocus(object sender, RoutedEventArgs e)
    {
        if (!initializingSettings) PersistSettingsFromControls();
    }

    private void StagingPoolComboBox_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (!initializingSettings && IsLoaded) PersistSettingsFromControls();
    }

    private void PersistSettingsFromControls()
    {
        try
        {
            UserSettings updated = ReadSettingsFromControls();
            settingsService.Save(updated);
            userSettings = updated;
            SettingsStatusText.Text = "Settings saved automatically. Changes apply on the next launch.";
        }
        catch (Exception ex)
        {
            SettingsStatusText.Text = "Not saved yet: " + ex.Message;
        }
    }

    private void ApplySettings_Click(object sender, RoutedEventArgs e)
    {
        try
        {
            UserSettings updated = ReadSettingsFromControls();
            settingsService.Save(updated);
            userSettings = updated;
            SettingsStatusText.Text = $"Settings saved to {settingsService.SettingsPath}. Changes apply on the next launch.";
            if (userSettings.AutoDetectGameFolder && string.IsNullOrWhiteSpace(selectedGameFolder))
                AutoDetectGameFolder();
        }
        catch (Exception ex)
        {
            SettingsStatusText.Text = "Settings were not saved: " + ex.Message;
            MessageBox.Show(ex.Message, "Invalid Patrick Settings", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private UserSettings ReadSettingsFromControls()
    {
        UserSettings updated = userSettings.Clone();
        updated.SelectedProfile = GetSelectedProfile();
        updated.AutoDetectGameFolder = AutoDetectCheckBox.IsChecked == true;
        updated.MinimizeOnLaunch = MinimizeOnLaunchCheckBox.IsChecked == true;
        updated.ShowPerformanceOverlay = PerformanceOverlayCheckBox.IsChecked == true;
        updated.StartFullscreen = StartFullscreenCheckBox.IsChecked == true;
        updated.DisplayMode = (ResolutionComboBox.SelectedItem as ComboBoxItem)?.Tag?.ToString() ?? "1920x1080";
        updated.CardBuffersMb = ParseRequiredInt(CardBuffersMbTextBox.Text, "Card buffer budget");
        updated.CardBuffersMinKb = ParseOptionalInt(CardBuffersMinKbTextBox.Text, "Minimum card-buffer KB");
        updated.CardBuffersMinMb = ParseOptionalInt(CardBuffersMinMbTextBox.Text, "Minimum card-buffer MB");
        updated.IdleLists = ParseRequiredInt(IdleListsTextBox.Text, "Idle command lists");
        updated.StagingPool = (StagingPoolComboBox.SelectedItem as ComboBoxItem)?.Tag?.ToString() ?? "0";
        updated.CustomEnvironmentVariables = ParseAdvancedEnvironment(AdvancedEnvironmentTextBox.Text);
        return updated;
    }

    private VictoryProfile GetSelectedProfile()
    {
        string? tag = (ProfileComboBox.SelectedItem as ComboBoxItem)?.Tag?.ToString();
        return Enum.TryParse(tag, out VictoryProfile profile) ? profile : VictoryProfile.Baseline;
    }

    private static int ParseRequiredInt(string text, string label) =>
        int.TryParse(text.Trim(), out int value) ? value : throw new ArgumentException($"{label} must be a whole number.");

    private static int? ParseOptionalInt(string text, string label) =>
        string.IsNullOrWhiteSpace(text) ? null : ParseRequiredInt(text, label);

    private static Dictionary<string, string> ParseAdvancedEnvironment(string text)
    {
        var result = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        using var reader = new StringReader(text ?? string.Empty);
        string? line;
        int lineNumber = 0;
        while ((line = reader.ReadLine()) is not null)
        {
            lineNumber++;
            line = line.Trim();
            if (line.Length == 0 || line.StartsWith('#')) continue;
            int separator = line.IndexOf('=');
            if (separator <= 0) throw new ArgumentException($"Advanced setting line {lineNumber} must use KEY=VALUE format.");
            string key = line[..separator].Trim();
            string value = line[(separator + 1)..].Trim();
            if (!result.TryAdd(key, value)) throw new ArgumentException($"Duplicate advanced setting: {key}");
        }
        return result;
    }

    private void ResetSettings_Click(object sender, RoutedEventArgs e)
    {
        if (MessageBox.Show("Restore the documented baseline profile and default launcher preferences?",
            "Restore Baseline", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
        try
        {
            userSettings = settingsService.CreateProfile(VictoryProfile.Baseline);
            settingsService.Save(userSettings);
            PopulateSettingsControls();
            SettingsStatusText.Text = "Baseline settings restored and saved.";
        }
        catch (Exception ex)
        {
            SettingsStatusText.Text = "Could not restore settings: " + ex.Message;
        }
    }

    private void RefreshDiagnostics_Click(object sender, RoutedEventArgs e) => RefreshDiagnostics();

    private void RefreshDiagnostics()
    {
        try
        {
            SystemDiagnosticsSnapshot snapshot = diagnosticsService.GetSnapshot();
            RamDiagnosticsText.Text = $"System RAM: {snapshot.UsedRamGb:F1} GB used / {snapshot.TotalRamGb:F1} GB total  |  " +
                                      $"{snapshot.AvailableRamGb:F1} GB available  |  {snapshot.RamUsagePercent}% used";
            GpuDiagnosticsText.Text = snapshot.Gpus.Count == 0
                ? "GPU adapters: Windows did not return adapter details."
                : "GPU adapters:\n" + string.Join("\n", snapshot.Gpus.Select(g =>
                    $"• {g.Name} — {g.DedicatedMemoryGb:F1} GB dedicated capacity; {g.SharedMemoryGb:F1} GB shared-memory capacity"));
        }
        catch (Exception ex)
        {
            RamDiagnosticsText.Text = "System diagnostics unavailable: " + ex.Message;
            GpuDiagnosticsText.Text = "GPU adapter information unavailable.";
        }
    }

    protected override void OnClosed(EventArgs e)
    {
        if (!initializingSettings)
            PersistSettingsFromControls();
        StopPreloadProcess();
        performanceOverlay?.Close();
        launchService.Dispose();
        base.OnClosed(e);
    }
}
