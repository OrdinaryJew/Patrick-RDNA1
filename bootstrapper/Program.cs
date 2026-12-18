using System.Diagnostics;
using System.IO.Compression;
using System.Text.Json;
using System.Windows.Forms;

namespace PatrickBootstrapper;

internal static class Program
{
    private const string RuntimeResourceName = "PatrickBootstrapper.VodkaNoMesh.zip";
    private const string RuntimeFolderName = "VodkaNoMesh";
    private const string VersionMarker = ".patrick-runtime-version";
    private const string ManifestResourceName = "PatrickBootstrapper.RuntimeManifest.json";
    private const string VersionResourceName = "PatrickBootstrapper.RuntimeVersion.txt";
    private static readonly string[] PreservedDirectories = ["cache", "data", "logs"];
    private const string PreservedConfig = "vodka-nomesh-config.json";

    [STAThread]
    private static int Main()
    {
        ApplicationConfiguration.Initialize();
        string appRoot = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Patrick");
        string runtimeRoot = Path.Combine(appRoot, "Runtimes", RuntimeFolderName);
        using var window = new LauncherWindow(appRoot, runtimeRoot);
        Application.Run(window);
        return 0;
    }

    private sealed record RuntimeFile(string Path, long Length);

    // Fast path: compare a tiny build marker and file metadata only. The embedded ZIP
    // is not opened, copied, decompressed, or hashed on ordinary launches.
    private static async Task EnsureEmbeddedRuntimeAsync(string runtimeRoot, Action<string> status)
    {
        string buildVersion = await ReadEmbeddedTextAsync(VersionResourceName);
        string manifestJson = await ReadEmbeddedTextAsync(ManifestResourceName);
        RuntimeFile[] manifest = JsonSerializer.Deserialize<RuntimeFile[]>(manifestJson)
            ?? throw new InvalidDataException("The embedded runtime manifest is invalid.");
        string markerPath = Path.Combine(runtimeRoot, VersionMarker);

        if (File.Exists(markerPath))
        {
            string installedVersion = (await File.ReadAllTextAsync(markerPath)).Trim();
            if (string.Equals(installedVersion, buildVersion.Trim(), StringComparison.Ordinal) &&
                await InstalledFilesMatchAsync(runtimeRoot, manifest))
                return;
        }

        status("Preparing Patrick files for first use…");
        await ExtractAndInstallAsync(runtimeRoot, manifest, buildVersion.Trim());
    }

    private static async Task<string> ReadEmbeddedTextAsync(string resourceName)
    {
        await using Stream stream = typeof(Program).Assembly.GetManifestResourceStream(resourceName)
            ?? throw new InvalidOperationException($"A required embedded resource is missing: {resourceName}");
        using var reader = new StreamReader(stream);
        return await reader.ReadToEndAsync();
    }

    private static Task<bool> InstalledFilesMatchAsync(string runtimeRoot, RuntimeFile[] manifest)
    {
        // Metadata-only checks are intentionally used instead of hashing hundreds of MB.
        foreach (RuntimeFile item in manifest)
        {
            string path = Path.Combine(runtimeRoot, item.Path.Replace('/', Path.DirectorySeparatorChar));
            try
            {
                var info = new FileInfo(path);
                if (!info.Exists || info.Length != item.Length)
                    return Task.FromResult(false);
            }
            catch { return Task.FromResult(false); }
        }
        return Task.FromResult(true);
    }

