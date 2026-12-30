using System;
using System.Threading.Tasks;
using System.Windows;

namespace PatrickLauncher.Wpf;

public partial class App : Application
{
    protected override async void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        try
        {
            await RuntimeInstaller.EnsureInstalledAsync();
            if (Array.Exists(e.Args, arg => arg == "--verify-runtime")) {
                _ = new MainWindow(verify: true);
                Shutdown(0);
                return;
            }
            var window = new MainWindow();
            MainWindow = window;
            window.Show();
        }
        catch (Exception ex)
        {
            if (Array.Exists(e.Args, arg => arg == "--verify-runtime")) {
                try { System.IO.File.WriteAllText(System.IO.Path.Combine(System.IO.Path.GetTempPath(), "Patrick-verify-runtime-error.txt"), ex.ToString()); } catch { }
                Shutdown(1); return;
            }
            MessageBox.Show(
                "Patrick could not prepare its bundled runtime.\n\n" + ex.Message,
                "Patrick Startup Error",
                MessageBoxButton.OK,
                MessageBoxImage.Error);
            Shutdown(1);
        }
    }
}
