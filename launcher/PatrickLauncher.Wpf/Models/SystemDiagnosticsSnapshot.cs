namespace PatrickLauncher.Wpf.Models;

public sealed class SystemDiagnosticsSnapshot
{
    public double TotalRamGb { get; init; }
    public double AvailableRamGb { get; init; }
    public double UsedRamGb { get; init; }
    public double RamUsagePercent { get; init; }
    public ulong TotalCommitBytes { get; init; }
    public ulong AvailableCommitBytes { get; init; }
    public string DedicatedGpuUsageText { get; init; } = "Unavailable";
    public IReadOnlyList<GpuAdapterInfo> Gpus { get; init; } = Array.Empty<GpuAdapterInfo>();
    public DateTime CapturedAt { get; init; } = DateTime.Now;
}

public sealed class GpuAdapterInfo
{
    public string Name { get; init; } = "Unknown adapter";
    public double DedicatedMemoryGb { get; init; }
    public double SharedMemoryGb { get; init; }
}
