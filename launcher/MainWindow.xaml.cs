using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Threading.Tasks;
using Microsoft.Win32;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace PatrickLauncher.Wpf;

public partial class MainWindow : Window
{
    private const string GameExecutableName = "game_scarlett_master.exe";
    private const string VodkaScriptName = "Launch-LARP-NoMesh.ps1";

    private string selectedGameFolder = string.Empty;
    private Process? runtimeProcess;
    private bool menuOpen;
    private bool loadingSettings;
    private readonly string settingsPath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
        "Patrick", "settings.json");

    private sealed class PatrickSettings
    {
        public string ConsoleProfile { get; set; } = "Series S";
        public string InternalResolution { get; set; } = "1664x936";
        public string DisplayResolution { get; set; } = "1920x1080";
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
        AutoDetectGameFolder();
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

        SetComboByTag(DisplayResolutionCombo, NormalizeResolutionTag(settings.DisplayResolution), "1920x1080");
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
            "1920x1080" => "1920x1080",
            "default" => "1920x1080",
            "native" => "1920x1080",
            "ultra quality" or "quality" or "balanced" or "performance" or "ultra performance" => "1664x936",
            _ => "1664x936"
        };
    }

    private static string GetNearestUpscalerPreset(string renderResolution, string outputResolution)
    {
        static double Width(string tag) => tag switch
        {
            "1280x720" => 1280,
            "1664x936" => 1664,
            "1920x1080" => 1920,
            _ => 1664
        };

        double ratio = Math.Min(1.0, Width(renderResolution) / Width(outputResolution));
        (string Name, double Scale)[] presets =
        {
            ("native", 1.0),
            ("ultra quality", 0.77),
            ("quality", 0.667),
            ("balanced", 0.58),
            ("performance", 0.5),
            ("ultra performance", 0.333)
        };
        string best = "native";
        double bestDifference = double.MaxValue;
        foreach (var preset in presets)
        {
            double difference = Math.Abs(ratio - preset.Scale);
            if (difference < bestDifference)
            {
                bestDifference = difference;
                best = preset.Name;
            }
        }
        return best;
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
        settings.DisplayResolution = (DisplayResolutionCombo.SelectedItem as ComboBoxItem)?.Tag?.ToString() ?? "1920x1080";
        settings.Borderless = BorderlessCheck.IsChecked == true;
        settings.AutoCheckUpdates = AutoUpdateCheck.IsChecked == true;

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
        var dialog = new OpenFolderDialog
        {
            Title = "Select the folder containing game_scarlett_master.exe",
            Multiselect = false
        };

        if (dialog.ShowDialog() == true)
        {
            selectedGameFolder = Path.GetFullPath(dialog.FolderName);
            GameFolderText.Text = selectedGameFolder;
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

        LaunchButton.IsEnabled = gameExists && runtimeExists;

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
            GameStatus.Text = "VODKA NOMESH RUNTIME NOT INSTALLED";
            GameStatus.Foreground = Brushes.OrangeRed;
        }
        else
        {
            GameStatus.Text = "GAME FILES DETECTED  |  VODKA NOMESH READY";
            GameStatus.Foreground = Brushes.LightGreen;
        }
    }

    private void LaunchButton_Click(object sender, RoutedEventArgs e)
    {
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
                "Vodka NoMesh runtime was not found.\n\nExpected location:\n" +
                Path.Combine(RuntimeInstaller.RuntimeRoot, VodkaScriptName),
                "Patrick Launcher", MessageBoxButton.OK, MessageBoxImage.Warning);
            ValidateGameFolder();
            return;
        }

        try
        {
            if (runtimeProcess is not null && !runtimeProcess.HasExited)
            {
                MessageBox.Show("Vodka NoMesh is already running.",
                    "Patrick Launcher", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }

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
            startInfo.ArgumentList.Add("-GameExe");
            startInfo.ArgumentList.Add(game);
            startInfo.ArgumentList.Add("-Console");
            startInfo.ArgumentList.Add(settings.ConsoleProfile == "Series X" ? "series-x" : "series-s");
            startInfo.ArgumentList.Add("-Resolution");
            startInfo.ArgumentList.Add(settings.DisplayResolution);
            startInfo.ArgumentList.Add("-DisplayMode");
            startInfo.ArgumentList.Add(settings.Borderless ? "borderless" : "windowed");
            startInfo.Environment["LARP_DATA_DIR"] = RuntimeInstaller.DataRoot;
            startInfo.Environment["LARP_CACHE_DIR"] = RuntimeInstaller.CacheRoot;
            startInfo.Environment["LARP_UPSCALER_SCALE"] = GetNearestUpscalerPreset(
                settings.InternalResolution, settings.DisplayResolution);

            runtimeProcess = Process.Start(startInfo)
                ?? throw new InvalidOperationException("Windows could not start Vodka NoMesh.");

            LaunchButton.IsEnabled = false;
            LaunchButton.Content = "VODKA STARTING";
            GameStatus.Text = "STARTING VODKA NOMESH...";
            GameStatus.Foreground = Brushes.LightGreen;

            runtimeProcess.EnableRaisingEvents = true;
            runtimeProcess.Exited += (_, _) => Dispatcher.Invoke(() =>
            {
                LaunchButton.Content = "â–¶    LAUNCH GAME";
                ValidateGameFolder();
            });
        }
        catch (Exception ex)
        {
            MessageBox.Show("Patrick could not start Vodka NoMesh.\n\n" + ex.Message,
                "Patrick Launch Error", MessageBoxButton.OK, MessageBoxImage.Error);
            LaunchButton.Content = "â–¶    LAUNCH GAME";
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
                UpdateStatusText.Text = "Downloading update...";
                CheckUpdatesButton.IsEnabled = false;
                await ReleaseUpdater.DownloadAndInstallAsync(release, Environment.ProcessId);
                Application.Current.Shutdown();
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

    protected override void OnClosed(EventArgs e)
    {
        runtimeProcess?.Dispose();
        base.OnClosed(e);
    }
}
