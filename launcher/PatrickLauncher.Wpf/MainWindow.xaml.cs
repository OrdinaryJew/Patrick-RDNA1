using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using Microsoft.Win32;

namespace PatrickLauncher.Wpf;

public partial class MainWindow : Window
{
    private const string GameExecutableName = "game_scarlett_master.exe";
    private const string EngineExecutableName = "victory.exe";
    private const string EngineResourceName = "PatrickLauncher.Resources.victory.exe";

    private string selectedGameFolder = string.Empty;
    private Process? engineProcess;
    private bool menuOpen;

    public MainWindow()
    {
        InitializeComponent();

        AutoDetectGameFolder();
        ValidateGameFolder();
    }

    private static string EngineDestination(string gameFolder)
    {
        return Path.Combine(gameFolder, "Patrick", EngineExecutableName);
    }

    private string FindEngine()
    {
        if (string.IsNullOrWhiteSpace(selectedGameFolder))
            return string.Empty;

        string installedEngine = EngineDestination(selectedGameFolder);
        return File.Exists(installedEngine) ? installedEngine : string.Empty;
    }

    private void BrowseFolder_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new OpenFolderDialog
        {
            Title = "Select the folder containing game_scarlett_master.exe",
            Multiselect = false
        };

        if (dialog.ShowDialog() == true)
            SetGameFolder(dialog.FolderName);
    }

    private void SetGameFolder(string folder)
    {
        selectedGameFolder = Path.GetFullPath(folder.Trim());
        GameFolderText.Text = selectedGameFolder;

        // Attempt installation every time a folder is selected. This is
        // deliberately idempotent: an existing installed engine is kept.
        bool engineReady = InstallEngineIfNeeded(selectedGameFolder);
        ValidateGameFolder();

        if (!engineReady && File.Exists(Path.Combine(selectedGameFolder, GameExecutableName)))
        {
            GameStatus.Text = "GAME FOUND - VICTORY ENGINE INSTALLATION NEEDED";
            GameStatus.Foreground = Brushes.Orange;
        }
    }

    private void AutoDetectGameFolder()
    {
        // Primary expected arrangement: Patrick.exe is placed directly in
        // the GTA VI game folder. Also check parent folders for convenience.
        DirectoryInfo? directory = new DirectoryInfo(AppContext.BaseDirectory);

        while (directory is not null)
        {
            string candidateGame = Path.Combine(directory.FullName, GameExecutableName);

            if (File.Exists(candidateGame))
            {
                SetGameFolder(directory.FullName);
                return;
            }

            directory = directory.Parent;
        }

        selectedGameFolder = string.Empty;
        GameFolderText.Text = "No game folder selected";
    }

    private bool InstallEngineIfNeeded(string gameFolder)
    {
        string destination = EngineDestination(gameFolder);

        // If the engine is already installed, do not overwrite it on every launch.
        if (File.Exists(destination))
            return true;

        try
        {
            using Stream? embedded = Assembly.GetExecutingAssembly()
                .GetManifestResourceStream(EngineResourceName);

            if (embedded is null)
            {
                GameStatus.Text = "VICTORY ENGINE IS NOT EMBEDDED";
                GameStatus.Foreground = Brushes.OrangeRed;

                MessageBox.Show(
                    "This Patrick build does not contain the embedded Victory engine.\n\n" +
                    "The release build must include Resources\\victory.exe before publishing.",
                    "Patrick Installation",
                    MessageBoxButton.OK,
                    MessageBoxImage.Error);

                return false;
            }

            string patrickFolder = Path.GetDirectoryName(destination)!;
            Directory.CreateDirectory(patrickFolder);

            // Write to a temporary file first so an interrupted extraction
            // cannot leave a partially written victory.exe behind.
            string temporaryFile = destination + ".extracting";

            try
            {
                using (var output = new FileStream(
                    temporaryFile,
                    FileMode.Create,
                    FileAccess.Write,
                    FileShare.None))
                {
                    embedded.CopyTo(output);
                    output.Flush(flushToDisk: true);
                }

                var extractedInfo = new FileInfo(temporaryFile);
                if (extractedInfo.Length == 0)
                    throw new InvalidDataException("The embedded Victory executable was empty.");

                if (File.Exists(destination))
                    File.Delete(destination);

                File.Move(temporaryFile, destination);
            }
            finally
            {
                if (File.Exists(temporaryFile))
                    File.Delete(temporaryFile);
            }

            return File.Exists(destination) && new FileInfo(destination).Length > 0;
        }
        catch (Exception ex)
        {
            GameStatus.Text = "ENGINE INSTALLATION FAILED";
            GameStatus.Foreground = Brushes.OrangeRed;

            MessageBox.Show(
                "Patrick found the game, but could not extract the embedded Victory engine.\n\n" +
                ex.Message,
                "Patrick Installation",
                MessageBoxButton.OK,
                MessageBoxImage.Error);

            return false;
        }
    }

    private void ValidateGameFolder()
    {
        bool folderSelected = !string.IsNullOrWhiteSpace(selectedGameFolder)
                              && Directory.Exists(selectedGameFolder);

        bool gameExists = folderSelected &&
                          File.Exists(Path.Combine(selectedGameFolder, GameExecutableName));

        bool engineExists = folderSelected && !string.IsNullOrWhiteSpace(FindEngine());

        LaunchButton.IsEnabled = gameExists && engineExists;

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
        else if (!engineExists)
        {
            GameStatus.Text = "GAME FOUND - VICTORY ENGINE NOT FOUND";
            GameStatus.Foreground = Brushes.OrangeRed;
        }
        else
        {
            GameStatus.Text = "GAME FILES DETECTED  |  ENGINE READY";
            GameStatus.Foreground = Brushes.LightGreen;
        }
    }

    private void LaunchButton_Click(object sender, RoutedEventArgs e)
    {
        string engine = FindEngine();
        string game = string.IsNullOrWhiteSpace(selectedGameFolder)
            ? string.Empty
            : Path.Combine(selectedGameFolder, GameExecutableName);

        if (string.IsNullOrWhiteSpace(engine) || !File.Exists(engine) || !File.Exists(game))
        {
            MessageBox.Show(
                "Patrick cannot find both required files.\n\n" +
                $"Game: {game}\nVictory: {engine}\n\n" +
                "Select the folder containing game_scarlett_master.exe.",
                "Patrick Launcher",
                MessageBoxButton.OK,
                MessageBoxImage.Warning);

            ValidateGameFolder();
            return;
        }

        try
        {
            if (engineProcess is not null && !engineProcess.HasExited)
            {
                MessageBox.Show("The Victory engine is already running.",
                    "Patrick Launcher", MessageBoxButton.OK, MessageBoxImage.Information);
                return;
            }

            var startInfo = new ProcessStartInfo
            {
                FileName = engine,
                WorkingDirectory = Path.GetDirectoryName(engine)!,
                UseShellExecute = false
            };

            // Equivalent to:
            // victory.exe run "<game path>" --execute --console series-s
            startInfo.ArgumentList.Add("run");
            startInfo.ArgumentList.Add(game);
            startInfo.ArgumentList.Add("--execute");
            startInfo.ArgumentList.Add("--console");
            startInfo.ArgumentList.Add("series-s");

            engineProcess = Process.Start(startInfo)
                ?? throw new InvalidOperationException("Windows could not start victory.exe.");

            LaunchButton.IsEnabled = false;
            LaunchButton.Content = "ENGINE RUNNING";
            GameStatus.Text = "STARTING VICTORY ENGINE...";
            GameStatus.Foreground = Brushes.LightGreen;

            engineProcess.EnableRaisingEvents = true;
            engineProcess.Exited += (_, _) =>
            {
                Dispatcher.Invoke(() =>
                {
                    LaunchButton.Content = "▶    LAUNCH GAME";
                    ValidateGameFolder();
                });
            };
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "Patrick could not start Victory.\n\n" + ex.Message,
                "Patrick Launch Error",
                MessageBoxButton.OK,
                MessageBoxImage.Error);

            LaunchButton.Content = "▶    LAUNCH GAME";
            ValidateGameFolder();
        }
    }

    private void MenuButton_Click(object sender, RoutedEventArgs e)
    {
        menuOpen = !menuOpen;
        AnimateSidebar(menuOpen ? 250 : 0, 220);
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
    }

    private void CloseMenu()
    {
        menuOpen = false;
        AnimateSidebar(0, 180);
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

    protected override void OnClosed(EventArgs e)
    {
        // Do not kill the game/engine when the launcher window closes.
        engineProcess?.Dispose();
        base.OnClosed(e);
    }
}
