# A temporary CLI stands in for the title runtime. Exercise real process
# start, cache validation, settings, save publication and profile selection.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Drive.ps1"
$parentDir = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { [IO.Path]::GetTempPath() }
$work = Join-Path $parentDir ('s'+[guid]::NewGuid().ToString('N').Substring(0,8))
function Get-PatrickDisplayIdentity { 'Session display/1.0' }
function Get-PatrickLibraries($Directory,$Navi) { Join-Path $Directory 'graphics.fixture' }
function Expand-PatrickLibraries($Archive,$Bin) {
    if ([IO.File]::ReadAllText($Archive) -cne 'fixture') { throw 'Unexpected library bundle.' }
}
function Assert-SessionTrace([string]$Expected) {
    $actions = [IO.File]::ReadAllLines("$gameFolder\trace.txt") -join ','
    if ($actions -cne $Expected) { throw "Unexpected runtime sequence $actions" }
    foreach ($folder in 'storage','saves') {
        if ([IO.File]::ReadAllText("$legacy\$folder\slot") -ne 'original') { throw 'Source save modified.' }
    }
}
try {
    $install = New-PatrickFolder "$work\package"
    $engine = New-PatrickFolder "$install\engine"
    $native = New-PatrickFolder "$install\Native"
    $gameFolder = New-PatrickFolder "$work\game path"
    $game = "$gameFolder\game_scarlett_master.exe"
    [IO.File]::WriteAllText($game,'not executable')
    [IO.File]::WriteAllText("$gameFolder\MicrosoftGame.config",'<Game><TitleId>7952987A</TitleId></Game>')
    $version = New-PatrickFolder "$work\1.0.3"
    $legacy = "$work\Patrick\UserData\data\7952987A"
    $live = "$version\UserData\Patrick\data\7952987A"
    foreach ($folder in 'storage','saves') {
        [void](New-PatrickFolder "$legacy\$folder")
        [IO.File]::WriteAllText("$legacy\$folder\slot",'original')
    }
    $newer = New-PatrickFolder "$work\1.0.2\UserData\Navi\data\7952987A\storage"
    [IO.File]::WriteAllText("$newer\slot",'')
    if ((Find-PatrickSave $work) -ne $legacy) { throw 'Empty profile hid existing saves.' }
    [IO.File]::WriteAllText("$newer\slot",'saved')
    if ((Find-PatrickSave $work) -ne (Split-Path -Parent $newer)) { throw 'Release progress must take precedence.' }
    [IO.File]::Delete("$newer\slot")
    [IO.File]::WriteAllText("$legacy\settings.ini",'unwanted')
    [void](New-PatrickFolder "$version\Packages")
    [IO.File]::WriteAllText("$version\Packages\graphics.fixture",'fixture')
    $navi = Get-Content "$PSScriptRoot\..\engine\navi.json" -Raw | ConvertFrom-Json
    $navi.sha256 = (Get-FileHash "$version\Packages\graphics.fixture").Hash.ToLowerInvariant()
    Write-PatrickState "$engine\navi.json" $navi

    @'
using System;
using System.IO;
using System.Text;
class SessionRuntime {
    static string Env(string name) { return Environment.GetEnvironmentVariable(name); }
    static void Catalog(string path, string magic) {
        using (var writer = new BinaryWriter(File.Create(path))) {
            writer.Write(Encoding.ASCII.GetBytes(magic));
            writer.Write(1);
            writer.Write((byte)42);
        }
    }
    static int Main(string[] args) {
        string cache = Env("LARP_CACHE_DIR"), game = Env("LARP_GAME_DIR");
        string data = Path.Combine(Env("LARP_DATA_DIR"), "7952987A");
        if (args.Length == 1 && args[0] == "config") {
            Console.WriteLine("title_id: 7952987A");
            Console.WriteLine("profile_dir: " + data);
            Console.WriteLine("storage_dir: " + data + @"\storage");
            Console.WriteLine("cache_dir: " + cache);
            return 0;
        }
        var ini = File.ReadAllText(data + @"\settings.ini");
        var preset = ini.Split('\n')[0].Trim();
        var console = preset == "stock_x" ? "series-x" : "series-s";
        var suffix = preset == "rdna1" ? "v1" : (preset == "stock_x" ? "v1-x" : "v1-s");
        if (args.Length != 7 || args[0] != "run" || args[1] != game + @"\game_scarlett_master.exe" ||
            args[2] != "--execute" || args[3] != "--console" || args[4] != console ||
            args[5] != "--" || args[6] != "-skipToIIS" || Env("LARP_PIPELINE_NO_HOLD") != "0" ||
            !cache.EndsWith(@"\" + suffix + @"\Runtime") || (Env("LARP_DYN_LOD") != null) != (preset == "rdna1") ||
            (Env("LARP_BORDERLESS_EXACT") == "1") != (Env("LARP_DISPLAY_MODE") == "borderless")) return 10;

        var signature = typeof(SessionRuntime).Assembly.Location + "|" + string.Join("|",args) + "|" +
            cache + "|" + Env("LARP_DISPLAY_MODE") + "|" + ini;
        string trace = game + @"\trace.txt", selected = cache + @"\session-fixture";
        // Replay the six optional quad failures alongside one successful
        // pipeline. Stock preloads exercise logs that predate the count.
        string made = preset == "rdna1" ? "7" : "1";
        string quad = preset == "rdna1" ? " quad_fallbacks=6" : "";
        if (Env("LARP_PRELOAD") == "1") {
            if (!cache.Contains(@"\1.0.3\SharedCache\Patrick\") || !data.Contains(@"\1.0.3\Release-" + preset + @"\Runs\") ||
                !data.EndsWith(@"\preload-data\7952987A") || Directory.Exists(data + @"\storage") ||
                Directory.Exists(data + @"\saves")) return 11;
            if (File.Exists(game + @"\fail")) {
                File.AppendAllText(trace, "blocked\n");
                return 12;
            }
            var root = cache + @"\pipelines";
            var scoped = root + @"\blobs-windows-v1-" + new string('a',64) + "-" + new string('b',16) + "-plain";
            Directory.CreateDirectory(scoped + @"\11");
            Directory.CreateDirectory(cache + @"\shaders\22");
            File.WriteAllBytes(scoped + @"\11\" + new string('1',30), new byte[40]);
            File.WriteAllBytes(cache + @"\shaders\22\" + new string('2',62), new byte[8]);
            var manifest = new byte[88];
            Encoding.ASCII.GetBytes("VICMAN02").CopyTo(manifest,0);
            for (int i = 56; i < 72; i++) manifest[i] = 0x11;
            File.WriteAllBytes(scoped + @"\warm-manifest-v2.bin",manifest);
            Catalog(root + @"\created-pipelines.bin","VICPSOS1");
            Catalog(root + @"\created-shaders.bin","VICPSHD1");
            Console.Error.WriteLine("pipeline blobs: scoped entries folder=" + scoped);
            Console.Error.WriteLine("pipelines: those of the title's creations in earlier runs are queued listed=0 queued=0 without_a_stored_shader=0");
            Console.Error.WriteLine("pipelines: every queued one is made made=" + made + " loaded_with_blob=0 skipped_with_blob=0 created_without_blob=1 manifest_skipped=0 shader_cache_hits=0 shader_cache_misses=1");
            Console.Error.WriteLine("pipelines: preload done, leaving made=" + made + " input_held=1 pending_pipelines=0 blobs_not_written=0 blobs_written=1 write_failed=0 no_blob_from_host=0 host_failures=0" + quad + " stable=true");
            File.WriteAllText(selected,signature);
            File.AppendAllText(trace,"warm-" + preset + "\n");
            return 0;
        }
        if (!data.EndsWith(@"\1.0.3\UserData\Patrick\data\7952987A") || signature != File.ReadAllText(selected) ||
            File.ReadAllText(data + @"\settings.mode") != preset || !File.Exists(data + @"\storage\slot") ||
            !File.Exists(data + @"\saves\slot") || Env("PATRICK_GEOMETRY_CSV") != null) return 13;
        File.AppendAllText(data + @"\storage\slot","+" + preset);
        File.AppendAllText(trace,"play-" + preset + "\n");
        Console.Error.WriteLine("pipelines: the title's render phases are built, it was held until every queued pipeline was made host_failures=0" + (quad == "" ? " quad_fallbacks=0" : quad));
        return 0;
    }
}
'@ | Set-Content "$work\SessionRuntime.cs" -Encoding ASCII
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe "/out:$native\PatrickRuntime.exe" "$work\SessionRuntime.cs"
    if ($LASTEXITCODE) { throw 'Synthetic session CLI failed to build.' }
    [IO.File]::WriteAllText("$native\PatrickAmd.exe",'unused')
    [void](New-PatrickFolder "$native\shader-replace")
    [IO.File]::WriteAllText("$native\shader-replace\fixture",'unused')
    $build = @{
        version='1.0.3'; commit=('b'*40); navi=$navi.commit
        exe_sha256=(Get-FileHash "$native\PatrickRuntime.exe").Hash
        amd_sha256=(Get-FileHash "$native\PatrickAmd.exe").Hash
    }
    Write-PatrickState "$install\build.json" $build
    @("Patrick=$($build.commit)","Navi=$($navi.commit)") | Set-Content "$native\source.txt" -Encoding ASCII
    foreach ($preset in 'rdna1','stock_s','stock_x') {
        $dir = if ($preset -eq 'rdna1') { "$native\preset" } else { "$native\preset\$preset" }
        [void](New-PatrickFolder $dir)
        [IO.File]::WriteAllText("$dir\settings.mode",$preset)
        @($preset,'upscaler_mode = native','pipeline_cache_dir = default') | Set-Content "$dir\settings.ini" -Encoding ASCII
        @('LARP_DISPLAY_MODE=borderless','LARP_BORDERLESS_EXACT=1','LARP_MESH_FAST_AMD=1',
          'LARP_PIPELINE_NO_HOLD=0','LARP_PIPELINE_WAIT_MS=0','LARP_KEEP_WORLD_LOAD=1',
          'LARP_AMBIENT_SHADE=0.5,0.6','LARP_QUAD_VARIANT_WAIT=1','LARP_DEFER_CACHED_COMPUTE=0',
          'LARP_CARD_TIMES=0') | Set-Content "$dir\user.env" -Encoding ASCII
        if ($preset -eq 'rdna1') { Add-Content "$dir\user.env" 'LARP_DYN_LOD=22,28,0.50,0.75' -Encoding ASCII }
    }
    $arguments = @{ Install=$install; HomeDir=$version; GameExe=$game; Capture='Off' }
    [IO.File]::WriteAllText("$gameFolder\fail",'block')
    try {
        Invoke-PatrickRelease @arguments -Action Play
        throw 'Blocked session was allowed.'
    } catch { if ($_.Exception.Message -notlike 'Pipeline preparation did not finish*') { throw } }
    [IO.File]::Delete("$gameFolder\fail")
    Assert-SessionTrace 'blocked'
    if ([IO.Directory]::Exists($live)) { throw 'Failed preload touched live saves.' }
    Invoke-PatrickRelease @arguments -Action Preload
    Invoke-PatrickRelease @arguments -Action Preload
    Assert-SessionTrace 'blocked,warm-rdna1'
    if ([IO.Directory]::Exists($live)) { throw 'Settings preload touched live saves.' }
    Invoke-PatrickRelease @arguments -Action Play
    Assert-SessionTrace 'blocked,warm-rdna1,play-rdna1'
    if ([IO.File]::ReadAllText("$live\storage\slot") -cne 'original+rdna1') { throw 'Bad first import.' }
    Invoke-PatrickRelease @arguments -Action Play -Preset stock_s -Display windowed
    Invoke-PatrickRelease @arguments -Action Play -Preset stock_x -Scale Quality
    if ([IO.File]::ReadAllText("$live\settings.ini") -cnotmatch 'upscaler_mode = quality') { throw 'Scale lost.' }
    Invoke-PatrickRelease @arguments -Action Play
    Assert-SessionTrace 'blocked,warm-rdna1,play-rdna1,warm-stock_s,play-stock_s,warm-stock_x,play-stock_x,play-rdna1'
    if ([IO.File]::ReadAllText("$live\storage\slot") -cne 'original+rdna1+stock_s+stock_x+rdna1' -or
        [IO.File]::ReadAllText("$live\saves\slot") -cne 'original' -or
        [IO.File]::ReadAllText("$live\settings.ini") -cnotmatch 'upscaler_mode = native' -or
        [IO.File]::ReadAllText("$legacy\settings.ini") -cne 'unwanted') { throw 'Settings or progress lost.' }
    $cacheReports = @(Get-ChildItem -LiteralPath $version -Recurse -Filter cache-after.json)
    if ($cacheReports.Count -ne 4) { throw 'Missing session reports.' }
    foreach ($file in $cacheReports) {
        $cache = [IO.File]::ReadAllText($file.FullName) | ConvertFrom-Json
        if (!$cache.Startup.WorldHeld -or $cache.Startup.WorldHostFailures -ne 0) { throw 'Missing world-load evidence.' }
        $profileName = [IO.File]::ReadAllText((Join-Path $file.DirectoryName 'profile.txt'))
        $expectedQuad = if ($profileName -eq 'rdna1') { 6 } else { 0 }
        $receipt = [IO.File]::ReadAllText((Join-Path $file.DirectoryName 'last-preload.json')) | ConvertFrom-Json
        if ($receipt.Result.QuadFallbacks -ne $expectedQuad -or $receipt.Result.HostFailures -ne 0 -or
            $cache.Startup.WorldQuadFallbacks -ne $expectedQuad) { throw "Missing quad fallback evidence for $profileName." }
    }
    # On a second, isolated installation Navi progress must take precedence.
    $second = New-PatrickFolder "$work\second"
    $oldSlot = New-PatrickFolder "$second\Patrick\UserData\data\7952987A\storage"
    $naviSlot = New-PatrickFolder "$second\Patrick\UserData\Navi\data\7952987A\storage"
    [IO.File]::WriteAllText("$oldSlot\slot",'previous')
    [IO.File]::WriteAllText("$naviSlot\slot",'recent')
    $imported = Open-PatrickLiveData "$second\1.0.3\UserData" $live
    if ([IO.File]::ReadAllText("$imported\7952987A\storage\slot") -ne 'recent' -or
        [IO.File]::ReadAllText("$oldSlot\slot") -ne 'previous' -or
        [IO.File]::ReadAllText("$naviSlot\slot") -ne 'recent') { throw 'Wrong save migration order.' }
    Write-Host 'Passed offline release sessions, failed preload, warm bypass, profile switching and one-time save import.'
} finally {
    if ([IO.Directory]::Exists($work)) { Remove-Item -LiteralPath $work -Recurse -Force }
}
