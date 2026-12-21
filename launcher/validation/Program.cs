using System.Diagnostics;
using PatrickLauncher.Wpf;

string folder = Path.Combine(Path.GetTempPath(), "Patrick shader worker fixture " + Guid.NewGuid().ToString("N"));
Directory.CreateDirectory(folder);
try
{
    // Use only synthetic output, no game executable or GPU. Flood both pipes to catch deadlocks.
    string script = Path.Combine(folder, "fake shader preparation.ps1");
    await File.WriteAllTextAsync(script, """
        param([int]$Code)
        for ($i = 0; $i -lt 2048; $i++) {
            [Console]::Out.WriteLine("shader output $i")
            [Console]::Error.WriteLine("shader diagnostic $i")
        }
        exit $Code
        """);
    foreach (int expected in new[] { 0, 7 })
    {
        var info = new ProcessStartInfo("powershell.exe") { WorkingDirectory = folder };
        foreach (string arg in new[] { "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", script, "-Code", expected.ToString() })
            info.ArgumentList.Add(arg);
        string log = Path.Combine(folder, $"fixture {expected}.txt");
        int lines = 0;
        int exit = await ShaderPreparationRunner.RunAsync(info, log, _ => Interlocked.Increment(ref lines))
            .WaitAsync(TimeSpan.FromSeconds(60));
        string content = await File.ReadAllTextAsync(log);
        if (exit != expected || lines != 4096 || !info.CreateNoWindow || info.UseShellExecute ||
            !content.Contains("shader output 2047") || !content.Contains("[stderr] shader diagnostic 2047") ||
            !content.Contains("ExitCode=" + expected))
            throw new InvalidOperationException("Shader worker failed the output/exit-code fixture.");
    }
    Console.WriteLine("Background shader worker passed both success and error fixtures.");
}
finally { Directory.Delete(folder, recursive: true); }
