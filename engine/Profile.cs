// Built against the pinned Navi launcher core. Keep both stock choices on
// stock settings, even when the launcher previously selected RDNA1.
using System;
using System.IO;
using System.Linq;

static class PatrickProfile
{
    static void Main(string[] args)
    {
        var root = Path.GetFullPath(args[0]);
        var presets = new [] {"rdna1", "stock_s", "stock_x"};
        for (int i = 0; i < presets.Length; ++i)
        {
            var name = presets[i];
            var dir = i == 0 ? root : Path.Combine(root, name);
            Directory.CreateDirectory(dir);
            var choice = new Escolha(i+1, "fsr", "native", 0, "1920x1080", false, true, false, false);
            if (choice.ConsoleArg != (i == 2 ? "" : "-SeriesS") || choice.PresetMode != name)
                throw new InvalidDataException("Navi selector changed for " + name);
            LarpCore.ApplySettings(dir, choice);
            var env = LarpCore.EnvLines(choice, "# Patrick 1.0.3 Test 1");
            // Do not drop first-frame lighting work or discard the last sun cascade.
            // Unset the live compute budget. A literal zero there means no wait.
            var replace = new [] {"LARP_SKIP_SHADOW_MESH", "LARP_SKIP_SHADOW_VS", "LARP_PIPELINE_NO_HOLD",
                "LARP_PIPELINE_WAIT_MS", "LARP_LASTING_LIVE_WAIT_MS", "LARP_KEEP_WORLD_LOAD",
                "LARP_QUAD_VARIANT_WAIT", "LARP_DEFER_CACHED_COMPUTE", "LARP_AMBIENT_SHADE",
                "LARP_DISPLAY_MODE", "LARP_BORDERLESS_EXACT"};
            env.RemoveAll(line => line.StartsWith("#") || replace.Contains(line.Split('=')[0]));
            env.AddRange(new [] {"LARP_DISPLAY_MODE=borderless","LARP_BORDERLESS_EXACT=1",
                "LARP_PIPELINE_NO_HOLD=0","LARP_PIPELINE_WAIT_MS=0","LARP_KEEP_WORLD_LOAD=1",
                "LARP_QUAD_VARIANT_WAIT=1","LARP_DEFER_CACHED_COMPUTE=0","LARP_AMBIENT_SHADE=0.5,0.6"});
            if (i == 0)
            {
                // Keep all sun cascades. Start nearer the actual driving scale,
                // with a slightly longer minimum and less scope for menu swings.
                if (!env.Remove("LARP_DYN_LOD=22,28,0.50,0.75"))
                    throw new InvalidDataException("Unexpected dynamic detail profile");
                env.Add("LARP_DYN_LOD=22,28,0.55,0.65");
                env.Add("LARP_AMBIENT_CAP=1.25");
                var path = Path.Combine(dir, "settings.ini");
                var settings = File.ReadAllLines(path);
                int lighting = Array.IndexOf(settings, "lighting_quality = low");
                if (lighting < 0) throw new InvalidDataException("Unexpected lighting preset");
                settings[lighting] = "lighting_quality = medium";
                File.WriteAllLines(path, settings);
            }
            LarpCore.WriteEnv(Path.Combine(dir, "user.env"), env);
            var ini = File.ReadAllLines(Path.Combine(dir, "settings.ini"));
            foreach (string required in new [] {"resolution = 1920x1080", "upscaler = fsr", "upscaler_mode = native",
                "frame_generation = off", "crowd_density = " + (i == 0 ? "15%" : "default"),
                "traffic_density = " + (i == 0 ? "20%" : "default")})
                if (!ini.Contains(required)) throw new InvalidDataException(name + " missing " + required);
            if (i == 0 && (!ini.Contains("frame_rate = default") || !ini.Contains("grass_lod = 0.25") || !ini.Contains("global_illumination_quality = low")))
                throw new InvalidDataException("RDNA1 tuning missing");
            if (env.Contains("LARP_DYN_LOD=22,28,0.55,0.65") != (i == 0))
                throw new InvalidDataException("Invalid LOD selection");
            foreach (string required in new [] {"LARP_MESH_FAST_AMD=1", "LARP_MESH_ROOT_DELTA=1",
                "LARP_ASYNC_COMPUTE=1", "LARP_BARRIER_MERGE=1", "LARP_CARD_TIMES=0"})
                if (!env.Contains(required)) throw new InvalidDataException(required);
            File.Delete(Path.Combine(dir, "settings.rdna1.ini"));
            Console.WriteLine("Verified profile " + name);
        }
    }
}
