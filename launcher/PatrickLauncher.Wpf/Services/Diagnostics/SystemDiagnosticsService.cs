using System.Runtime.InteropServices;
using PatrickLauncher.Wpf.Models;

namespace PatrickLauncher.Wpf.Services;

/// <summary>Reads physical-memory totals and DXGI adapter memory capacities without third-party packages.</summary>
public sealed class SystemDiagnosticsService
{
    public SystemDiagnosticsSnapshot GetSnapshot()
    {
        var memory = new MemoryStatusEx { Length = (uint)Marshal.SizeOf<MemoryStatusEx>() };
        if (!GlobalMemoryStatusEx(ref memory))
            throw new InvalidOperationException("Windows could not provide system memory information.");

        double total = ToGb(memory.TotalPhysical);
        double available = ToGb(memory.AvailablePhysical);
        var adapters = GetAdapters(out string gpuUsage);
        return new SystemDiagnosticsSnapshot
        {
            TotalRamGb = total,
            AvailableRamGb = available,
            UsedRamGb = Math.Max(0, total - available),
            RamUsagePercent = memory.MemoryLoad,
            TotalCommitBytes = memory.TotalPageFile,
            AvailableCommitBytes = memory.AvailablePageFile,
            Gpus = adapters,
            DedicatedGpuUsageText = gpuUsage
        };
    }

    private static IReadOnlyList<GpuAdapterInfo> GetAdapters(out string usageText)
    {
        var results = new List<GpuAdapterInfo>();
        usageText = "Unavailable";
        ulong largestDedicatedAdapter = 0;
        IntPtr factory = IntPtr.Zero;
        Guid iid = new("770AAE78-F26F-4DBA-A829-253C83D1B387"); // IDXGIFactory1
        int hr = CreateDXGIFactory1(ref iid, out factory);
        if (hr < 0 || factory == IntPtr.Zero) return results;
        try
        {
            IntPtr vtable = Marshal.ReadIntPtr(factory);
            var enumAdapters = Marshal.GetDelegateForFunctionPointer<EnumAdapters1Delegate>(Marshal.ReadIntPtr(vtable, 12 * IntPtr.Size));
            for (uint index = 0; index < 16; index++)
            {
                IntPtr adapter = IntPtr.Zero;
                int result = enumAdapters(factory, index, out adapter);
                if (result == unchecked((int)0x887A0002) || adapter == IntPtr.Zero) break; // DXGI_ERROR_NOT_FOUND
                if (result < 0) continue;
                try
                {
                    IntPtr adapterVtable = Marshal.ReadIntPtr(adapter);
                    var getDesc = Marshal.GetDelegateForFunctionPointer<GetDesc1Delegate>(Marshal.ReadIntPtr(adapterVtable, 10 * IntPtr.Size));
                    if (getDesc(adapter, out AdapterDesc1 desc) >= 0)
                    {
                        string name = (desc.Description ?? string.Empty).TrimEnd('\0').Trim();
                        if (!string.IsNullOrWhiteSpace(name))
                        {
                            results.Add(new GpuAdapterInfo
                            {
                                Name = name,
                                DedicatedMemoryGb = ToGb(desc.DedicatedVideoMemory),
                                SharedMemoryGb = ToGb(desc.SharedSystemMemory)
                            });
                            ulong dedicatedCapacity = desc.DedicatedVideoMemory.ToUInt64();
                            if (dedicatedCapacity >= largestDedicatedAdapter &&
                                TryGetDedicatedUsage(adapter, out ulong current, out _))
                            {
                                largestDedicatedAdapter = dedicatedCapacity;
                                usageText = $"{ToGb(current):F2} GB used / {ToGb(desc.DedicatedVideoMemory):F2} GB total";
                            }
                        }
                    }
                }
                finally { Marshal.Release(adapter); }
            }
        }
        finally { Marshal.Release(factory); }
        return results;
    }

    private static bool TryGetDedicatedUsage(IntPtr adapter, out ulong current, out ulong budget)
    {
        current = budget = 0;
        // IDXGIAdapter3::QueryVideoMemoryInfo is vtable slot 14.
        try
        {
            IntPtr vtable = Marshal.ReadIntPtr(adapter);
            Guid iid = new("645967A4-1392-4310-A798-8053CE3E93FD");
            if (Marshal.QueryInterface(adapter, ref iid, out IntPtr adapter3) < 0 || adapter3 == IntPtr.Zero) return false;
            try
            {
                IntPtr vt3 = Marshal.ReadIntPtr(adapter3);
                var query3 = Marshal.GetDelegateForFunctionPointer<QueryVideoMemoryInfoDelegate>(Marshal.ReadIntPtr(vt3, 14 * IntPtr.Size));
                if (query3(adapter3, 0, 0, out VideoMemoryInfo info) < 0) return false;
                current = info.CurrentUsage; budget = info.Budget; return true;
            }
            finally { Marshal.Release(adapter3); }
        }
        catch { return false; }
    }

    [StructLayout(LayoutKind.Sequential)] private struct VideoMemoryInfo
    { public ulong Budget, CurrentUsage, AvailableForReservation, CurrentReservation; }
    [UnmanagedFunctionPointer(CallingConvention.StdCall)] private delegate int QueryVideoMemoryInfoDelegate(IntPtr adapter, uint nodeIndex, int segmentGroup, out VideoMemoryInfo info);

    private static double ToGb(ulong bytes) => Math.Round(bytes / 1024d / 1024d / 1024d, 2);
    private static double ToGb(UIntPtr bytes) => ToGb(bytes.ToUInt64());

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct MemoryStatusEx
    {
        public uint Length, MemoryLoad;
        public ulong TotalPhysical, AvailablePhysical, TotalPageFile, AvailablePageFile, TotalVirtual, AvailableVirtual, AvailableExtendedVirtual;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct AdapterDesc1
    {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Description;
        public uint VendorId, DeviceId, SubSysId, Revision;
        public UIntPtr DedicatedVideoMemory, DedicatedSystemMemory, SharedSystemMemory;
        public long AdapterLuid;
        public uint Flags;
    }

    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int EnumAdapters1Delegate(IntPtr factory, uint index, out IntPtr adapter);
    [UnmanagedFunctionPointer(CallingConvention.StdCall)]
    private delegate int GetDesc1Delegate(IntPtr adapter, out AdapterDesc1 description);

    [DllImport("kernel32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)] private static extern bool GlobalMemoryStatusEx(ref MemoryStatusEx buffer);
    [DllImport("dxgi.dll", EntryPoint = "CreateDXGIFactory1", PreserveSig = true)]
    private static extern int CreateDXGIFactory1(ref Guid iid, out IntPtr factory);
}
