# Synthetic containers and reports only. Run with Windows PowerShell 5.1.
param([ValidateSet(4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=4)
$ErrorActionPreference = 'Stop'
$dir = "$PSScriptRoot\..\test$Generation"
$profiles = if ($Generation -ge 10) { @('PatrickUnified') } elseif ($Generation -eq 9) { 'PatrickFlow','PatrickTile','PatrickBoost' } elseif ($Generation -eq 8) { 'PatrickCore','PatrickLean','PatrickTune' } elseif ($Generation -eq 7) { 'NativeControl','PatrickMesh','PatrickRender' } elseif ($Generation -eq 6) { 'Continuity','Geometry','Performance' } elseif ($Generation -ge 5) { 'Foundation','Compute','Combined' } else { 'Replay','Fusion' }
$profiles = @($profiles)
$last = $profiles[-1]
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$root = Join-Path $env:TEMP ("Patrick Test$Generation " + [guid]::NewGuid())
$original = $env:LOCALAPPDATA
$priorNavi62 = $env:PATRICK_NAVI62
$global:LASTEXITCODE = 0
try {
    $env:LOCALAPPDATA = $root
    if ($Generation -eq 62) { $env:PATRICK_NAVI62='0' }
    . "$PSScriptRoot\..\test1\Storage.ps1"
    $runtime = "$root\Runtime"
    $game = "$root\Game files"
    [void][IO.Directory]::CreateDirectory("$runtime\logs")
    [void][IO.Directory]::CreateDirectory($game)
    Set-Content "$game\game.exe" 'mock'
    'supported' | Set-Content "$runtime\.patrick-test16-v080-candidate"
    if ($Generation -ge 10) { "patrick-1.0.2-test$Generation" | Set-Content "$runtime\VERSION.txt" }
    'fixture' | Set-Content "$runtime\BUILD-ID.txt"
    Add-Type -OutputAssembly "$runtime\vodka.exe" -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
public static class OfflineFixture {
    public static int Main(string[] args) {
        if (args.Length!=6 || args[0]!="prepare-shaders" || args[1]!="--console" ||
            args[2]!="series-s" || args[3]!="--prepare-mode" || args[4]!="full" ||
            !Directory.Exists(args[5]) || String.IsNullOrEmpty(Environment.GetEnvironmentVariable("PATRICK_VARIANTS"))) return 5;
        string trial = Environment.GetEnvironmentVariable("PATRICK_TRIAL");
        string profiles = Environment.GetEnvironmentVariable("LARP_SHADER_PROFILES") ?? "";
        string versionPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"VERSION.txt");
        string version = File.Exists(versionPath) ? File.ReadAllText(versionPath).Trim() : "";
        bool t14 = version=="patrick-1.0.2-test14" || version=="patrick-1.0.2-test15" || version=="patrick-1.0.2-test16" || version=="patrick-1.0.2-test17" || version=="patrick-1.0.2-test18" || version=="patrick-1.0.2-test19" || version=="patrick-1.0.2-test20" || version=="patrick-1.0.2-test21" || version=="patrick-1.0.2-test22" || version=="patrick-1.0.2-test23" || version=="patrick-1.0.2-test24" || version=="patrick-1.0.2-test25" || version=="patrick-1.0.2-test26" || version=="patrick-1.0.2-test27" || version=="patrick-1.0.2-test28" || version=="patrick-1.0.2-test29" || version=="patrick-1.0.2-test30" || version=="patrick-1.0.2-test31" || version=="patrick-1.0.2-test32" || version=="patrick-1.0.2-test33" || version=="patrick-1.0.2-test34" || version=="patrick-1.0.2-test35" || version=="patrick-1.0.2-test36" || version=="patrick-1.0.2-test37" || version=="patrick-1.0.2-test38" || version=="patrick-1.0.2-test39" || version=="patrick-1.0.2-test40" || version=="patrick-1.0.2-test41" || version=="patrick-1.0.2-test42" || version=="patrick-1.0.2-test43" || version=="patrick-1.0.2-test44" || version=="patrick-1.0.2-test45" || version=="patrick-1.0.2-test46" || version=="patrick-1.0.2-test47" || version=="patrick-1.0.2-test48" || version=="patrick-1.0.2-test49" || version=="patrick-1.0.2-test50" || version=="patrick-1.0.2-test51" || version=="patrick-1.0.2-test52" || version=="patrick-1.0.2-test53" || version=="patrick-1.0.2-test54" || version=="patrick-1.0.2-test55" || version=="patrick-1.0.2-test56" || version=="patrick-1.0.2-test57" || version=="patrick-1.0.2-test58" || version=="patrick-1.0.2-test59" || version=="patrick-1.0.2-test60" || version=="patrick-1.0.2-test61" || version=="patrick-1.0.2-test62";
        if(version=="patrick-1.0.2-test16" || version=="patrick-1.0.2-test17" || version=="patrick-1.0.2-test18" || version=="patrick-1.0.2-test19" || version=="patrick-1.0.2-test20" || version=="patrick-1.0.2-test21" || version=="patrick-1.0.2-test22" || version=="patrick-1.0.2-test23" || version=="patrick-1.0.2-test24" || version=="patrick-1.0.2-test25" || version=="patrick-1.0.2-test26" || version=="patrick-1.0.2-test27" || version=="patrick-1.0.2-test28" || version=="patrick-1.0.2-test29" || version=="patrick-1.0.2-test30" || version=="patrick-1.0.2-test31" || version=="patrick-1.0.2-test32" || version=="patrick-1.0.2-test33" || version=="patrick-1.0.2-test34" || version=="patrick-1.0.2-test35" || version=="patrick-1.0.2-test36" || version=="patrick-1.0.2-test37" || version=="patrick-1.0.2-test38" || version=="patrick-1.0.2-test39" || version=="patrick-1.0.2-test40" || version=="patrick-1.0.2-test41" || version=="patrick-1.0.2-test42" || version=="patrick-1.0.2-test43" || version=="patrick-1.0.2-test44" || version=="patrick-1.0.2-test45" || version=="patrick-1.0.2-test46" || version=="patrick-1.0.2-test47" || version=="patrick-1.0.2-test48" || version=="patrick-1.0.2-test49" || version=="patrick-1.0.2-test50" || version=="patrick-1.0.2-test51" || version=="patrick-1.0.2-test52" || version=="patrick-1.0.2-test53" || version=="patrick-1.0.2-test54" || version=="patrick-1.0.2-test55" || version=="patrick-1.0.2-test56" || version=="patrick-1.0.2-test57" || version=="patrick-1.0.2-test58" || version=="patrick-1.0.2-test59" || version=="patrick-1.0.2-test60" || version=="patrick-1.0.2-test61" || version=="patrick-1.0.2-test62") {
            string assets=Environment.GetEnvironmentVariable("PATRICK_ASSET_CACHE");
            if (!Directory.Exists(assets) || Path.GetFileName(assets)!="PatrickLayouts16") return 16;
            // Windows TEMP can use either an 8.3 alias or the full profile path.
            string parent=Path.GetDirectoryName(Path.GetFullPath(assets));
            string audit=Environment.GetEnvironmentVariable("PATRICK_ASSET_REPORT");
            string pairs=Environment.GetEnvironmentVariable("PATRICK_PAIRS16");
            if (String.IsNullOrEmpty(audit) || !String.Equals(Path.GetFullPath(audit),
                Path.Combine(parent,"patrick-assets16.csv"),StringComparison.OrdinalIgnoreCase)) return 17;
            if (!File.Exists(pairs) || !String.Equals(Path.GetFullPath(pairs),
                Path.Combine(parent,"patrick-pairs16.csv"),StringComparison.OrdinalIgnoreCase)) return 18;
            if (version=="patrick-1.0.2-test17" || version=="patrick-1.0.2-test18" || version=="patrick-1.0.2-test19" || version=="patrick-1.0.2-test20" || version=="patrick-1.0.2-test21" || version=="patrick-1.0.2-test22" || version=="patrick-1.0.2-test23" || version=="patrick-1.0.2-test24" || version=="patrick-1.0.2-test25" || version=="patrick-1.0.2-test26" || version=="patrick-1.0.2-test27" || version=="patrick-1.0.2-test28" || version=="patrick-1.0.2-test29" || version=="patrick-1.0.2-test30" || version=="patrick-1.0.2-test31" || version=="patrick-1.0.2-test32" || version=="patrick-1.0.2-test33" || version=="patrick-1.0.2-test34" || version=="patrick-1.0.2-test35" || version=="patrick-1.0.2-test36" || version=="patrick-1.0.2-test37" || version=="patrick-1.0.2-test38" || version=="patrick-1.0.2-test39" || version=="patrick-1.0.2-test40" || version=="patrick-1.0.2-test41" || version=="patrick-1.0.2-test42" || version=="patrick-1.0.2-test43" || version=="patrick-1.0.2-test44" || version=="patrick-1.0.2-test45" || version=="patrick-1.0.2-test46" || version=="patrick-1.0.2-test47" || version=="patrick-1.0.2-test48" || version=="patrick-1.0.2-test49" || version=="patrick-1.0.2-test50" || version=="patrick-1.0.2-test51" || version=="patrick-1.0.2-test52" || version=="patrick-1.0.2-test53" || version=="patrick-1.0.2-test54" || version=="patrick-1.0.2-test55" || version=="patrick-1.0.2-test56" || version=="patrick-1.0.2-test57" || version=="patrick-1.0.2-test58" || version=="patrick-1.0.2-test59" || version=="patrick-1.0.2-test60" || version=="patrick-1.0.2-test61" || version=="patrick-1.0.2-test62") {
                if (version=="patrick-1.0.2-test18" || version=="patrick-1.0.2-test19" || version=="patrick-1.0.2-test20" || version=="patrick-1.0.2-test21" || version=="patrick-1.0.2-test22" || version=="patrick-1.0.2-test23" || version=="patrick-1.0.2-test24" || version=="patrick-1.0.2-test25" || version=="patrick-1.0.2-test26" || version=="patrick-1.0.2-test27" || version=="patrick-1.0.2-test28" || version=="patrick-1.0.2-test29" || version=="patrick-1.0.2-test30" || version=="patrick-1.0.2-test31" || version=="patrick-1.0.2-test32" || version=="patrick-1.0.2-test33" || version=="patrick-1.0.2-test34" || version=="patrick-1.0.2-test35" || version=="patrick-1.0.2-test36" || version=="patrick-1.0.2-test37" || version=="patrick-1.0.2-test38" || version=="patrick-1.0.2-test39" || version=="patrick-1.0.2-test40" || version=="patrick-1.0.2-test41" || version=="patrick-1.0.2-test42" || version=="patrick-1.0.2-test43" || version=="patrick-1.0.2-test44" || version=="patrick-1.0.2-test45" || version=="patrick-1.0.2-test46" || version=="patrick-1.0.2-test47" || version=="patrick-1.0.2-test48" || version=="patrick-1.0.2-test49" || version=="patrick-1.0.2-test50" || version=="patrick-1.0.2-test51" || version=="patrick-1.0.2-test52" || version=="patrick-1.0.2-test53" || version=="patrick-1.0.2-test54" || version=="patrick-1.0.2-test55" || version=="patrick-1.0.2-test56" || version=="patrick-1.0.2-test57" || version=="patrick-1.0.2-test58" || version=="patrick-1.0.2-test59" || version=="patrick-1.0.2-test60" || version=="patrick-1.0.2-test61" || version=="patrick-1.0.2-test62") {
                    Directory.CreateDirectory(Path.Combine(assets,"ab"));
                    File.WriteAllText(Path.Combine(assets,"ab",new string('1',62)),new string('x',64));
                    File.WriteAllText(Path.Combine(assets,"log.txt"),"ignore unrelated metadata");
                } else File.WriteAllText(Path.Combine(assets,"fixture.bin"),"fixture");
                Console.WriteLine("Patrick compute17 shader=39f0e9aeb156a61c wave=32 fields=1 dxil_bytes=64");
                Console.WriteLine("Patrick render17 compact_readers=1 fallback=0 retained_bytes=128");
            }
            Console.WriteLine("Patrick assets16 candidates=2 created=1 reused=0");
        }
        if (t14 && !profiles.Contains("915ed81ea580a276=balancedsinkremat")) return 15;
        if (trial.StartsWith("Patrick") || trial=="NativeControl") {
            bool t62=version=="patrick-1.0.2-test62";
            bool fsr=t62 && Environment.GetEnvironmentVariable("PATRICK_NAVI62")=="1";
            if ((Environment.GetEnvironmentVariable("LARP_RENDER_SCALE") ?? "")!=(fsr ? "" : "1/1") ||
                Environment.GetEnvironmentVariable("LARP_UPSCALER")!=(fsr ? "fsr" : "off")) return 12;
            if (Environment.GetEnvironmentVariable("LARP_UPSCALER_SCALE")!=(fsr ? "0.6666667" : "1.0") ||
                profiles.Split(',').Length!=(trial=="PatrickBoost" ? 8 : (t14 ? 9 : 5))) return 10;
            if (t62 && (Environment.GetEnvironmentVariable("LARP_FRAME_GENERATION")!="off" ||
                Environment.GetEnvironmentVariable("LARP_AMBIENT")!="0.60" ||
                Environment.GetEnvironmentVariable("LARP_AMBIENT_CHROMA_SCRUB")!="1" ||
                Environment.GetEnvironmentVariable("LARP_AMBIENT_AO_TAPS")!="8" ||
                Environment.GetEnvironmentVariable("LARP_AMBIENT_PROBE_GRID")!="64" ||
                Environment.GetEnvironmentVariable("LARP_AMBIENT_SHADE")!="0.70,0.6")) return 62;
            if (profiles.Contains("df11dcd012cd7382=balancedremat")!=(trial=="PatrickBoost")) return 14;
            if (profiles.Contains("39f0e9aeb156a61c=balancedsinkrematwide")!=(trial=="PatrickRender")) return 11;
        }
        if (trial=="PatrickCore" || trial=="PatrickLean" || trial=="PatrickTune" || trial=="PatrickFlow" || trial=="PatrickTile" || trial=="PatrickBoost" || trial=="PatrickUnified") {
            if (Environment.GetEnvironmentVariable("LARP_KEEP_GRAPHICS_PIPELINES")!="off" ||
                Environment.GetEnvironmentVariable("LARP_AMBIENT_COHERENT_GATHER")!="1" ||
                !profiles.Contains("39f0e9aeb156a61c="+(trial=="PatrickTune" ? "balanced," : (t14 || version=="patrick-1.0.2-test13" ? "balancedsinkremat," : "balancedremat,")))) return 13;
            Console.WriteLine("Patrick local containers=10 mesh_variants=6 mesh_skipped=0");
        }
        if (trial=="Foundation" && profiles.Length!=0) return 6;
        if ((trial=="Compute" || trial=="Combined") && (profiles.Split(',').Length!=5 ||
            !profiles.Contains("22f4971293b8fdcc=balancedremat"))) return 7;
        if ((trial=="Continuity" || trial=="Geometry") && profiles.Split(',').Length!=5) return 8;
        if (trial=="Performance" && (profiles.Split(',').Length!=8 || !profiles.Contains("8bbcbda6008eaa37=balancedremat"))) return 9;
        Console.WriteLine("Patrick coverage requested=3 matched=2 unseen=1 depth_ready=1 depth_skipped=0");
        Console.WriteLine("containers   scanning for shaders (files scanned: 4, unique shaders: 2, processed: 1)");
        System.Threading.Thread.Sleep(1300);
        Console.WriteLine("PROGRESS 1/2");
        System.Threading.Thread.Sleep(1100);
        Console.WriteLine("Patrick variants ready=1 failed=0 driver_failed=0 deferred=0 unsupported=1 skipped=0");
        Console.WriteLine("prepared     2/2 shaders (2 cached, 1 newly translated, 1 pipelines, 0 skipped)");
        return 0;
    }
}
'@
    @("ExeSHA256=$((Get-FileHash "$runtime\vodka.exe").Hash)",'BuildId=fixture') | Set-Content "$runtime\test16-runtime-build.txt"
    @'
param($Console,$ShadowMode,$GameExe,$StreamBudget,$CardBudget,$DisplayMode)
"$env:LARP_UPSCALER|$env:LARP_RENDER_SCALE|$env:LARP_UPSCALER_SCALE" | Set-Content "$PSScriptRoot\display.txt"
"$env:LARP_AMBIENT|$env:LARP_AMBIENT_CHROMA_SCRUB|$env:LARP_AMBIENT_AO_TAPS|$env:LARP_AMBIENT_PROBE_GRID|$env:LARP_AMBIENT_SHADE|$env:LARP_FRAME_GENERATION" | Set-Content "$PSScriptRoot\lighting.txt"
"policy=$env:LARP_SHADER_PROFILES" | Set-Content "$PSScriptRoot\policy.txt"
"$env:PATRICK_ASSET_REPORT" | Set-Content "$PSScriptRoot\audit-setting.txt"
"Cache=$env:PATRICK_ASSET_CACHE" | Set-Content "$PSScriptRoot\layout-setting.txt"
@($env:PATRICK_TRIAL,$env:LARP_RESOLUTION,$env:LARP_CARD_TIMES,$env:LARP_INDIRECT_ADAPTIVE_SPLIT,
$env:PATRICK_MISS_LOG,$env:PATRICK_MARKER_FILE) -join '|' | Set-Content "$PSScriptRoot\probe.txt"
'@ | Set-Content "$runtime\Launch-LARP-NoMesh.ps1"
    foreach ($name in $profiles) {
        $cache = New-TestCache "0123456789ab-$name" -Generation $Generation
        $args4 = @{RuntimeRoot=$runtime; GameExe="$game\game.exe"; ReleaseUserDataRoot="$root\UserData"; Trial=$name; TestCache=$cache; ProfileGpu=$true}
        if ($Generation -ge 16) { '0011223344556677,8899aabbccddeeff' | Set-Content "$cache\patrick-pairs16.csv" -Encoding ASCII }
        & "$repo\Run-Patrick-Test16.ps1" @args4 -PrepareShaders
        if (!(Test-Path "$cache\patrick-preload.txt")) { throw 'Missing preload record' }
        & "$repo\Run-Patrick-Test16.ps1" @args4
        if ($Generation -eq 62) {
            $lighting62='0.60|1|8|64|0.70,0.6|off'
            if ((Get-Content "$runtime\display.txt") -ne 'off|1/1|1.0' -or
                (Get-Content "$runtime\lighting.txt") -ne $lighting62) { throw 'Test 62 native settings changed' }
            try {
                $env:PATRICK_NAVI62='1'
                & "$repo\Run-Patrick-Test16.ps1" @args4 -PrepareShaders
                & "$repo\Run-Patrick-Test16.ps1" @args4
                if ((Get-Content "$runtime\display.txt") -ne 'fsr||0.6666667' -or
                    (Get-Content "$runtime\lighting.txt") -ne $lighting62) { throw 'Test 62 FSR settings changed' }
            } finally { $env:PATRICK_NAVI62='0' }
        }
        if ($Generation -ge 16) {
            if ((Get-Content "$runtime\audit-setting.txt") -ne "$runtime\logs\native.assets.csv") { throw 'No diagnostic audit path' }
            if ((Get-Content "$runtime\layout-setting.txt") -ne "Cache=$cache\PatrickLayouts16") { throw 'Launch did not receive the preload layout cache' }
            if (!(Select-String -Path "$cache\patrick-preload.txt" -Pattern '^Patrick assets16 candidates=2 created=1 reused=0')) {
                throw 'Missing layout generation metrics'
            }
            if ($Generation -ge 17) {
                $metrics=Get-Content "$cache\patrick-preload.txt"
                if (!($metrics -match '^Patrick compute17 shader=39f0') -or !($metrics -match '^Patrick render17 compact_readers=1')) {
                    throw 'Missing Test 17 preload counters'
                }
                $fixture=if ($Generation -ge 18) { "$cache\PatrickLayouts16\ab\$('1'*62)" } else { "$cache\PatrickLayouts16\fixture.bin" }
                Remove-Item -LiteralPath $fixture
                & "$repo\Run-Patrick-Test16.ps1" @args4
                if ((Get-Content "$runtime\layout-setting.txt") -ne 'Cache=') { throw 'Empty Test 17 cache was activated' }
                ('f'*64) | Set-Content -LiteralPath $fixture
            }
            $before=[Environment]::GetEnvironmentVariable('PATRICK_ASSET16_DISABLE','Process')
            try {
                $env:PATRICK_ASSET16_DISABLE='1'
                & "$repo\Run-Patrick-Test16.ps1" @args4
                if ((Get-Content "$runtime\layout-setting.txt") -ne 'Cache=' -or !(Test-Path "$cache\PatrickLayouts16")) {
                    throw 'Comparison drive changed or exposed the layout cache'
                }
            } finally {
                [Environment]::SetEnvironmentVariable('PATRICK_ASSET16_DISABLE',$before,'Process')
            }
        }
        if ($Generation -ge 5) {
            $policy = Get-Content "$runtime\policy.txt" -Raw
            if (($policy -match '39f0e9aeb156a61c=balancedsinkremat,') -ne ($Generation -ge 13)) { throw 'Unexpected compute policy' }
            if (($policy -match '22f4971293b8fdcc=balanced(remat|sinkrematwide)') -ne ($name -ne 'Foundation')) { throw 'Shader policy mismatch' }
        }
        if ($name -eq 'NativeControl') {
            if ((Get-Content "$runtime\display.txt") -ne 'off|1/1|1.0') { throw 'Native scale lost' }
            & "$repo\Run-Patrick-Test16.ps1" @args4 -StartupCheck
            if ((Get-Content "$runtime\display.txt") -ne 'fsr||') { throw 'Startup display settings changed' }
        }
        $split = [int]($name -ne 'Replay')
        if ((Get-Content "$runtime\probe.txt") -ne "$name|1920x1080|1|$split|$runtime\logs\shader-misses.csv|") { throw 'Wrong profile settings' }
    }
    $key = 'a'*64
    @("$key,1","$key,1","$key,9","incorrect") | Set-Content "$runtime\logs\shader-misses.csv"
    & "$PSScriptRoot\History.ps1" -Runtime $runtime -Cache $cache
    "$key,3" | Add-Content "$runtime\logs\shader-misses.csv"
    & "$PSScriptRoot\History.ps1" -Runtime $runtime -Cache $cache
    if (@(Get-Content "$cache\patrick-variants.csv").Count -ne 2) { throw 'Variant history failed' }
    Copy-Item "$cache\patrick-preload.txt" "$runtime\logs"
    @('checkpoint="startup" shader_hits=24 shader_mis','ses=102 loaded_with_blob=900 made_without=17','2026-12-23T01:28:38.88Z startup queue drained, switching to steady workers made=95207 skipped_with_blob=82330 preload_ram_skipped=0','2026-12-23T01:28:39.12Z checkpoint="render phases" shader_misses=130','2026-12-23T01:28:40.12Z render phases are built queued_at_its_start=100 ms=3500','pipeline cache entries 60627, pipeline cache entries 83495 (+22868)') | Set-Content "$runtime\logs\larp-demo.log"
    @('Misses=105','WithoutBlob=7','WaitMs=4000','WorldMisses=140') | Set-Content "$runtime\logs\patrick-previous.txt"
    & "$PSScriptRoot\Audit.ps1" -Output "$runtime\logs"
    $r = Import-Csv "$runtime\logs\shader-summary.csv"
    if ($r.LargestPipelineSampleIncrease -ne '22868' -or $r.WorldWaitChangeMs -ne '-500' -or $r.WorldMissChange -ne '-10' -or $r.Added_shader_misses -ne '28' -or $r.WorldWaitMs -ne '3500' -or $r.UnseenVariants -ne '1') { throw 'World preload accounting failed' }
    if ($r.StartupMissChange -ne '-3' -or $r.Preload -ne 'Finished' -or $r.Repeated -ne '1' -or $r.Invalid -ne '2' -or $r.Startup_shader_misses -ne '102' -or $r.Queue_preload_ram_skipped -ne '0') { throw "Shader report failed $r" }
    if ($Generation -ge 5 -and $Generation -lt 8) {
        $target = Join-Path (Get-TestCacheRoot $Generation) "0123456789ab-$($profiles[0])"
        $unrelated = New-TestCache "9876543210ab-$($profiles[1])" -Generation $Generation
        "$key,0" | Set-Content "$unrelated\patrick-variants.csv"
        foreach ($n in 1,2) {
            & "$dir\Seed.ps1" -Cache $target -Prefix '0123456789ab' -Folder $root
            if ((@(Get-Content "$target\patrick-variants.csv" | Sort-Object) -join '/') -ne "$key,1/$key,3") { throw 'History merge crossed builds or lost a variant' }
        }
        if ((Get-Content "$target\patrick-seed.txt") -notcontains 'SeedUnique=2') { throw 'Seed count mismatch' }
        if (Test-Path "$target\shader-misses.csv") { throw 'Unexpected cache file' }
    }
    if (@(Get-TestCaches $Generation | Where-Object Path -like '*0123456789ab-*').Count -ne $profiles.Count) { throw 'Cache isolation failed' }
    if ($Generation -ge 8) { & "$dir\Verify.ps1" -Root $root; return }
    if ($Generation -eq 4) {
        $old = New-TestCache 'fedcba987654-Retired' -Generation 4
        $wrong = New-TestCache 'fedcba987654-Other' -Generation 4
        [IO.File]::WriteAllText("$wrong\.patrick-cache",'Patrick-102-T5/fedcba987654-Other')
        $owned = @(Get-TestCaches 4 | ForEach-Object { Split-Path -Leaf $_.Path })
        if ('fedcba987654-Retired' -notin $owned -or 'fedcba987654-Other' -in $owned) { throw "Retired profile ownership check failed for $owned" }
    }
    # Verify the same schema under both capture modes. An unprofiled T4
    # retains the counters, unlike an unprofiled T3.
    $out = "$root\Patrick 1.0.2 T$Generation - $last - Driving - fixture"
    $part = "$out\Manual01-1"
    [void][IO.Directory]::CreateDirectory($part)
    # Isolate fixture identity from the candidate archive. The real
    # manifest is checked independently by the staging matrix.
    if ($Generation -eq 7) {
        $demo = "$root\dev\test7"
        [void][IO.Directory]::CreateDirectory($demo)
        Copy-Item "$dir\Compare.ps1" $demo
        foreach ($n in 2,3) {
            $helper = "$root\dev\test$n"
            [void][IO.Directory]::CreateDirectory($helper)
            Copy-Item "$repo\dev\test$n\Compare.ps1" $helper
        }
        @{commit=('7'*40)} | ConvertTo-Json | Set-Content "$demo\build.json"
        $comparison = "$demo\Compare.ps1"
        $pin = Get-Content "$demo\build.json" -Raw | ConvertFrom-Json
    } else {
        $comparison = "$dir\Compare.ps1"
        $pin = Get-Content "$dir\build.json" -Raw | ConvertFrom-Json
    }
    $meta = @("Generation=$Generation","Trial=$last",'Scene=Driving',"Native=$($pin.commit)",'ReportVersion=2','TraceBindings=False','CoarseGpu=False')
    $size = if ($Generation -eq 7) { "1920x1080" } else { "1280x720" }
    "title's own renders at $size of a 1920x1080 output" | Set-Content "$out\larp-fixture.log"
    if ($Generation -eq 7) {
        "Patrick Test 7 native sizing from first query" | Add-Content "$out\larp-fixture.log"
    }
    @('CaptureStartUTC=1970-01-01T00:00:01Z','CaptureEndUTC=1970-01-01T00:05:01Z','RequestedSeconds=300','Scene=Manual01') | Set-Content "$part\capture-clock.txt"
    @('Complete,AverageFPS,ObservedSec,SampledSeconds','True,12.34,299.9,286') | Set-Content "$part\scene-summary.csv"
    @('PresentMonExit=0','ForcedStop=False') | Set-Content "$out\capture-status.txt"
    'utc_ms,pid,working_set_bytes,private_bytes,obs_open,process_cpu_ms' | Set-Content "$out\process-memory.csv"
    1..300 | ForEach-Object { "$($_*1000),42,3145728,4194304,0,$($_*2000)" } | Add-Content "$out\process-memory.csv"
    'utc_ms,elapsed_us,native_present_ok_total,generated_present_ok_total,present_nonzero_total,surface_targets_total,ring_slots,batch_limit,spare_conflict_total,shader_hits_total,gfx_views_saved_total,shader_misses_total,mesh_shared_unavailable_total,calls_22f4_total,groups_22f4_total' | Set-Content "$out\native.csv"
    1..300 | ForEach-Object { "$($_*1000),$($_*1000000),$_,0,0,0,16,16,0,$($_*4),$($_*2),$_,0,$_,$($_*32)" } | Add-Content "$out\native.csv"
    if ($Generation -ge 6) {
        $names = 'mesh_unbound','mesh_pending','mesh_terminal','mesh_amd_policy','mesh_late_ready','mesh_recovered',
            'mesh_poll_us','mesh_missed_groups','mesh_missed_depth','mesh_missed_color','mesh_prewarm','mesh_queued','mesh_building','mesh_idle'
        $rows = Import-Csv "$out\native.csv"
        foreach ($row in $rows) {
            foreach ($field in $names) {
                $value = if ($field -in 'mesh_pending','mesh_recovered','mesh_building') { $row.native_present_ok_total } else { 0 }
                Add-Member -InputObject $row -NotePropertyName ($field+'_total') -NotePropertyValue $value
            }
        }
        $rows | Export-Csv "$out\native.csv" -NoTypeInformation
    }
    @('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
        '1000000,1,mesh emulation raster,8,1,1','300000000,299,mesh emulation raster,9,1,1') | Set-Content "$out\native.phases.csv"
    if ($Generation -eq 7) {
        $hash = '12345678123456781234567812345678'
        @("Patrick pipeline segment=0 us=1500000 phase=begin key=$hash",
          "Patrick pipeline segment=1 us=2000000 phase=bind key=$hash",
          "Patrick pipeline segment=1 us=2005000 phase=begin key=$hash",
          "Patrick pipeline segment=1 us=2012500 phase=complete key=$hash",
          "Patrick pipeline segment=1 us=301000000 phase=ready_at_use key=$hash") | Add-Content "$out\larp-fixture.log"
    }
    foreach ($profiled in $false,$true) {
        ($meta + "ProfileGpu=$profiled") | Set-Content "$out\active-profile.txt"
        & "$PSScriptRoot\..\test3\Analyze.ps1" -Output $out
        $w = Import-Csv "$part\workload-summary.csv"
        if ($Generation -ge 6 -and ($w.MeshResidual -ne '0' -or $w.mesh_recovered -ne '299')) { throw 'Mesh decision accounting failed' }
        if ($w.Checks -ne 'OK' -or $w.gfx_views_saved_per_frame -ne '2' -or $w.shader_misses -ne '299') { throw "Counter accounting $w" }
        if ($Generation -ge 5 -and $w.groups_22f4_per_call -ne '32') { throw 'Dispatch accounting failed' }
        if ($Generation -eq 7) {
            & "$dir\Analyze.ps1" -Output $out
            $timeline = Import-Csv "$part\pipeline-lifecycle.csv"
            if ([double]$timeline.BindToBeginMs -ne 5 -or [double]$timeline.BuildMs -ne 7.5 -or $timeline.ReadyAtUseUs) { throw 'Pipeline segment boundaries failed' }
            if ((Import-Csv "$out\test7-summary.csv").Status -ne 'Review') { throw 'Missing VRAM data accepted' }
        }
        $result = @(& $comparison -Folder $root -Clean:(!$profiled))
        if ($result.Count -ne 1 -or $result[0].Trial -ne $last) { throw "Missing T$Generation segment $profiled" }
        if ($Generation -ge 6 -and $result[0].Recovered -ne '299') { throw 'Comparison lost mesh outcomes' }
        if ($Generation -ge 5 -and [math]::Abs([double]$result[0].MsAbove50 - 31.04) -gt 0.01) { throw 'Frame budget check failed' }
        if (@(& $comparison -Folder $root -Clean:$profiled).Count) { throw 'Cross-mode result' }
    }
    if ($Generation -eq 7) {
        ($meta + "ProfileGpu=False") | Set-Content "$out\active-profile.txt"
        $w.indirect_records_clipped = '0'
        $w | Export-Csv "$part\workload-summary.csv" -NoTypeInformation
        @('Complete,AverageFPS,ObservedSec,SampledSeconds,MinHeadroomMiB,Worst30sFPS','True,21,300,298,1030,20') | Set-Content "$part\scene-summary.csv"
        $windows = 0..29 | ForEach-Object { [pscustomobject]@{StartSecond=$_*10;Complete='True';FPS=21} }
        $windows | Export-Csv "$part\frame-windows.csv" -NoTypeInformation
        & "$dir\Analyze.ps1" -Output $out
        if ((Import-Csv "$out\test7-summary.csv").Status -notlike 'Meets measured*') { throw 'Valid clean segment rejected' }
        $windows[12].FPS = 19
        $windows | Export-Csv "$part\frame-windows.csv" -NoTypeInformation
        & "$dir\Analyze.ps1" -Output $out
        if ((Import-Csv "$out\test7-summary.csv").Status -ne 'Below target') { throw 'Slow ten seconds overlooked' }
        ($meta + "ProfileGpu=True") | Set-Content "$out\active-profile.txt"
        $sessionLines = Get-Content "$out\larp-fixture.log"
        @("title's own renders at 1280x720 of a 1920x1080 output") + $sessionLines | Set-Content "$out\larp-fixture.log"
        & "$dir\Analyze.ps1" -Output $out
        if ((Import-Csv "$out\test7-summary.csv").Status -ne 'Check resolution' -or @(& $comparison -Folder $root).Count) { throw 'Mixed render sizes accepted' }
        $observed = Import-Csv "$out\resolution.csv"
        if ($observed.FirstInternal -ne '1280x720' -or $observed.FirstQueryPin -ne 'True') { throw 'Initial render size was lost' }
        'larp: unhandled exception 0xc0000005 at larp-image-example.dll+0xbfb84c (read 0xc)' | Add-Content "$out\larp-fixture.log"
        & "$dir\Analyze.ps1" -Output $out
        if (!(Select-String -Path "$out\status.txt" -SimpleMatch 'EXCEPTION: 0xc0000005')) { throw 'Crash signature lost' }
    }
} finally {
    if ($Generation -eq 62) { [Environment]::SetEnvironmentVariable('PATRICK_NAVI62',$priorNavi62,'Process') }
    $env:LOCALAPPDATA = $original
    if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
