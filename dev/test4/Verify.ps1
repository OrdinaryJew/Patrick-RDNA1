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
    @('checkpoint="startup" shader_hits=24 shader_mis','ses=102 loaded_with_blob=900 made_without=17') | Set-Content "$runtime\logs\larp-demo.log"
    & "$PSScriptRoot\Audit.ps1" -Output "$runtime\logs"
    $r = Import-Csv "$runtime\logs\shader-summary.csv"
    if ($r.Preload -ne 'Finished' -or $r.Repeated -ne '1' -or $r.Invalid -ne '2' -or $r.Startup_shader_misses -ne '102') { throw "Shader report failed $r" }
    if (@(Get-TestCaches 4).Count -ne 2) { throw 'Cache isolation failed' }
} finally {
    $env:LOCALAPPDATA = $original
    if (Test-Path $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
