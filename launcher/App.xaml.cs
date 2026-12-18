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
            var window = new MainWindow();
            MainWindow = window;
            window.Show();
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "Patrick could not prepare its bundled runtime.\n\n" + ex.Message,
                "Patrick Startup Error",
                MessageBoxButton.OK,
                MessageBoxImage.Error);
            Shutdown(1);
        }
    }
}
