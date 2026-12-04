using System.Diagnostics;
using System.Runtime.InteropServices;

namespace PatrickLauncher.Wpf.Services;

/// <summary>
/// Sizes and centers the Victory window, then provides an F11 fullscreen toggle.
/// Fullscreen is applied to the existing game window, so it can be toggled even
/// when the game was launched in windowed mode.
/// </summary>
public sealed class VictoryWindowSizingService : IDisposable
{
    private readonly Process process;
    private readonly int width;
    private readonly int height;
    private readonly bool startFullscreen;
    private readonly Timer timer;
    private IntPtr window;
    private long windowedStyle;
    private Rect windowedBounds;
    private bool initialized;
    private bool fullscreen;
    private bool f11WasDown;
    private int attempts;

    public VictoryWindowSizingService(Process process, int width, int height, bool startFullscreen)
    {
        this.process = process;
        this.width = width;
        this.height = height;
        this.startFullscreen = startFullscreen;
        timer = new Timer(Tick, null, Timeout.Infinite, Timeout.Infinite);
    }

    public void Start() => timer.Change(0, 50);

    private void Tick(object? state)
    {
        try
        {
            if (process.HasExited)
            {
                Dispose();
                return;
            }

            if (!initialized)
            {
                if (!TryInitializeWindow() && ++attempts > 120)
                    timer.Change(Timeout.Infinite, Timeout.Infinite);
                return;
            }

            bool f11Down = (GetAsyncKeyState(VK_F11) & 0x8000) != 0;
            if (f11Down && !f11WasDown && GetForegroundWindow() == window)
                SetFullscreen(!fullscreen);
            f11WasDown = f11Down;
        }
        catch
        {
            // Window-management failures must never terminate the launcher or game.
        }
    }

    private bool TryInitializeWindow()
    {
        EnumWindows((hwnd, _) =>
        {
            GetWindowThreadProcessId(hwnd, out uint pid);
            if (pid == (uint)process.Id && IsWindowVisible(hwnd) && GetWindow(hwnd, GW_OWNER) == IntPtr.Zero)
            {
                window = hwnd;
                return false;
            }
            return true;
        }, IntPtr.Zero);

        if (window == IntPtr.Zero) return false;
        windowedStyle = GetWindowLongPtr(window, GWL_STYLE).ToInt64();
        if (!GetWindowRect(window, out windowedBounds)) return false;

        IntPtr monitor = MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST);
        var info = new MonitorInfo { Size = Marshal.SizeOf<MonitorInfo>() };
        if (monitor == IntPtr.Zero || !GetMonitorInfo(monitor, ref info)) return false;

        Rect area = info.Work;
        int x = area.Left + Math.Max(0, (area.Right - area.Left - width) / 2);
        int y = area.Top + Math.Max(0, (area.Bottom - area.Top - height) / 2);
        if (!SetWindowPos(window, IntPtr.Zero, x, y, width, height,
                SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED | SWP_SHOWWINDOW)) return false;

        if (!GetWindowRect(window, out windowedBounds))
            windowedBounds = new Rect { Left = x, Top = y, Right = x + width, Bottom = y + height };
        initialized = true;
        if (startFullscreen) SetFullscreen(true);
        return true;
    }

    private void SetFullscreen(bool enabled)
    {
        if (!initialized || fullscreen == enabled) return;
        if (enabled)
        {
            IntPtr monitor = MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST);
            var info = new MonitorInfo { Size = Marshal.SizeOf<MonitorInfo>() };
            if (monitor == IntPtr.Zero || !GetMonitorInfo(monitor, ref info)) return;
            Rect bounds = info.Monitor;
            SetWindowLongPtr(window, GWL_STYLE, new IntPtr((windowedStyle & ~WS_OVERLAPPEDWINDOW) | WS_POPUP | WS_VISIBLE));
            if (!SetWindowPos(window, HWND_TOP, bounds.Left, bounds.Top,
                    bounds.Right - bounds.Left, bounds.Bottom - bounds.Top,
                    SWP_FRAMECHANGED | SWP_SHOWWINDOW)) return;
            fullscreen = true;
        }
        else
        {
            SetWindowLongPtr(window, GWL_STYLE, new IntPtr(windowedStyle));
            if (!SetWindowPos(window, HWND_NOTOPMOST, windowedBounds.Left, windowedBounds.Top,
                    Math.Max(1, windowedBounds.Right - windowedBounds.Left),
                    Math.Max(1, windowedBounds.Bottom - windowedBounds.Top),
                    SWP_FRAMECHANGED | SWP_SHOWWINDOW)) return;
            fullscreen = false;
        }
    }

    public void Dispose() => timer.Dispose();

    private const int GWL_STYLE = -16;
    private const int VK_F11 = 0x7A;
    private const uint GW_OWNER = 4;
    private const uint MONITOR_DEFAULTTONEAREST = 2;
    private const long WS_OVERLAPPEDWINDOW = 0x00CF0000L;
    private const long WS_POPUP = unchecked((int)0x80000000);
    private const long WS_VISIBLE = 0x10000000L;
    private const uint SWP_NOZORDER = 0x0004;
    private const uint SWP_NOACTIVATE = 0x0010;
    private const uint SWP_FRAMECHANGED = 0x0020;
    private const uint SWP_SHOWWINDOW = 0x0040;
    private static readonly IntPtr HWND_TOP = IntPtr.Zero;
    private static readonly IntPtr HWND_NOTOPMOST = new(-2);

    [StructLayout(LayoutKind.Sequential)] private struct Rect { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] private struct MonitorInfo
    { public int Size; public Rect Monitor; public Rect Work; public uint Flags; }
    private delegate bool EnumWindowsProc(IntPtr hwnd, IntPtr lParam);

    [DllImport("user32.dll")] private static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint processId);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] private static extern IntPtr GetWindow(IntPtr hwnd, uint command);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] private static extern IntPtr GetWindowLongPtr(IntPtr hwnd, int index);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] private static extern IntPtr SetWindowLongPtr(IntPtr hwnd, int index, IntPtr value);
    [DllImport("user32.dll")] private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint flags);
    [DllImport("user32.dll", EntryPoint = "GetMonitorInfoW", CharSet = CharSet.Unicode)] private static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);
    [DllImport("user32.dll", SetLastError = true)] private static extern bool SetWindowPos(IntPtr hwnd, IntPtr insertAfter, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] private static extern bool GetWindowRect(IntPtr hwnd, out Rect rect);
    [DllImport("user32.dll")] private static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] private static extern short GetAsyncKeyState(int virtualKey);
}
