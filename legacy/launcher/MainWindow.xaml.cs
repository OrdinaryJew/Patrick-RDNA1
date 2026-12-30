using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using System.ComponentModel;
using System.Windows.Threading;
using Microsoft.Win32;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace PatrickLauncher.Wpf;

public partial class MainWindow : Window
{
    private const string GameExecutableName = "game_scarlett_master.exe";
    private const string VodkaScriptName = "Test16.ps1";

    private string selectedGameFolder = string.Empty;
    private Process? runtimeProcess;
    private bool shaderPreparationActive;
    private bool updateInstalling;
    private string? latestShaderOutput;
    private bool RuntimeBusy => shaderPreparationActive || updateInstalling ||
        runtimeProcess is not null;
    private bool menuOpen;
    private bool loadingSettings = true;
    private readonly string settingsPath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
        "Patrick", "settings.json");

    private sealed class PatrickSettings
    {
        public string ConsoleProfile { get; set; } = "Series S";
        public bool Benchmark { get; set; } = false;
        public string GameFolder { get; set; } = "";
        public string DisplayResolution { get; set; } = "1664x936";
        public bool Borderless { get; set; } = true;
        public bool AutoCheckUpdates { get; set; } = true;
    }

    private PatrickSettings settings = new();

    public MainWindow()
    {
        InitializeComponent();
        menuOpen = false;
        Sidebar.BeginAnimation(FrameworkElement.WidthProperty, null);
        MainContentHost.BeginAnimation(FrameworkElement.MarginProperty, null);
        Sidebar.Width = 0;
        MainContentHost.Margin = new Thickness(0, 0, 0, 0);
        UpdateSidebarNavigation();
        LoadSettings();
        if (Directory.Exists(settings.GameFolder) && File.Exists(Path.Combine(settings.GameFolder, GameExecutableName))) {
            selectedGameFolder = settings.GameFolder;
            GameFolderText.Text = selectedGameFolder;
        } else AutoDetectGameFolder();
        ValidateGameFolder();
        HardwareInfoText.Text = GetHardwareSummary();
        AutoUpdateCheck.IsChecked = settings.AutoCheckUpdates;
        Loaded += MainWindow_Loaded;
    }

    private string FindVodkaScript()
    {
        string script = Path.Combine(RuntimeInstaller.RuntimeRoot, VodkaScriptName);
        return File.Exists(script) ? script : string.Empty;
    }

    private void LoadSettings()
    {
        try
        {
            if (File.Exists(settingsPath))
            {
                settings = JsonSerializer.Deserialize<PatrickSettings>(
                    File.ReadAllText(settingsPath)) ?? new PatrickSettings();
            }
        }
        catch
        {
            settings = new PatrickSettings();
        }

        loadingSettings = true;
        ProfileCombo.SelectedIndex = settings.ConsoleProfile.Equals(
            "Series X", StringComparison.OrdinalIgnoreCase) || settings.ConsoleProfile.Equals(
            "series-x", StringComparison.OrdinalIgnoreCase) ? 1 : 0;

        SetComboByTag(DisplayResolutionCombo, NormalizeResolutionTag(settings.DisplayResolution), "1664x936");
        BenchmarkCheck.IsChecked = settings.Benchmark;
        BorderlessCheck.IsChecked = settings.Borderless;
        loadingSettings = false;
    }

    private static string NormalizeResolutionTag(string value)
    {
        // Migrate older saved values (named upscaler presets and "default") to the new pixel-size choices.
        return value?.Trim().ToLowerInvariant() switch
        {
            "1280x720" => "1280x720",
            "1664x936" => "1664x936",
            "1920x1080" => "1664x936",
            "default" => "1664x936",
            "native" => "1664x936",
            "ultra quality" or "quality" or "balanced" or "performance" or "ultra performance" => "1664x936",
            _ => "1664x936"
        };
    }

    private static void SetComboByTag(ComboBox combo, string value, string fallback)
    {
        foreach (ComboBoxItem item in combo.Items)
        {
            if (string.Equals(item.Tag?.ToString(), value, StringComparison.OrdinalIgnoreCase))
            {
                combo.SelectedItem = item;
                return;
            }
        }
        foreach (ComboBoxItem item in combo.Items)
        {
            if (string.Equals(item.Tag?.ToString(), fallback, StringComparison.OrdinalIgnoreCase))
            {
                combo.SelectedItem = item;
                return;
            }
        }
        combo.SelectedIndex = 0;
    }

    private void Settings_SelectionChanged(object sender, SelectionChangedEventArgs e) => SaveSettingsFromControls();

    private void Settings_CheckChanged(object sender, RoutedEventArgs e) => SaveSettingsFromControls();

    private void SaveSettingsFromControls()
    {
        if (loadingSettings || !IsInitialized)
            return;

        settings.ConsoleProfile = ProfileCombo.SelectedIndex == 1 ? "Series X" : "Series S";
        settings.DisplayResolution = (DisplayResolutionCombo.SelectedItem as ComboBoxItem)?.Tag?.ToString() ?? "1664x936";
        settings.Borderless = BorderlessCheck.IsChecked == true;
        settings.AutoCheckUpdates = AutoUpdateCheck.IsChecked == true;
        settings.Benchmark = BenchmarkCheck.IsChecked == true;
        settings.GameFolder = selectedGameFolder;

        try
        {
            string? directory = Path.GetDirectoryName(settingsPath);
            if (!string.IsNullOrEmpty(directory))
                Directory.CreateDirectory(directory);
            File.WriteAllText(settingsPath,
                JsonSerializer.Serialize(settings, new JsonSerializerOptions { WriteIndented = true }));
        }
        catch (Exception ex)
        {
            MessageBox.Show("Patrick could not save these preferences.\n\n" + ex.Message,
                "Settings", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void BrowseFolder_Click(object sender, RoutedEventArgs e)
    {
        if (shaderPreparationActive)
        {
            MessageBox.Show("Wait for shader preparation to finish before changing the game folder.");
            return;
        }
        var dialog = new OpenFolderDialog
        {
            Title = "Select the folder containing game_scarlett_master.exe",
            Multiselect = false
        };

        if (dialog.ShowDialog() == true)
        {
            selectedGameFolder = Path.GetFullPath(dialog.FolderName);
            GameFolderText.Text = selectedGameFolder;
            SaveSettingsFromControls();
            ValidateGameFolder();
        }
    }

    private void AutoDetectGameFolder()
    {
        DirectoryInfo? directory = new DirectoryInfo(AppContext.BaseDirectory);
        while (directory is not null)
        {
            if (File.Exists(Path.Combine(directory.FullName, GameExecutableName)))
            {
                selectedGameFolder = directory.FullName;
                GameFolderText.Text = selectedGameFolder;
                return;
            }
            directory = directory.Parent;
        }

        selectedGameFolder = string.Empty;
        GameFolderText.Text = "No game folder selected";
    }

    private void ValidateGameFolder()
    {
        bool folderSelected = !string.IsNullOrWhiteSpace(selectedGameFolder)
                              && Directory.Exists(selectedGameFolder);
        bool gameExists = folderSelected &&
                          File.Exists(Path.Combine(selectedGameFolder, GameExecutableName));
        bool runtimeExists = !string.IsNullOrEmpty(FindVodkaScript()) &&
            File.Exists(Path.Combine(RuntimeInstaller.RuntimeRoot, "vodka.exe"));

        PreloadShadersButton.IsEnabled = gameExists && runtimeExists && !RuntimeBusy;
        LaunchButton.IsEnabled = gameExists && runtimeExists && !RuntimeBusy;
        RefreshShaderStatus();
        ProfileCombo.IsEnabled = !shaderPreparationActive;
        DisplayResolutionCombo.IsEnabled = !shaderPreparationActive;

        if (shaderPreparationActive)
        {
            GameStatus.Text = "PREPARING SHADERS IN BACKGROUND...";
            GameStatus.Foreground = Brushes.LightGreen;
            return;
        }

        if (!folderSelected)
        {
            GameStatus.Text = "SELECT YOUR GAME FOLDER";
            GameStatus.Foreground = Brushes.Plum;
        }
        else if (!gameExists)
        {
            GameStatus.Text = "GAME EXECUTABLE NOT FOUND";
            GameStatus.Foreground = Brushes.OrangeRed;
        }
        else if (!runtimeExists)
        {
            GameStatus.Text = "PATRICK 1.0.1 RUNTIME NOT INSTALLED";
            GameStatus.Foreground = Brushes.OrangeRed;
        }
        else
        {
            GameStatus.Text = "GAME FILES DETECTED  |  PATRICK 1.0.1 READY";
            GameStatus.Foreground = Brushes.LightGreen;
        }
    }

    private void LaunchButton_Click(object sender, RoutedEventArgs e)
    {
        if (RuntimeBusy) return;
        string game = string.IsNullOrWhiteSpace(selectedGameFolder)
            ? string.Empty
            : Path.Combine(selectedGameFolder, GameExecutableName);
        string script = FindVodkaScript();

        if (!File.Exists(game))
        {
            MessageBox.Show($"Patrick cannot find the game executable:\n{game}",
                "Patrick Launcher", MessageBoxButton.OK, MessageBoxImage.Warning);
            ValidateGameFolder();
            return;
        }

        if (string.IsNullOrEmpty(script))
        {
            MessageBox.Show(
                "Patrick 1.0.1 runtime was not found.\n\nExpected location:\n" +
                Path.Combine(RuntimeInstaller.RuntimeRoot, VodkaScriptName),
                "Patrick Launcher", MessageBoxButton.OK, MessageBoxImage.Warning);
            ValidateGameFolder();
            return;
        }

        try
        {
            var startInfo = new ProcessStartInfo
            {
                FileName = "powershell.exe",
                WorkingDirectory = Path.GetDirectoryName(script)!,
                UseShellExecute = false
            };
            startInfo.ArgumentList.Add("-NoProfile");
            startInfo.ArgumentList.Add("-ExecutionPolicy");
            startInfo.ArgumentList.Add("Bypass");
            startInfo.ArgumentList.Add("-File");
            startInfo.ArgumentList.Add(script);
            startInfo.ArgumentList.Add("Run");
            startInfo.ArgumentList.Add("-InstalledRuntime");
            startInfo.ArgumentList.Add(RuntimeInstaller.RuntimeRoot);
            startInfo.ArgumentList.Add("-ReleaseUserDataRoot");
            startInfo.ArgumentList.Add(RuntimeInstaller.UserDataRoot);
            startInfo.ArgumentList.Add("-Tuning");
            startInfo.ArgumentList.Add(settings.DisplayResolution == "1280x720" ? "Performance" : "Release");
            startInfo.ArgumentList.Add(settings.Benchmark ? "-SaveBenchmark" : "-ManualCapture");
            startInfo.ArgumentList.Add("-GameExe");
            startInfo.ArgumentList.Add(game);
            startInfo.ArgumentList.Add("-Console");
            startInfo.ArgumentList.Add(settings.ConsoleProfile == "Series X" ? "series-x" : "series-s");
            startInfo.ArgumentList.Add("-DisplayMode");
            startInfo.ArgumentList.Add(settings.Borderless ? "borderless" : "windowed");

            runtimeProcess = Process.Start(startInfo)
                ?? throw new InvalidOperationException("Windows could not start Patrick 1.0.1.");

            PreloadShadersButton.IsEnabled = false;
            LaunchButton.IsEnabled = false;
            LaunchButton.Content = "PATRICK STARTING";
            GameStatus.Text = "STARTING PATRICK 1.0.1...";
            GameStatus.Foreground = Brushes.LightGreen;

            var launched = runtimeProcess;
            launched.Exited += (_, _) => Dispatcher.BeginInvoke(new Action(() =>
            {
                if (!IsLoaded || runtimeProcess != launched) return;
                int exitCode = launched.ExitCode;
                runtimeProcess = null;
                launched.Dispose();
                LaunchButton.Content = "▶    LAUNCH GAME";
                ValidateGameFolder();
                if (exitCode != 0)
                    MessageBox.Show("The runtime or benchmark exited with an error. Review the PowerShell console and runtime logs.", "Patrick", MessageBoxButton.OK, MessageBoxImage.Warning);
            }));
            launched.EnableRaisingEvents = true;
        }
        catch (Exception ex)
        {
            MessageBox.Show("Patrick could not start Patrick 1.0.1.\n\n" + ex.Message,
                "Patrick Launch Error", MessageBoxButton.OK, MessageBoxImage.Error);
            LaunchButton.Content = "▶    LAUNCH GAME";
            ValidateGameFolder();
        }
    }

    private async void MainWindow_Loaded(object sender, RoutedEventArgs e)
    {
        if (settings.AutoCheckUpdates) await CheckForUpdatesAsync(silent: true);
    }

    private async void CheckUpdates_Click(object sender, RoutedEventArgs e)
    {
        await CheckForUpdatesAsync(silent: false);
    }

    private async Task CheckForUpdatesAsync(bool silent)
    {
        CheckUpdatesButton.IsEnabled = false;
        UpdateStatusText.Text = "Checking GitHub releases...";
        try
        {
            var release = await ReleaseUpdater.GetLatestReleaseAsync();
            if (release is null)
            {
                UpdateStatusText.Text = "No published Patrick release found.";
                if (!silent) MessageBox.Show("No published Patrick release was found. The updater only installs a Patrick.exe attached to an official GitHub Release.", "Patrick Updates", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }

            var current = ReleaseUpdater.GetCurrentVersion();
            if (release.Version <= current)
            {
                UpdateStatusText.Text = $"Patrick is up to date ({current}).";
                if (!silent) MessageBox.Show($"You're running the latest Patrick version ({current}).", "Patrick Updates", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }

            UpdateStatusText.Text = $"Update available: {release.Version}";
            var choice = MessageBox.Show(
                $"Patrick {release.Version} is available.\n\nInstalled version: {current}\n\nWould you like to download and install it now? Patrick will close and reopen when the update is complete.",
                "Patrick Update Available", MessageBoxButton.YesNo, MessageBoxImage.Information);
            if (choice == MessageBoxResult.Yes)
            {
                if (RuntimeBusy)
                {
                    UpdateStatusText.Text = "Update available — finish the current operation before installing.";
                    MessageBox.Show("Finish shader preparation or close the game before updating Patrick.");
                    return;
                }
                updateInstalling = true;
                ValidateGameFolder();
                UpdateStatusText.Text = "Downloading update...";
                CheckUpdatesButton.IsEnabled = false;
                try
                {
                    await ReleaseUpdater.DownloadAndInstallAsync(release, Environment.ProcessId);
                    Application.Current.Shutdown();
                }
                finally
                {
                    updateInstalling = false;
                    if (IsLoaded) ValidateGameFolder();
                }
            }
        }
        catch (Exception ex)
        {
            UpdateStatusText.Text = "Update check failed.";
            if (!silent) MessageBox.Show("Patrick couldn't check for updates.\n\n" + ex.Message, "Patrick Updates", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
        finally
        {
            if (IsLoaded) CheckUpdatesButton.IsEnabled = true;
        }
    }

    private static string GetHardwareSummary()
    {
        string cpu = "Unknown CPU";
        string gpu = GetDisplayAdapterName();
        string ram = "Unknown RAM";
        string vram = GetDedicatedVideoMemory();

        try
        {
            using RegistryKey? key = Registry.LocalMachine.OpenSubKey(
                @"HARDWARE\DESCRIPTION\System\CentralProcessor\0");
            cpu = key?.GetValue("ProcessorNameString")?.ToString()?.Trim() ?? cpu;
        }
        catch { }

        try
        {
            var status = new MEMORYSTATUSEX();
            if (GlobalMemoryStatusEx(status))
                ram = $"{status.ullTotalPhys / (1024d * 1024d * 1024d):0.0} GB";
        }
        catch { }

        return $"CPU     {cpu}\nGPU     {gpu}\nVRAM  {vram}\nRAM     {ram}\nOS       {Environment.OSVersion.VersionString}";
    }

    private static string GetDedicatedVideoMemory()
    {
        // Prefer the 64-bit qwMemorySize value; Win32_VideoController.AdapterRAM is 32-bit
        // and can incorrectly cap modern GPU memory reports at 4 GB.
        try
        {
            using RegistryKey? video = Registry.LocalMachine.OpenSubKey(
                @"SYSTEM\CurrentControlSet\Control\Video");
            if (video is not null)
            {
                foreach (string adapter in video.GetSubKeyNames())
                {
                    using RegistryKey? instance = video.OpenSubKey(adapter + @"\0000");
                    if (instance is null) continue;
                    object? raw = instance.GetValue("HardwareInformation.qwMemorySize")
                        ?? instance.GetValue("HardwareInformation.MemorySize");
                    if (raw is null) continue;
                    ulong bytes = raw switch
                    {
                        long l when l > 0 => (ulong)l,
                        int i when i > 0 => (ulong)i,
                        byte[] b when b.Length >= 8 => BitConverter.ToUInt64(b, 0),
                        _ => 0
                    };
                    if (bytes > 0) return $"{bytes / (1024d * 1024d * 1024d):0.0} GB";
                }
            }
        }
        catch { }
        return "Unavailable";
    }

    private static string GetDisplayAdapterName()
    {
        try
        {
            var device = new DISPLAY_DEVICE();
            device.cb = Marshal.SizeOf<DISPLAY_DEVICE>();
            if (EnumDisplayDevices(null, 0, ref device, 0) && !string.IsNullOrWhiteSpace(device.DeviceString))
                return device.DeviceString.Trim();
        }
        catch { }
        return "Could not detect display adapter";
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct DISPLAY_DEVICE
    {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
        public int StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
    }

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern bool EnumDisplayDevices(
        string? lpDevice, uint iDevNum, ref DISPLAY_DEVICE lpDisplayDevice, uint dwFlags);

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    private sealed class MEMORYSTATUSEX
    {
        public uint dwLength = (uint)Marshal.SizeOf<MEMORYSTATUSEX>();
        public uint dwMemoryLoad;
        public ulong ullTotalPhys;
        public ulong ullAvailPhys;
        public ulong ullTotalPageFile;
        public ulong ullAvailPageFile;
        public ulong ullTotalVirtual;
        public ulong ullAvailVirtual;
        public ulong ullAvailExtendedVirtual;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GlobalMemoryStatusEx([In, Out] MEMORYSTATUSEX lpBuffer);

    private void MenuButton_Click(object sender, RoutedEventArgs e)
    {
        menuOpen = !menuOpen;
        UpdateSidebarNavigation();
        Sidebar.BeginAnimation(FrameworkElement.WidthProperty, null);
        MainContentHost.BeginAnimation(FrameworkElement.MarginProperty, null);
        double targetWidth = menuOpen ? 176 : 0;
        AnimateSidebar(targetWidth, 190);
        AnimateContentMargin(targetWidth, 190);
    }

    private string ShaderCache => Path.Combine(RuntimeInstaller.UserDataRoot, "cache-1.0.1-5806dd79");
    private string ShaderReceipt => Path.Combine(ShaderCache, "patrick-prepared.json");
    private string ShaderIdentity()
    {
        var game = new FileInfo(Path.Combine(selectedGameFolder, GameExecutableName));
        return game.FullName + "|" + game.Length + "|" + game.LastWriteTimeUtc.Ticks + "|" + settings.ConsoleProfile + "|" + settings.DisplayResolution;
    }
    private void RefreshShaderStatus()
    {
        // Navigating back to Settings or selecting a folder must not overwrite live progress.
        if (shaderPreparationActive) return;
        try
        {
            ShaderStatus.Text = File.Exists(ShaderReceipt) && File.ReadAllText(ShaderReceipt) == ShaderIdentity()
                ? "Shader preparation completed for the selected profile."
                : "Full preparation not verified.";
        }
        catch { ShaderStatus.Text = "Full preparation not verified."; }
    }

    private async void PreloadShaders_Click(object sender, RoutedEventArgs e)
    {
        if (RuntimeBusy) return;
        string? logPath = null;
        bool completed = false;
        string? error = null;
        shaderPreparationActive = true;
        Interlocked.Exchange(ref latestShaderOutput, null);
        ShaderProgress.Visibility = Visibility.Visible;
        ShaderProgressText.Visibility = Visibility.Visible;
        ShaderProgressText.Text = "Starting shader preparation...";
        ShaderStatus.Text = "Preparing shaders in the background. Keep Patrick open.";
        PreloadShadersButton.Content = "Preparing shaders...";
        ValidateGameFolder();

        // Read the latest compiler line at a limited rate rather than dispatching every line.
        var timer = new DispatcherTimer(DispatcherPriority.Background)
        { Interval = TimeSpan.FromMilliseconds(350) };
        timer.Tick += (_, _) =>
        {
            string? line = Volatile.Read(ref latestShaderOutput);
            if (line is null) return;
            line = System.Text.RegularExpressions.Regex.Replace(line, @"\x1b\[[0-9;]*m", "");
            ShaderProgressText.Text = line.Length > 360 ? line[..360] + "…" : line;
        };
        timer.Start();

        try
        {
            string identity = ShaderIdentity();
            if (File.Exists(ShaderReceipt)) File.Delete(ShaderReceipt);
            var logDirectory = Path.Combine(RuntimeInstaller.UserDataRoot, "ShaderLogs");
            Directory.CreateDirectory(logDirectory);
            logPath = Path.Combine(logDirectory,
                $"Patrick v{ReleaseUpdater.GetCurrentVersion()} - {DateTime.Now:yyyy-MM-dd HH-mm-ss-fff} log.txt");
            var info = new ProcessStartInfo("powershell.exe")
            { WorkingDirectory = RuntimeInstaller.RuntimeRoot };
            foreach (string arg in new[]
            {
                "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File",
                Path.Combine(RuntimeInstaller.RuntimeRoot, "Run-Patrick-Test16.ps1"),
                "-RuntimeRoot", RuntimeInstaller.RuntimeRoot,
                "-ReleaseUserDataRoot", RuntimeInstaller.UserDataRoot,
                "-GameExe", Path.Combine(selectedGameFolder, GameExecutableName),
                "-Console", settings.ConsoleProfile == "Series X" ? "series-x" : "series-s",
                "-Tuning", settings.DisplayResolution == "1280x720" ? "Performance" : "Release",
                "-PrepareShaders"
            }) info.ArgumentList.Add(arg);
            int code = await ShaderPreparationRunner.RunAsync(info, logPath,
                line => Interlocked.Exchange(ref latestShaderOutput, line));
            if (code != 0) throw new InvalidOperationException($"Shader preparation failed (exit code {code}).");
            Directory.CreateDirectory(ShaderCache);
            File.WriteAllText(ShaderReceipt, identity);
            completed = true;
        }
        catch (Exception ex) { error = ex.Message; }
        finally
        {
            timer.Stop();
            shaderPreparationActive = false;
            ShaderProgress.Visibility = Visibility.Collapsed;
            ShaderProgressText.Visibility = Visibility.Collapsed;
            PreloadShadersButton.Content = "Preload shaders";
            ValidateGameFolder();
        }

        if (completed)
        {
            ShaderStatus.ToolTip = logPath;
            // ValidateGameFolder refreshes the receipt against the currently selected profile.
        }
        else
        {
            ShaderStatus.Text = "Shader preparation failed. You can retry.";
            ShaderStatus.ToolTip = logPath;
            MessageBox.Show(error + (logPath is null ? "" : "\n\nDiagnostic log:\n" + logPath),
                "Shader preparation", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void GitHub_Click(object sender, RoutedEventArgs e)
    {
        try { Process.Start(new ProcessStartInfo("https://github.com/OrdinaryJew/Patrick-RDNA1") { UseShellExecute = true }); }
        catch (Exception ex) { MessageBox.Show(ex.Message, "Patrick", MessageBoxButton.OK, MessageBoxImage.Warning); }
    }

    private void HomeButton_Click(object sender, RoutedEventArgs e) => ShowPage(HomePage);
    private void GameButton_Click(object sender, RoutedEventArgs e) => ShowPage(GamePage);
    private void SaveManagerButton_Click(object sender, RoutedEventArgs e) => ShowPage(SaveManagerPage);
    private void ActivityButton_Click(object sender, RoutedEventArgs e) => ShowPage(ActivityPage);
    private void SettingsButton_Click(object sender, RoutedEventArgs e) => ShowPage(SettingsPage);
    private void UpdatesButton_Click(object sender, RoutedEventArgs e) => ShowPage(UpdatesPage);
    private void AboutButton_Click(object sender, RoutedEventArgs e) => ShowPage(AboutPage);

    private void ShowPage(UIElement page)
    {
        HomePage.Visibility = Visibility.Collapsed;
        SettingsPage.Visibility = Visibility.Collapsed;
        AboutPage.Visibility = Visibility.Collapsed;
        GamePage.Visibility = Visibility.Collapsed;
        SaveManagerPage.Visibility = Visibility.Collapsed;
        ActivityPage.Visibility = Visibility.Collapsed;
        UpdatesPage.Visibility = Visibility.Collapsed;
        page.Visibility = Visibility.Visible;
        if (page == SettingsPage) RefreshShaderStatus();
        CloseMenu();
    }

    private void CloseMenu()
    {
        menuOpen = false;
        UpdateSidebarNavigation();
        Sidebar.BeginAnimation(FrameworkElement.WidthProperty, null);
        MainContentHost.BeginAnimation(FrameworkElement.MarginProperty, null);
        AnimateSidebar(0, 180);
        AnimateContentMargin(0, 180);
    }

    private void UpdateSidebarNavigation()
    {
        if (!IsInitialized) return;
        SetNavLabel(HomeNavButton, "H", "HOME");
        SetNavLabel(SettingsNavButton, "S", "SETTINGS");
        SetNavLabel(SaveNavButton, "S", "SAVES");
        SetNavLabel(AboutNavButton, "A", "ABOUT");
    }

    private void SetNavLabel(Button button, string collapsedLabel, string expandedLabel)
    {
        button.Content = menuOpen ? expandedLabel : collapsedLabel;
        button.ToolTip = expandedLabel;
        button.HorizontalContentAlignment = menuOpen ? HorizontalAlignment.Left : HorizontalAlignment.Center;
        button.Padding = menuOpen ? new Thickness(14, 10, 8, 10) : new Thickness(0, 10, 0, 10);
        button.HorizontalAlignment = HorizontalAlignment.Stretch;
    }

    private void AnimateSidebar(double width, int durationMs)
    {
        var animation = new DoubleAnimation
        {
            To = width,
            Duration = TimeSpan.FromMilliseconds(durationMs),
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseInOut }
        };
        Sidebar.BeginAnimation(FrameworkElement.WidthProperty, animation);
    }

    private void AnimateContentMargin(double left, int durationMs)
    {
        var animation = new ThicknessAnimation
        {
            To = new Thickness(left, 0, 0, 0),
            Duration = TimeSpan.FromMilliseconds(durationMs),
            EasingFunction = new CubicEase { EasingMode = EasingMode.EaseInOut }
        };
        MainContentHost.BeginAnimation(FrameworkElement.MarginProperty, animation);
    }

    protected override void OnClosing(CancelEventArgs e)
    {
        if (shaderPreparationActive)
        {
            e.Cancel = true;
            MessageBox.Show("Shader preparation is still running in the background. Keep Patrick open until it finishes.",
                "Patrick", MessageBoxButton.OK, MessageBoxImage.Information);
        }
        base.OnClosing(e);
    }

    protected override void OnClosed(EventArgs e)
    {
        runtimeProcess?.Dispose();
        base.OnClosed(e);
    }
}
