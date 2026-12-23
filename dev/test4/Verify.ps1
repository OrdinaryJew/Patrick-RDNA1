# Synthetic containers and reports only. Run with Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$root = Join-Path $env:TEMP ("Patrick Test4 " + [guid]::NewGuid())
$original = $env:LOCALAPPDATA
$global:LASTEXITCODE = 0
try {
    $env:LOCALAPPDATA = $root
    . "$PSScriptRoot\..\test1\Storage.ps1"
    $runtime = "$root\Runtime"
    $game = "$root\Game files"
    [void][IO.Directory]::CreateDirectory("$runtime\logs")
    [void][IO.Directory]::CreateDirectory($game)
    Set-Content "$game\game.exe" 'mock'
    'supported' | Set-Content "$runtime\.patrick-test16-v080-candidate"
    'fixture' | Set-Content "$runtime\BUILD-ID.txt"
    Add-Type -OutputAssembly "$runtime\vodka.exe" -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
public static class OfflineFixture {
    public static int Main(string[] args) {
        if (args.Length!=6 || args[0]!="prepare-shaders" || args[1]!="--console" ||
            args[2]!="series-s" || args[3]!="--prepare-mode" || args[4]!="full" ||
            !Directory.Exists(args[5]) || String.IsNullOrEmpty(Environment.GetEnvironmentVariable("PATRICK_VARIANTS"))) return 5;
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
@($env:PATRICK_TRIAL,$env:LARP_RESOLUTION,$env:LARP_CARD_TIMES,$env:LARP_INDIRECT_ADAPTIVE_SPLIT,
$env:PATRICK_MISS_LOG,$env:PATRICK_MARKER_FILE) -join '|' | Set-Content "$PSScriptRoot\probe.txt"
'@ | Set-Content "$runtime\Launch-LARP-NoMesh.ps1"
    foreach ($name in 'Replay','Fusion') {
        $cache = New-TestCache "0123456789ab-$name" -Generation 4
        $args4 = @{RuntimeRoot=$runtime; GameExe="$game\game.exe"; ReleaseUserDataRoot="$root\UserData"; Trial=$name; TestCache=$cache; ProfileGpu=$true}
        & "$repo\Run-Patrick-Test16.ps1" @args4 -PrepareShaders
        if (!(Test-Path "$cache\patrick-preload.txt")) { throw 'Missing preload record' }
        & "$repo\Run-Patrick-Test16.ps1" @args4
        $split = [int]($name -eq 'Fusion')
        if ((Get-Content "$runtime\probe.txt") -ne "$name|1920x1080|1|$split|$runtime\logs\shader-misses.csv|") { throw 'Wrong Test 4 settings' }
    }
    $key = 'a'*64
    @("$key,1","$key,1","$key,9","incorrect") | Set-Content "$runtime\logs\shader-misses.csv"
    & "$PSScriptRoot\History.ps1" -Runtime $runtime -Cache $cache
    "$key,3" | Add-Content "$runtime\logs\shader-misses.csv"
    & "$PSScriptRoot\History.ps1" -Runtime $runtime -Cache $cache
    if (@(Get-Content "$cache\patrick-variants.csv").Count -ne 2) { throw 'Variant history failed' }
    Copy-Item "$cache\patrick-preload.txt" "$runtime\logs"
    @('checkpoint="startup" shader_hits=24 shader_mis','ses=102 loaded_with_blob=900 made_without=17','2026-12-23T01:28:38.88Z startup queue drained, switching to steady workers made=95207 skipped_with_blob=82330 preload_ram_skipped=0','2026-12-23T01:28:39.12Z hello') | Set-Content "$runtime\logs\larp-demo.log"
    & "$PSScriptRoot\Audit.ps1" -Output "$runtime\logs"
    $r = Import-Csv "$runtime\logs\shader-summary.csv"
    if ($r.Preload -ne 'Finished' -or $r.Repeated -ne '1' -or $r.Invalid -ne '2' -or $r.Startup_shader_misses -ne '102' -or $r.Queue_preload_ram_skipped -ne '0') { throw "Shader report failed $r" }
    if (@(Get-TestCaches 4).Count -ne 2) { throw 'Cache isolation failed' }
    # Verify the same schema under both capture modes. An unprofiled T4
    # retains the counters, unlike an unprofiled T3.
    $out = "$root\Patrick 1.0.2 T4 - Fusion - Driving - fixture"
    $part = "$out\Manual01-1"
    [void][IO.Directory]::CreateDirectory($part)
    $pin = Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
    $meta = @('Generation=4','Trial=Fusion','Scene=Driving',"Native=$($pin.commit)",'ReportVersion=2','TraceBindings=False','CoarseGpu=False')
    "title's own renders at 1280x720 of a 1920x1080 output" | Set-Content "$out\larp-fixture.log"
    @('CaptureStartUTC=1970-01-01T00:00:01Z','CaptureEndUTC=1970-01-01T00:05:01Z','RequestedSeconds=300','Scene=Manual01') | Set-Content "$part\capture-clock.txt"
    @('Complete,AverageFPS,ObservedSec,SampledSeconds','True,12.34,299.9,286') | Set-Content "$part\scene-summary.csv"
    @('PresentMonExit=0','ForcedStop=False') | Set-Content "$out\capture-status.txt"
    'utc_ms,pid,working_set_bytes,private_bytes,obs_open,process_cpu_ms' | Set-Content "$out\process-memory.csv"
    1..300 | ForEach-Object { "$($_*1000),42,3145728,4194304,0,$($_*2000)" } | Add-Content "$out\process-memory.csv"
    'utc_ms,elapsed_us,native_present_ok_total,generated_present_ok_total,present_nonzero_total,surface_targets_total,ring_slots,batch_limit,spare_conflict_total,shader_hits_total,gfx_views_saved_total,shader_misses_total' | Set-Content "$out\native.csv"
    1..300 | ForEach-Object { "$($_*1000),$($_*1000000),$_,0,0,0,16,16,0,$($_*4),$($_*2),$_" } | Add-Content "$out\native.csv"
    @('elapsed_us,frames,phase,ms_per_frame,stretches_per_frame,longest_ms',
        '1000000,1,mesh emulation raster,8,1,1','300000000,299,mesh emulation raster,9,1,1') | Set-Content "$out\native.phases.csv"
    foreach ($profiled in $false,$true) {
        ($meta + "ProfileGpu=$profiled") | Set-Content "$out\active-profile.txt"
        & "$PSScriptRoot\..\test3\Analyze.ps1" -Output $out
        $w = Import-Csv "$part\workload-summary.csv"
        if ($w.Checks -ne 'OK' -or $w.gfx_views_saved_per_frame -ne '2' -or $w.shader_misses -ne '299') { throw "T4 counter accounting $w" }
        $result = @(& "$PSScriptRoot\Compare.ps1" -Folder $root -Clean:(!$profiled))
        if ($result.Count -ne 1 -or $result[0].Trial -ne 'Fusion') { throw "Missing T4 segment $profiled" }
        if (@(& "$PSScriptRoot\Compare.ps1" -Folder $root -Clean:$profiled).Count) { throw 'Cross-mode result' }
    }
} finally {
    $env:LOCALAPPDATA = $original
    if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
