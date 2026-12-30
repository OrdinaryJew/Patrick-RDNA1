// Build with the pinned launcher core so all preset defaults follow the tested version.
using System;
using System.IO;
using System.Text;
using System.Linq;

static class PatrickProfile
{
    static int Main(string[] args)
    {
        var dir = Path.GetFullPath(args[0]);
        Directory.CreateDirectory(dir);
        var choice = new Escolha(1, "fsr", "native", 0, "1920x1080", false, true, false, false);
        if (choice.ConsoleArg != "-SeriesS" || choice.PresetMode != "rdna1")
            throw new InvalidDataException("Preset contract changed");
        LarpCore.ApplySettings(dir, choice);
        var env = LarpCore.EnvLines(choice, "# Patrick 1.0.2 Test 64 | RDNA1 | FSR Native | FG off");
        env.RemoveAll(line => line.StartsWith("# "));
        env.Add("LARP_DISPLAY_MODE=borderless");
        env.Add("LARP_BORDERLESS_EXACT=1");
        LarpCore.WriteEnv(Path.Combine(dir, "user.env"), env);
        var ini = File.ReadAllLines(Path.Combine(dir, "settings.ini"));
        foreach (string required in new [] {"resolution = 1920x1080", "upscaler = fsr", "upscaler_mode = native",
            "frame_generation = off", "frame_rate = default", "grass_lod = 0.25", "global_illumination_quality = low", "crowd_density = 15%", "traffic_density = 20%"})
            if (!ini.Contains(required)) throw new InvalidDataException(required);
        foreach (string required in new [] {"LARP_DYN_LOD=22,28,0.50,0.75", "LARP_MESH_FAST_AMD=1",
            "LARP_MESH_ROOT_DELTA=1", "LARP_ASYNC_COMPUTE=1", "LARP_BARRIER_MERGE=1",
            "LARP_SKIP_SHADOW_MESH=keep=3", "LARP_SKIP_SHADOW_VS=keep=3", "LARP_CARD_TIMES=0"})
            if (!env.Contains(required)) throw new InvalidDataException(required);
        File.Delete(Path.Combine(dir, "settings.rdna1.ini")); // selector backup in disposable build directory
        Console.WriteLine("RDNA1 preset, FSR Native, FG off and borderless verified");
        return 0;
    }
}