    private static async Task ExtractAndInstallAsync(string runtimeRoot, RuntimeFile[] manifest, string buildVersion)
    {
        await using Stream resource = typeof(Program).Assembly.GetManifestResourceStream(RuntimeResourceName)
            ?? throw new InvalidOperationException("The embedded runtime archive is missing. Rebuild Patrick.exe.");

        string stage = Path.Combine(Path.GetTempPath(), "Patrick-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(stage);
        try
        {
            using (var archive = new ZipArchive(resource, ZipArchiveMode.Read, leaveOpen: false))
            {
                foreach (ZipArchiveEntry entry in archive.Entries)
                {
                    if (string.IsNullOrEmpty(entry.Name)) continue;
                    string relative = entry.FullName.Replace('/', Path.DirectorySeparatorChar);
                    string target = Path.GetFullPath(Path.Combine(stage, relative));
                    string stagePrefix = Path.GetFullPath(stage) + Path.DirectorySeparatorChar;
                    if (!target.StartsWith(stagePrefix, StringComparison.OrdinalIgnoreCase))
                        throw new InvalidDataException("The embedded archive contains an invalid file path.");

                    Directory.CreateDirectory(Path.GetDirectoryName(target)!);
                    await using Stream input = entry.Open();
                    await using var output = new FileStream(target, FileMode.CreateNew, FileAccess.Write, FileShare.None, 131072, useAsync: true);
                    await input.CopyToAsync(output);
                }
            }

            if (!await InstalledFilesMatchAsync(stage, manifest))
                throw new InvalidDataException("The extracted runtime is incomplete or damaged.");

            Directory.CreateDirectory(runtimeRoot);
            CopyRuntimePreservingUserFiles(stage, runtimeRoot);

            if (!await InstalledFilesMatchAsync(runtimeRoot, manifest))
                throw new IOException("Patrick could not verify all installed files.");

            string markerPath = Path.Combine(runtimeRoot, VersionMarker);
            string markerTemp = markerPath + ".tmp";
            await File.WriteAllTextAsync(markerTemp, buildVersion);
            File.Move(markerTemp, markerPath, overwrite: true);
        }
        finally
        {
            try { Directory.Delete(stage, recursive: true); } catch { }
        }
    }

    private static void CopyRuntimePreservingUserFiles(string source, string destination)
    {
        foreach (string dir in Directory.EnumerateDirectories(source, "*", SearchOption.AllDirectories))
        {
            string relative = Path.GetRelativePath(source, dir);
            if (!IsPreservedPath(relative)) Directory.CreateDirectory(Path.Combine(destination, relative));
        }
        foreach (string file in Directory.EnumerateFiles(source, "*", SearchOption.AllDirectories))
        {
            string relative = Path.GetRelativePath(source, file);
            if (IsPreservedPath(relative) || string.Equals(Path.GetFileName(file), PreservedConfig, StringComparison.OrdinalIgnoreCase)) continue;
            string target = Path.Combine(destination, relative);
            Directory.CreateDirectory(Path.GetDirectoryName(target)!);
            File.Copy(file, target, overwrite: true);
        }
    }

    private static bool IsPreservedPath(string relative)
    {
        string[] parts = relative.Split(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar);
        return parts.Any(part => PreservedDirectories.Contains(part, StringComparer.OrdinalIgnoreCase));
    }

    private sealed class LauncherSettings
    {
        public string GameExe { get; set; } = "";
        public string Console { get; set; } = "series-s";
        public string ShadowMode { get; set; } = "0";
        public string StreamBudget { get; set; } = "";
        public string Resolution { get; set; } = "";
        public string DisplayMode { get; set; } = "";
    }

    private sealed class LauncherWindow : Form
    {
        private readonly string appRoot;
        private readonly string runtimeRoot;
        private readonly string settingsPath;
        private readonly TextBox gamePath = new();
        private readonly ComboBox console = new();
        private readonly ComboBox shadows = new();
        private readonly TextBox streamBudget = new();
        private readonly TextBox resolution = new();
        private readonly ComboBox displayMode = new();
        private readonly Button play = new();
        private readonly Label status = new();
        private readonly ProgressBar progress = new();
        private LauncherSettings settings = new();
        private bool runtimeReady;

        public LauncherWindow(string appRoot, string runtimeRoot)
        {
            this.appRoot = appRoot;
            this.runtimeRoot = runtimeRoot;
            settingsPath = Path.Combine(appRoot, "launcher-settings.json");
            Text = "Patrick";
            StartPosition = FormStartPosition.CenterScreen;
            MinimumSize = new System.Drawing.Size(720, 590);
            Size = new System.Drawing.Size(780, 650);
            BackColor = System.Drawing.Color.FromArgb(16, 19, 26);
            ForeColor = System.Drawing.Color.FromArgb(235, 239, 246);
            Font = new System.Drawing.Font("Segoe UI", 10F);
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            BuildInterface();
            LoadSettings();
            Shown += async (_, _) => await PrepareRuntimeAsync();
        }

        private void BuildInterface()
        {
            var root = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 5, Padding = new Padding(28, 22, 28, 22), BackColor = BackColor };
            root.RowStyles.Add(new RowStyle(SizeType.Absolute, 94));
            root.RowStyles.Add(new RowStyle(SizeType.Absolute, 108));
            root.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
            root.RowStyles.Add(new RowStyle(SizeType.Absolute, 66));
            root.RowStyles.Add(new RowStyle(SizeType.Absolute, 52));
            Controls.Add(root);

            var header = new Panel { Dock = DockStyle.Fill };
            var brand = new Label { Text = "PATRICK", Font = new System.Drawing.Font("Segoe UI Semibold", 27F, System.Drawing.FontStyle.Bold), ForeColor = System.Drawing.Color.White, AutoSize = true, Location = new System.Drawing.Point(0, 0) };
            var subtitle = new Label { Text = "GAME LAUNCHER", Font = new System.Drawing.Font("Segoe UI", 9F), ForeColor = System.Drawing.Color.FromArgb(143, 157, 180), AutoSize = true, Location = new System.Drawing.Point(3, 53) };
            header.Controls.Add(brand); header.Controls.Add(subtitle); root.Controls.Add(header, 0, 0);

            var gamePanel = Section("GAME LOCATION");
            gamePath.Dock = DockStyle.Fill; StyleTextBox(gamePath); gamePath.PlaceholderText = "Select your game_scarlett_master.exe";
            var browse = MakeButton("Browse…", false); browse.Width = 112; browse.Dock = DockStyle.Right; browse.Click += (_, _) => BrowseGame();
            var gameRow = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 1, BackColor = gamePanel.BackColor, Padding = new Padding(0, 8, 0, 0) };
            gameRow.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100)); gameRow.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 124));
            gameRow.Controls.Add(gamePath, 0, 0); gameRow.Controls.Add(browse, 1, 0);
            gamePanel.Controls.Add(gameRow); root.Controls.Add(gamePanel, 0, 1);

            var settingsPanel = Section("LAUNCH SETTINGS");
            var grid = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 3, Padding = new Padding(0, 10, 0, 0), BackColor = settingsPanel.BackColor };
            grid.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50)); grid.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50));
            for (int i = 0; i < 3; i++) grid.RowStyles.Add(new RowStyle(SizeType.Percent, 33.33F));
            console.Items.AddRange(new object[] { "Series S", "Series X" }); StyleCombo(console);
            shadows.Items.AddRange(new object[] { "Full shadows (recommended)", "Distant shadows reduced", "No shadow meshes (fastest)" }); StyleCombo(shadows);
            StyleTextBox(streamBudget); streamBudget.PlaceholderText = "Auto";
            StyleTextBox(resolution); resolution.PlaceholderText = "Default";
            displayMode.Items.AddRange(new object[] { "Default", "Borderless", "Windowed" }); StyleCombo(displayMode);
            AddSetting(grid, "Console profile", console, 0, 0);
            AddSetting(grid, "Shadow preset", shadows, 1, 0);
            AddSetting(grid, "VRAM stream budget (MB)", streamBudget, 0, 1);
            AddSetting(grid, "Resolution (optional)", resolution, 1, 1);
            AddSetting(grid, "Display mode", displayMode, 0, 2);
            var note = new Label { Text = "Settings are saved locally on this PC.", ForeColor = System.Drawing.Color.FromArgb(130, 145, 166), Dock = DockStyle.Fill, TextAlign = System.Drawing.ContentAlignment.MiddleLeft, Font = new System.Drawing.Font("Segoe UI", 8.5F) };
            grid.Controls.Add(note, 1, 2);
            settingsPanel.Controls.Add(grid); root.Controls.Add(settingsPanel, 0, 2);

            var actionPanel = new Panel { Dock = DockStyle.Fill, Padding = new Padding(0, 8, 0, 0) };
            play.Text = "PLAY"; play.Dock = DockStyle.Right; play.Width = 190; play.Height = 48; play.FlatStyle = FlatStyle.Flat; play.FlatAppearance.BorderSize = 0; play.BackColor = System.Drawing.Color.FromArgb(94, 125, 255); play.ForeColor = System.Drawing.Color.White; play.Font = new System.Drawing.Font("Segoe UI Semibold", 11F, System.Drawing.FontStyle.Bold); play.Enabled = false; play.Click += async (_, _) => await PlayAsync();
            var openFolder = MakeButton("Open Patrick folder", false); openFolder.Dock = DockStyle.Left; openFolder.Width = 170; openFolder.Click += (_, _) => OpenRuntimeFolder();
            actionPanel.Controls.Add(play); actionPanel.Controls.Add(openFolder); root.Controls.Add(actionPanel, 0, 3);

            var footer = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2, BackColor = BackColor };
            footer.RowStyles.Add(new RowStyle(SizeType.Absolute, 25)); footer.RowStyles.Add(new RowStyle(SizeType.Absolute, 16));
            status.Text = "Preparing Patrick…"; status.Dock = DockStyle.Fill; status.ForeColor = System.Drawing.Color.FromArgb(164, 177, 198); status.Font = new System.Drawing.Font("Segoe UI", 8.5F); status.TextAlign = System.Drawing.ContentAlignment.MiddleLeft;
            progress.Dock = DockStyle.Fill; progress.Height = 5; progress.Style = ProgressBarStyle.Marquee; progress.MarqueeAnimationSpeed = 24;
            footer.Controls.Add(status, 0, 0); footer.Controls.Add(progress, 0, 1); root.Controls.Add(footer, 0, 4);
        }

        private Panel Section(string heading)
        {
            var panel = new Panel { Dock = DockStyle.Fill, BackColor = System.Drawing.Color.FromArgb(25, 30, 40), Padding = new Padding(16), Margin = new Padding(0, 0, 0, 12) };
            var title = new Label { Text = heading, Dock = DockStyle.Top, Height = 22, ForeColor = System.Drawing.Color.FromArgb(143, 160, 190), Font = new System.Drawing.Font("Segoe UI Semibold", 8.5F, System.Drawing.FontStyle.Bold) };
            panel.Controls.Add(title);
            return panel;
        }

        private static void AddSetting(TableLayoutPanel grid, string label, Control control, int column, int row)
        {
            var cell = new Panel { Dock = DockStyle.Fill, Padding = new Padding(0, 0, 14, 5), BackColor = grid.BackColor };
            var caption = new Label { Text = label, Dock = DockStyle.Top, Height = 20, ForeColor = System.Drawing.Color.FromArgb(170, 183, 204), Font = new System.Drawing.Font("Segoe UI", 8.5F) };
            control.Dock = DockStyle.Top; control.Height = 30;
            cell.Controls.Add(control); cell.Controls.Add(caption); grid.Controls.Add(cell, column, row);
        }

        private static void StyleTextBox(TextBox box)
        {
            box.BorderStyle = BorderStyle.FixedSingle; box.BackColor = System.Drawing.Color.FromArgb(35, 42, 55); box.ForeColor = System.Drawing.Color.White; box.Font = new System.Drawing.Font("Segoe UI", 9.5F);
        }
        private static void StyleCombo(ComboBox combo)
        {
            combo.DropDownStyle = ComboBoxStyle.DropDownList; combo.FlatStyle = FlatStyle.Flat; combo.BackColor = System.Drawing.Color.FromArgb(35, 42, 55); combo.ForeColor = System.Drawing.Color.White; combo.Font = new System.Drawing.Font("Segoe UI", 9F);
        }
        private static Button MakeButton(string text, bool primary)
        {
            return new Button { Text = text, FlatStyle = FlatStyle.Flat, BackColor = primary ? System.Drawing.Color.FromArgb(94, 125, 255) : System.Drawing.Color.FromArgb(42, 50, 65), ForeColor = System.Drawing.Color.White, FlatAppearance = { BorderSize = 0 }, Font = new System.Drawing.Font("Segoe UI", 9F) };
        }

        private void LoadSettings()
        {
            try { if (File.Exists(settingsPath)) settings = JsonSerializer.Deserialize<LauncherSettings>(File.ReadAllText(settingsPath)) ?? new(); }
            catch { settings = new(); }
            gamePath.Text = settings.GameExe;
            console.SelectedIndex = settings.Console == "series-x" ? 1 : 0;
            shadows.SelectedIndex = settings.ShadowMode switch { "far" => 1, "1" => 2, _ => 0 };
            streamBudget.Text = settings.StreamBudget;
            resolution.Text = settings.Resolution;
            displayMode.SelectedIndex = settings.DisplayMode switch { "borderless" => 1, "windowed" => 2, _ => 0 };
        }

        private void SaveSettings()
        {
            settings = new LauncherSettings
            {
                GameExe = gamePath.Text.Trim(), Console = console.SelectedIndex == 1 ? "series-x" : "series-s",
                ShadowMode = shadows.SelectedIndex switch { 1 => "far", 2 => "1", _ => "0" },
                StreamBudget = streamBudget.Text.Trim(), Resolution = resolution.Text.Trim(),
                DisplayMode = displayMode.SelectedIndex switch { 1 => "borderless", 2 => "windowed", _ => "" }
            };
            Directory.CreateDirectory(appRoot);
            File.WriteAllText(settingsPath, JsonSerializer.Serialize(settings, new JsonSerializerOptions { WriteIndented = true }));
        }

        private void BrowseGame()
        {
            using var dialog = new OpenFileDialog { Title = "Select the game executable", Filter = "Game executable (game_scarlett_master.exe)|game_scarlett_master.exe|Executable files (*.exe)|*.exe", FileName = "game_scarlett_master.exe" };
            if (dialog.ShowDialog(this) == DialogResult.OK) gamePath.Text = dialog.FileName;
        }

        private async Task PrepareRuntimeAsync()
        {
            play.Enabled = false;
            try
            {
                await EnsureEmbeddedRuntimeAsync(runtimeRoot, SetStatus);
                runtimeReady = true;
                progress.Style = ProgressBarStyle.Blocks; progress.Value = 100;
                SetStatus("Ready. Select your game executable, then press PLAY.");
                play.Enabled = true;
            }
            catch (Exception ex)
            {
                progress.Style = ProgressBarStyle.Blocks;
                SetStatus("Runtime preparation failed.");
                MessageBox.Show(this, ex.ToString(), "Patrick error", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
        }

        private async Task PlayAsync()
        {
            if (!runtimeReady) return;
            string game = gamePath.Text.Trim().Trim('"');
            if (Directory.Exists(game)) game = Path.Combine(game, "game_scarlett_master.exe");
            if (!File.Exists(game))
            {
                MessageBox.Show(this, "Select a valid game_scarlett_master.exe file before launching.", "Game not found", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            if (!string.IsNullOrWhiteSpace(streamBudget.Text) && (!int.TryParse(streamBudget.Text, out int budget) || budget <= 0))
            {
                MessageBox.Show(this, "VRAM stream budget must be a positive number of megabytes, or left blank for Auto.", "Invalid setting", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                return;
            }
            try
            {
                SaveSettings();
                string script = Path.Combine(runtimeRoot, "Launch-LARP-NoMesh.ps1");
                string powershell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), "WindowsPowerShell", "v1.0", "powershell.exe");
                if (!File.Exists(powershell)) powershell = "powershell.exe";
                var start = new ProcessStartInfo { FileName = powershell, WorkingDirectory = runtimeRoot, UseShellExecute = true };
                start.ArgumentList.Add("-NoLogo"); start.ArgumentList.Add("-NoProfile"); start.ArgumentList.Add("-ExecutionPolicy"); start.ArgumentList.Add("Bypass"); start.ArgumentList.Add("-File"); start.ArgumentList.Add(script);
                start.ArgumentList.Add("-GameExe"); start.ArgumentList.Add(game);
                start.ArgumentList.Add("-Console"); start.ArgumentList.Add(settings.Console);
                start.ArgumentList.Add("-ShadowMode"); start.ArgumentList.Add(settings.ShadowMode);
                if (int.TryParse(settings.StreamBudget, out int mb) && mb > 0) { start.ArgumentList.Add("-StreamBudget"); start.ArgumentList.Add(mb.ToString()); }
                if (!string.IsNullOrWhiteSpace(settings.Resolution)) { start.ArgumentList.Add("-Resolution"); start.ArgumentList.Add(settings.Resolution); }
                if (!string.IsNullOrWhiteSpace(settings.DisplayMode)) { start.ArgumentList.Add("-DisplayMode"); start.ArgumentList.Add(settings.DisplayMode); }
                _ = Process.Start(start) ?? throw new InvalidOperationException("Windows could not start the required launch script.");
                SetStatus("Game launch started. You can leave Patrick open or minimize it.");
            }
            catch (Exception ex) { MessageBox.Show(this, ex.ToString(), "Could not launch game", MessageBoxButtons.OK, MessageBoxIcon.Error); }
            await Task.CompletedTask;
        }

        private void OpenRuntimeFolder()
        {
            if (!Directory.Exists(runtimeRoot)) return;
            Process.Start(new ProcessStartInfo { FileName = runtimeRoot, UseShellExecute = true });
        }
        private void SetStatus(string message)
        {
            if (InvokeRequired) { BeginInvoke((Action)(() => SetStatus(message))); return; }
            status.Text = message;
        }
    }
}
