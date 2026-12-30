using System.Diagnostics;
using System.IO;
using System.Threading.Tasks;

namespace PatrickLauncher.Wpf;

/// <summary>Runs the existing preparation script without a console and drains both pipes.</summary>
internal static class ShaderPreparationRunner
{
    internal static async Task<int> RunAsync(ProcessStartInfo info, string logPath, Action<string> reportLine)
    {
        info.UseShellExecute = false;
        info.CreateNoWindow = true;
        info.RedirectStandardOutput = true;
        info.RedirectStandardError = true;

        using var file = new StreamWriter(new FileStream(logPath, FileMode.CreateNew, FileAccess.Write, FileShare.Read))
        { AutoFlush = true };
        using var process = Process.Start(info)
            ?? throw new InvalidOperationException("Could not start shader preparation.");

        // Drain stdout and stderr concurrently. A full pipe must never block the compiler.
        var writer = TextWriter.Synchronized(file);
        Exception? logError = null;
        var logGate = new object();
        async Task DrainAsync(StreamReader input, string prefix)
        {
            while (await input.ReadLineAsync().ConfigureAwait(false) is string line)
            {
                // Keep draining even if the diagnostic disk becomes full.
                try { writer.WriteLine(prefix + line); }
                catch (IOException ex) { lock (logGate) { logError ??= ex; } }
                if (!string.IsNullOrWhiteSpace(line)) reportLine(line);
            }
        }

        var output = Task.Run(() => DrainAsync(process.StandardOutput, ""));
        var errors = Task.Run(() => DrainAsync(process.StandardError, "[stderr] "));
        await Task.WhenAll(output, errors, process.WaitForExitAsync()).ConfigureAwait(false);
        if (logError is not null)
            throw new IOException("Shader output could not be saved in full.", logError);
        writer.WriteLine("ExitCode=" + process.ExitCode);
        return process.ExitCode;
    }
}
