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
    private static string Worker => Path.Combine(RuntimeInstaller.RuntimeRoot, "launcher", "Session.ps1");

    private string selectedGameFolder = string.Empty;
    private bool running;
    private string? lastPreparation;
    private bool shaderPreparationActive;
    private bool updateInstalling;
    private string? latestShaderOutput;
    private bool RuntimeBusy => shaderPreparationActive || updateInstalling ||
        running;
    private bool menuOpen;
    private bool loadingSettings = true;
    private readonly string settingsPath = Path.Combine(RuntimeInstaller.UserDataRoot, "settings.json");

    private sealed class PatrickSettings
    {
        public string ConsoleProfile { get; set; } = "rdna1";
        public bool Diagnostics { get; set; }
        public bool Benchmark { get; set; } = false;
        public string GameFolder { get; set; } = "";
        public string DisplayResolution { get; set; } = "Native";
        public bool Borderless { get; set; } = true;
        public bool AutoCheckUpdates { get; set; } = true;
    }

    private PatrickSettings settings = new();

    public MainWindow(bool verify = false)
    {
        InitializeComponent();
        menuOpen = false;
        Sidebar.BeginAnimation(FrameworkElement.WidthProperty, null);
        MainContentHost.BeginAnimation(FrameworkElement.MarginProperty, null);
        Sidebar.Width = 0;
        MainContentHost.Margin = new Thickness(0, 0, 0, 0);
        UpdateSidebarNavigation();
        if (verify) { VerifyControls(); return; }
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

    private void LoadSettings()
    {
        try
        {
            // Read the previous launcher's preferences once. Only the versioned
            // folder receives writes, including when the user changes profiles.
            string source = settingsPath;
            if (!File.Exists(source))
                source = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData),
                    "Patrick", "settings.json");
            if (Path.IsPathFullyQualified(source) && File.Exists(source) &&
                (File.GetAttributes(Path.GetDirectoryName(source)!) & FileAttributes.ReparsePoint) == 0 &&
                (File.GetAttributes(source) & FileAttributes.ReparsePoint) == 0)
            {
                string json = File.ReadAllText(source);
                settings = JsonSerializer.Deserialize<PatrickSettings>(json) ?? new PatrickSettings();
                if (source != settingsPath)
                {
                    try { WriteSettings(json, overwrite: false); }
                    catch (IOException) { /* Keep the loaded preferences for this session. */ }
                    catch (UnauthorizedAccessException) { /* A later user edit will report any write failure. */ }
                }
            }
        }
        catch
        {
            settings = new PatrickSettings();
        }

        loadingSettings = true;
        // Existing 1.0.1 Series S installs used a tuned RDNA1 profile.
        string profile = settings.ConsoleProfile?.Trim().ToLowerInvariant() switch {
            "series x" or "series-x" or "stock_x" => "stock_x",
            "stock_s" => "stock_s",
            _ => "rdna1"
        };
        string scale = settings.DisplayResolution is "Quality" or "1280x720" ? "Quality" : "Native";
        SetComboByTag(ProfileCombo, profile, "rdna1");
        SetComboByTag(DisplayResolutionCombo, scale, "Native");
        settings.ConsoleProfile = profile;
        settings.DisplayResolution = scale;
        BenchmarkCheck.IsChecked = settings.Benchmark;
        GeometryCheck.IsChecked = settings.Diagnostics;
        BorderlessCheck.IsChecked = settings.Borderless;
        loadingSettings = false;
        RefreshShaderStatus();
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

    private void WriteSettings(string json, bool overwrite)
    {
        string temporary = settingsPath + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            File.WriteAllText(temporary, json);
            File.Move(temporary, settingsPath, overwrite);
        }
        finally { File.Delete(temporary); }
    }

    private void SaveSettingsFromControls()
    {
        if (loadingSettings || !IsInitialized)
            return;

        settings.ConsoleProfile = ProfileCombo.SelectedValue as string ?? "rdna1";
        settings.DisplayResolution = (DisplayResolutionCombo.SelectedItem as ComboBoxItem)?.Tag?.ToString() ?? "Native";
        settings.Borderless = BorderlessCheck.IsChecked == true;
        settings.AutoCheckUpdates = AutoUpdateCheck.IsChecked == true;
        settings.Benchmark = BenchmarkCheck.IsChecked == true;
        settings.Diagnostics = GeometryCheck.IsChecked == true;
        settings.GameFolder = selectedGameFolder;
        lastPreparation = null;
        RefreshShaderStatus();

        try
        {
            WriteSettings(JsonSerializer.Serialize(settings, new JsonSerializerOptions { WriteIndented = true }),
                overwrite: true);
        }
        catch (Exception ex)
        {
            MessageBox.Show("Patrick could not save these preferences.\n\n" + ex.Message,
                "Settings", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    private void BrowseFolder_Click(object sender, RoutedEventArgs e)
    {
        if (RuntimeBusy)
        {
            MessageBox.Show("Finish the current session before changing the game folder.");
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
        bool folder = Directory.Exists(selectedGameFolder);
        bool valid = folder && File.Exists(Path.Combine(selectedGameFolder, GameExecutableName))
            && File.Exists(Path.Combine(selectedGameFolder, "MicrosoftGame.config"));
        PreloadShadersButton.IsEnabled = LaunchButton.IsEnabled = valid && File.Exists(Worker) && !RuntimeBusy;
        ProfileCombo.IsEnabled = DisplayResolutionCombo.IsEnabled = BorderlessCheck.IsEnabled =
            BenchmarkCheck.IsEnabled = !RuntimeBusy;
        GeometryCheck.IsHitTestVisible = GeometryCheck.Focusable = !RuntimeBusy;
        GameStatus.Foreground = valid ? Brushes.LightGreen : Brushes.Plum;
        GameStatus.Text = RuntimeBusy ? "PREPARING PATRICK..." : !folder ? "SELECT YOUR GAME FOLDER"
            : !valid ? "GAME EXECUTABLE OR MICROSOFTGAME.CONFIG MISSING"
            : !File.Exists(Worker) ? "PATRICK RUNTIME MISSING" : "PATRICK 1.0.3 TEST 1 READY";
        RefreshShaderStatus();
    }

    private void RefreshShaderStatus()
    {
        if (RuntimeBusy) return;
        ProfileHint.Text = settings.ConsoleProfile switch {
            "stock_x" => "Series X uses the most graphics memory. It may exceed an 8 GB card's budget.",
            "stock_s" => "Series S uses the console's standard graphics, traffic and crowd settings.",
            _ => "Recommended for 8 GB RDNA1 cards. Reduces crowd density, traffic and distant detail."
        };
        ShaderStatus.Text = lastPreparation ?? "Patrick checks the selected profile before every launch. A missing or changed cache opens a temporary game menu to prepare known pipelines.";
    }

    private ProcessStartInfo SessionInfo(bool preload)
    {
        var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "WindowsPowerShell", "v1.0", "powershell.exe"))
        { WorkingDirectory = RuntimeInstaller.RuntimeRoot, UseShellExecute = false, CreateNoWindow = true };
        foreach (string arg in new[] {
            "-NoLogo", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", Worker,
            "-GameExe", Path.Combine(selectedGameFolder, GameExecutableName),
            "-Action", preload ? "Preload" : "Play", "-Preset", settings.ConsoleProfile,
            "-Scale", settings.DisplayResolution, "-Display", settings.Borderless ? "borderless" : "windowed",
            "-Capture", preload || !settings.Benchmark ? "Off" : settings.Diagnostics ? "Diagnostic" : "Clean"
        }) info.ArgumentList.Add(arg);
        return info;
    }

    private void VerifyControls()
    {
        // Exercise the actual WPF selectors and process arguments without opening
        // a title, loading user preferences, running updates or saving settings.
        foreach (string profile in new[] { "rdna1", "stock_s", "stock_x" })
        foreach (string scale in new[] { "Native", "Quality" })
        {
            ProfileCombo.SelectedValue = profile;
            DisplayResolutionCombo.SelectedValue = scale;
            if ((string)ProfileCombo.SelectedValue != profile || (string)DisplayResolutionCombo.SelectedValue != scale)
                throw new InvalidDataException("A graphics profile is unavailable.");
            settings.ConsoleProfile = profile;
            settings.DisplayResolution = scale;
            settings.Benchmark = true;
            foreach (bool preload in new[] { true, false })
            {
                var args = SessionInfo(preload).ArgumentList;
                if (!args.Contains(profile) || !args.Contains(scale) || !args.Contains(preload ? "Preload" : "Play")
                    || !args.Contains(preload ? "Off" : "Clean") || !File.Exists(Worker))
                    throw new InvalidDataException("Invalid graphics worker arguments.");
            }
        }
    }

    private async void LaunchButton_Click(object sender, RoutedEventArgs e) => await StartSessionAsync(false);
    private async void PreloadShaders_Click(object sender, RoutedEventArgs e) => await StartSessionAsync(true);

    private async Task StartSessionAsync(bool preload)
    {
        if (RuntimeBusy) return;
        string? issue = null, cache = null;
        var dir = Path.Combine(RuntimeInstaller.UserDataRoot, "Logs");
        string log = Path.Combine(dir, $"Patrick v1.0.3 T1 - {DateTime.Now:yyyy-MM-dd HH-mm-ss-fff} log.txt");
        running = true;
        shaderPreparationActive = true;
        lastPreparation = latestShaderOutput = null;
        ValidateGameFolder();
        ShaderProgress.Visibility = ShaderProgressText.Visibility = Visibility.Visible;
        ShaderProgressText.Text = ShaderStatus.Text = GameStatus.Text = "Checking graphics libraries and pipeline cache...";
        LaunchButton.Content = "CHECKING CACHE";
        PreloadShadersButton.Content = "Checking cache...";
        var timer = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromMilliseconds(300) };
        timer.Tick += (_, _) => {
            string? line = Volatile.Read(ref latestShaderOutput);
            if (!string.IsNullOrWhiteSpace(line) && !line.StartsWith("PATRICK_"))
                ShaderProgressText.Text = GameStatus.Text = line.Length > 145 ? line[..145] + "…" : line;
        };
        timer.Start();
        try
        {
            Directory.CreateDirectory(dir);
            int exit = await ShaderPreparationRunner.RunAsync(SessionInfo(preload), log, line => {
                if (line.StartsWith("PATRICK_CACHE=")) cache = line[14..];
                if (line.StartsWith("PATRICK_ERROR=")) issue = line[14..];
                if (line.StartsWith("PATRICK_PLAY=")) Dispatcher.BeginInvoke(new Action(() => {
                    if (!running) return;
                    shaderPreparationActive = false;
                    LaunchButton.Content = "GAME RUNNING";
                    GameStatus.Text = "PATRICK IS RUNNING";
                    ShaderStatus.Text = "Known pipelines load at the menu and during world loading.";
                    ShaderProgress.Visibility = ShaderProgressText.Visibility = Visibility.Collapsed;
                }));
                Interlocked.Exchange(ref latestShaderOutput, line);
            });
            if (exit != 0) throw new InvalidOperationException(issue ?? $"Patrick stopped with code {exit}.");
            lastPreparation = cache switch {
                "Ready" => "Cache verified. Patrick skipped generation.",
                "Observed" => "Known pipelines prepared and saved. New scenes may add pipelines.",
                "Incomplete" => "The queue finished, but the cache could not be verified on disk. Patrick will check again.",
                _ => throw new InvalidDataException("Patrick did not report a cache result.")
            };
        }
        catch (Exception ex)
        {
            lastPreparation = "Patrick could not finish this session. Check the session log.";
            MessageBox.Show(ex.Message + "\n\nLog file\n" + log, "Patrick", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
        finally
        {
            timer.Stop();
            running = shaderPreparationActive = false;
            LaunchButton.Content = "▶    LAUNCH GAME";
            PreloadShadersButton.Content = "Preload shaders and pipelines";
            ShaderProgress.Visibility = ShaderProgressText.Visibility = Visibility.Collapsed;
            ShaderStatus.ToolTip = log;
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
        if (running)
        {
            e.Cancel = true;
            MessageBox.Show(shaderPreparationActive ? "Keep Patrick open until preparation finishes." : "Exit the game first so Patrick can finish saving your session.",
                "Patrick", MessageBoxButton.OK, MessageBoxImage.Information);
        }
        base.OnClosing(e);
    }

}
