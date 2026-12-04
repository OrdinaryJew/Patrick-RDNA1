using System.Diagnostics;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;
using PatrickLauncher.Wpf.Models;

namespace PatrickLauncher.Wpf.Services;

/// <summary>Top-right live HUD for CPU, system memory, and dedicated VRAM.</summary>
public sealed class PerformanceOverlayWindow : Window
{
    private readonly Process gameProcess;
    private readonly string profileName;
    private readonly SystemDiagnosticsService diagnostics = new();
    private readonly TextBlock details;
    private readonly DispatcherTimer timer;
    private TimeSpan lastCpu;
    private DateTime lastSample = DateTime.UtcNow;

    public PerformanceOverlayWindow(Process process, string profile)
    {
        gameProcess = process; profileName = profile;
        Title = "Patrick Benchmark Monitor"; Width = 390; Height = 190;
        WindowStyle = WindowStyle.None; ResizeMode = ResizeMode.NoResize;
        AllowsTransparency = true; Background = Brushes.Transparent;
        Topmost = true; ShowInTaskbar = false; ShowActivated = false; IsHitTestVisible = false;
        Left = SystemParameters.PrimaryScreenWidth - Width - 18; Top = 18;
        details = new TextBlock { Foreground = new SolidColorBrush(Color.FromRgb(245,235,255)),
            FontFamily = new FontFamily("Segoe UI"), FontSize = 12, TextWrapping = TextWrapping.Wrap, LineHeight = 21 };
        Content = new Border { Background = new SolidColorBrush(Color.FromArgb(224,16,9,28)),
            BorderBrush = new SolidColorBrush(Color.FromRgb(180,59,224)), BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(8), Padding = new Thickness(12), Child = details };
        try { lastCpu = process.TotalProcessorTime; } catch { }
        timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(500) };
        timer.Tick += (_,_) => RefreshMetrics(); Closed += (_,_) => timer.Stop();
        RefreshMetrics(); timer.Start();
    }

    private void RefreshMetrics()
    {
        try
        {
            if (gameProcess.HasExited) { Close(); return; }
            DateTime now = DateTime.UtcNow; TimeSpan cpuNow = gameProcess.TotalProcessorTime;
            double elapsed = Math.Max(.1, (now-lastSample).TotalSeconds);
            double cpu = Math.Clamp((cpuNow-lastCpu).TotalSeconds / elapsed / Environment.ProcessorCount * 100, 0, 100);
            lastCpu=cpuNow; lastSample=now;
            var snapshot=diagnostics.GetSnapshot();
            ulong committedUsed = snapshot.TotalCommitBytes >= snapshot.AvailableCommitBytes ? snapshot.TotalCommitBytes-snapshot.AvailableCommitBytes : 0;
            double processRam = ToGb((ulong)Math.Max(0, gameProcess.WorkingSet64));
            double processCommit = ToGb((ulong)Math.Max(0, gameProcess.PrivateMemorySize64));
            int threads = gameProcess.Threads.Count;
            string gpuName = snapshot.Gpus.FirstOrDefault()?.Name ?? "GPU unavailable";
            details.Text = $"PATRICK BENCHMARK  •  {profileName}\n"+
                $"Victory CPU (system-normalized): {cpu:F1}%\n"+
                $"Victory RAM (working set): {processRam:F2} GB  |  Private: {processCommit:F2} GB\n"+
                $"System RAM: {snapshot.UsedRamGb:F2} / {snapshot.TotalRamGb:F2} GB ({snapshot.RamUsagePercent}%)\n"+
                $"GPU: {gpuName}\n"+
                $"Dedicated VRAM (adapter-wide): {snapshot.DedicatedGpuUsageText}\n"+
                $"Victory threads: {threads}  |  System commit: {ToGb(committedUsed):F2} / {ToGb(snapshot.TotalCommitBytes):F2} GB";
        }
        catch (InvalidOperationException) { Close(); }
        catch { details.Text=$"PATRICK PERFORMANCE  •  {profileName}\nMetrics temporarily unavailable."; }
    }
    private static double ToGb(ulong bytes)=>bytes/1024d/1024d/1024d;
}
