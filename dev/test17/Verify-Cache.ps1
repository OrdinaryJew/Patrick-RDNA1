# Short PowerShell 5.1 check. No game, downloaded candidate, driver work or real save.
$ErrorActionPreference='Stop'
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$base = Join-Path $env:TEMP ('T17-'+[guid]::NewGuid().ToString('N').Substring(0,8))
$priorLocal=$env:LOCALAPPDATA
$priorFull=$env:PATRICK_T17_FULL_REPLAY
try {
    $env:LOCALAPPDATA="$base\local"
    $env:PATRICK_T17_FULL_REPLAY=$null
    $root="$base\repo"
    foreach ($file in 'dev\test17\Cache.ps1','dev\test17\CacheIndex.cs','dev\test17\Start.ps1','dev\test17\build.json',
        'dev\test1\Start.ps1','dev\test1\Storage.ps1','dev\test8\Cache.ps1','dev\test16\Assets.ps1',
        'dev\test16\build.json','Run-Patrick-Test16.ps1') {
        [void][IO.Directory]::CreateDirectory((Split-Path "$root\$file" -Parent))
        Copy-Item -LiteralPath "$repo\$file" -Destination "$root\$file"
    }
    $game="$base\game\fixture.exe"
    $save="$env:LOCALAPPDATA\Patrick\UserData\data\7952987A\storage"
    [void][IO.Directory]::CreateDirectory($save)
    [void][IO.Directory]::CreateDirectory("$base\game")
    'game' | Set-Content $game
    $game=(Get-Item -LiteralPath $game).FullName
    'save' | Set-Content "$save\slot"
    . "$root\dev\test1\Storage.ps1"
    . "$root\dev\test8\Cache.ps1"
    . "$root\dev\test16\Assets.ps1"
    . "$root\dev\test17\Cache.ps1"
    # Mock only the native boundary. The launcher's real checker parser,
    # inventory, generation selection, cleanup and repair routing run below.
    Add-Type -OutputAssembly "$root\dev\test1\fixture.exe" -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;

public static class FixtureCacheCheck17
{
    static int count;
    static readonly List<string> bad = new List<string>();

    static void Scan(string dir, string kind)
    {
        if (!Directory.Exists(dir)) return;
        if (kind == "shader")
            foreach (string file in Directory.GetFiles(dir))
                if (Regex.IsMatch(Path.GetFileName(file), @"^warmed-pipelines-v1-[0-9a-f]{64}\.bin$")) ++count;
        foreach (string shard in Directory.GetDirectories(dir)) {
            string prefix = Path.GetFileName(shard);
            if (!Regex.IsMatch(prefix, "^[0-9a-f]{2}$")) continue;
            foreach (string file in Directory.GetFiles(shard)) {
                string key = prefix + Path.GetFileName(file);
                if (!Regex.IsMatch(key, kind == "pipeline" ? "^[0-9a-f]{32}$" : "^[0-9a-f]{64}$")) continue;
                ++count;
                byte[] data = File.ReadAllBytes(file);
                if (data.Length <= 32 || data[0] == 99 ||
                    (kind == "pipeline" && Encoding.ASCII.GetString(data, 0, 8) != "VICBLOB1"))
                    bad.Add("PATRICK_BAD " + kind + " " + key);
            }
        }
    }

    public static int Main(string[] args)
    {
        if (args.Length != 2 || args[0] != "patrick-check-cache" || !Directory.Exists(args[1])) return 3;
        string root = args[1];
        Scan(Path.Combine(root, "shaders"), "shader");
        Scan(Path.Combine(root, "PatrickLayouts16"), "layout");
        Scan(Path.Combine(root, "pipelines", "blobs"), "pipeline");
        Console.WriteLine("PATRICK_CHECK 0 " + count);
        if (File.Exists(Path.Combine(root, "checker-failed")) || File.Exists(Path.Combine(root, "checker-malformed"))) {
            // Target a real, healthy file. Neither a failing exit code nor a
            // malformed report may authorize deleting it.
            Console.WriteLine("PATRICK_BAD shader ab" + new string('c', 62));
            bool failed = File.Exists(Path.Combine(root, "checker-failed"));
            Console.WriteLine("PATRICK_COMPLETE " + count + (failed ? " 1" : " ?"));
            return failed ? 7 : 0;
        }
        foreach (string line in bad) Console.WriteLine(line);
        Console.WriteLine("PATRICK_COMPLETE " + count + " " + bad.Count);
        return 0;
    }
}
'@
    $pin=Get-Content "$root\dev\test17\build.json" -Raw | ConvertFrom-Json
    $pin.commit='a'*40 # Keep the superseded Test 17 cache distinct, even before the new pin lands.
    $pin.exe_sha256=(Get-FileHash "$root\dev\test1\fixture.exe").Hash.ToLowerInvariant()
    $pin | ConvertTo-Json | Set-Content "$root\dev\test17\build.json"
    $parent=New-TestCache ($pin.commit.Substring(0,12)+'-PatrickUnified') -Generation 17
    $cache=New-PatrickGeneration $parent
    $shader="$cache\shaders\ab\$('c'*62)"
    $layout="$cache\PatrickLayouts16\de\$('f'*62)"
    $warmFile="warmed-pipelines-v1-$('0'*64).bin"
    $warm="$cache\shaders\$warmFile"
    $blob="$cache\pipelines\blobs\aa\$('d'*30)"
    foreach ($file in $shader,$layout,$warm,$blob) {
        [void][IO.Directory]::CreateDirectory((Split-Path $file -Parent))
        [IO.File]::WriteAllBytes($file,[byte[]]::new(128))
    }
    'first audit' | Set-Content "$cache\patrick-assets16.csv"
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=2 mesh_variants=1 mesh_skipped=1',
        'Patrick assets16 pairs=1 matched=1 meshes=1 pixels=1 indexed_ready=1 input_limit=0 bytes_written=128 report_failed=false standard_ready=1',
        'Patrick variants ready=1 failed=1 driver_failed=0 deferred=0 unsupported=1 skipped=1 failed_with_base=1',
        'pipelines    0 reused, 1 created','prepared     1/2 shaders (0 cached, 1 newly translated, 1 pipelines, 1 skipped)') |
        Set-Content "$cache\patrick-preload.txt"
    Set-PatrickGeneration $parent $cache
    $partial=New-PatrickGeneration $parent
    # The older driver cache has one usable key, a collision, an invalid file
    # and a capture. The next folder has a different driver and must stay put.
    $oldPin=Get-Content "$root\dev\test16\build.json" -Raw | ConvertFrom-Json
    $oldParent=New-TestCache ($oldPin.commit.Substring(0,12)+'-PatrickUnified') -Generation 16
    $old=New-PatrickGeneration $oldParent
    $other=New-PatrickGeneration $oldParent
    $header=[byte[]]::new(128)
    [Text.Encoding]::ASCII.GetBytes('VICBLOB1').CopyTo($header,0)
    [BitConverter]::GetBytes([long]96).CopyTo($header,8)
    [IO.File]::WriteAllBytes($blob,$header)
    $key="pipelines\blobs\ac\$('1'*30)"
    foreach ($donor in $old,$other) {
        [void][IO.Directory]::CreateDirectory("$donor\shaders")
        [void][IO.Directory]::CreateDirectory("$donor\pipelines\blobs\ac")
        [IO.File]::WriteAllBytes("$donor\$key",$header)
        Copy-Item -LiteralPath "$cache\patrick-preload.txt" -Destination $donor
    }
    [IO.File]::WriteAllBytes("$old\shaders\$warmFile",[byte[]]::new(128))
    [IO.File]::WriteAllBytes("$other\shaders\warmed-pipelines-v1-$('1'*64).bin",[byte[]](@(17)*128))
    $foreign="pipelines\blobs\ac\$('8'*30)"
    [IO.File]::WriteAllBytes("$other\$foreign",$header)
    [void][IO.Directory]::CreateDirectory("$old\pipelines\blobs\aa")
    [void][IO.Directory]::CreateDirectory("$old\pipelines\blobs-pix\ac")
    $capture="pipelines\blobs-pix\ac\$('3'*30)"
    $clash="$old\pipelines\blobs\aa\$('d'*30)"
    $bad="pipelines\blobs\ac\$('b'*30)"
    [IO.File]::WriteAllBytes("$old\$capture",$header)
    [IO.File]::WriteAllBytes($clash,$header)
    [IO.File]::WriteAllBytes("$old\$bad",[byte[]]::new(128))
    # The just-superseded Test 17 has a different translator stamp but its
    # replay histories remain useful. A non-cache sentinel must survive.
    $legacyParent=New-TestCache '25a47b05a72c-PatrickUnified' -Generation 17
    $legacy=New-PatrickGeneration $legacyParent
    $legacyShader="$legacy\shaders\92\$('2'*62)"
    $legacyLayout="$legacy\PatrickLayouts16\a3\$('b'*62)"
    foreach ($file in $legacyShader,$legacyLayout) {
        [void][IO.Directory]::CreateDirectory((Split-Path $file -Parent))
        [IO.File]::WriteAllBytes($file,[byte[]]::new(128))
    }
    [IO.File]::WriteAllBytes("$legacy\shaders\$warmFile",[byte[]]::new(128))
    'preserve' | Set-Content "$legacy\shaders\92\local-note.txt"
    [void][IO.Directory]::CreateDirectory("$legacy\pipelines")
    $history='created-shaders.bin','created-pipelines.bin','drawn-pipelines.txt','quad-pipelines.txt'
    foreach ($item in $history) { "record-$item" | Set-Content "$legacy\pipelines\$item" }
    Copy-Item -LiteralPath "$cache\patrick-preload.txt" -Destination $legacy
    Set-PatrickGeneration $legacyParent $legacy
    $expected=(Get-FileHash "$old\$key").Hash
    $original=(Get-FileHash $blob).Hash
    $start="$root\dev\test17\Start.ps1"
    $runs="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test17\Runs"
    # Stub only staging, package download and native work. Use the real PS launcher.
    @'
param($Runtime,$Installed,$Packages,$Pin,$CandidateZip,[switch]$BrowserFallback)
[void][IO.Directory]::CreateDirectory($Runtime)
Copy-Item -LiteralPath "$PSScriptRoot\fixture.exe" -Destination "$Runtime\vodka.exe"
'fixture' | Set-Content "$Runtime\BUILD-ID.txt"
'supported' | Set-Content "$Runtime\.patrick-test16-v080-candidate"
'patrick-1.0.2-test17' | Set-Content "$Runtime\VERSION.txt"
@("ExeSHA256=$((Get-FileHash "$Runtime\vodka.exe").Hash)",'BuildId=fixture') | Set-Content "$Runtime\test16-runtime-build.txt"
'param($Console,$ShadowMode,$GameExe,$DisplayMode)
"$env:LARP_CACHE_DIR|$env:LARP_LAZY_PIPELINES|$env:LARP_LAZY_DRAWN_REPLAY|$env:LARP_LAZY_COMPUTE|$env:LARP_PRELOAD_NO_DEPTH|$env:LARP_NO_HOLD|$env:LARP_WAIT_PIPELINES" | Set-Content "$PSScriptRoot\played.txt"' | Set-Content "$Runtime\Launch-LARP-NoMesh.ps1"
'@ | Set-Content "$root\dev\test1\Stage.ps1"
'param($Package,$PackageDirectory)
"fixture.exe"' | Set-Content "$root\Get-Patrick-Test16.ps1"
    @'
function Invoke-ShaderWarmup($Exe,$GameFolder,$Runtime,$Cache,$Name,$ConsoleMode) {
    if ($env:LARP_CACHE_DIR -eq $Cache -or $env:PATRICK_ASSET_REPORT -ne "$Cache\patrick-assets16.csv" -or
        (Test-Path $env:PATRICK_ASSET_REPORT) -or
        $env:PATRICK_ASSET_CACHE -ne "$env:LARP_CACHE_DIR\PatrickLayouts16" -or
        $env:LARP_LAZY_PIPELINES -ne '0') { throw 'Incorrect repair routing.' }
    'mesh,pixel,variant,kind,status,unpack,standard','a,b,0,compact,reused,reused,reused' | Set-Content $env:PATRICK_ASSET_REPORT
    if (Test-Path "$env:LARP_CACHE_DIR\interrupt") { throw 'Simulated interruption' }
    Add-Content -LiteralPath "$env:LOCALAPPDATA\warmups.txt" -Value 'repair'
    Copy-Item -LiteralPath "$env:LARP_CACHE_DIR\patrick-preload.txt" -Destination $Cache
    foreach ($path in "$env:PATRICK_ASSET_CACHE\de\$('f'*62)","$env:LARP_CACHE_DIR\shaders\ab\$('c'*62)") {
        if (![IO.File]::Exists($path) -or ([IO.File]::ReadAllBytes($path))[0] -eq 99) {
            [void][IO.Directory]::CreateDirectory((Split-Path $path -Parent))
            [IO.File]::WriteAllBytes($path,[byte[]]::new(128))
        }
    }
}
'@ | Set-Content "$root\dev\test1\Preload.ps1"
    $inputs=Get-PatrickInputs17 $game $pin.commit
    $inventory=[Patrick.Test17.CacheIndex]::Scan($cache,$false)
    $inventory.Save("$cache\patrick-index17.txt",(Get-PatrickStamp17 $cache $inputs))
    $warmups="$env:LOCALAPPDATA\warmups.txt"
    function Get-FixtureRuns17 {
        if (Test-Path -LiteralPath $runs) { Get-ChildItem -LiteralPath $runs -Directory }
    }
    & $start -GameExe $game -Preload
    if ((Test-Path "$old\$key") -or (Get-FileHash "$cache\$key").Hash -ne $expected -or
        (Test-Path $clash) -or (Get-FileHash $blob).Hash -ne $original -or
        !(Test-Path "$other\$foreign") -or (Test-Path "$cache\$foreign") -or
        !(Test-Path "$old\$capture") -or !(Test-Path "$old\$bad") -or (Test-Path "$cache\$bad") -or
        !(Test-Path "$old\shaders\$warmFile")) { throw 'Incorrect driver pipeline migration.' }
    if ((Test-Path $legacyShader) -or (Test-Path $legacyLayout) -or
        (Get-Content "$legacy\shaders\92\local-note.txt") -ne 'preserve') {
        throw 'Incorrect cleanup of the superseded Test 17 cache.'
    }
    foreach ($item in $history) {
        if ((Test-Path "$legacy\pipelines\$item") -or (Get-Content "$cache\pipelines\$item") -ne "record-$item") {
            throw "Prior Test 17 replay history not moved intact: $item"
        }
    }
    Write-Host 'Moved replay histories, retired old shader and layout data, kept unrelated files.'
    Write-Host 'Moved missing pipeline and removed verified duplicate. Invalid source, captures and other drivers retained.'
    Remove-Item -LiteralPath "$parent\active.txt"
    [IO.File]::WriteAllBytes("$cache\shaders\ab\$('e'*62)",[byte[]]::new(128))
    & $start -GameExe $game -Preload
    if ((Get-PatrickGeneration $parent) -ne $cache -or @(Get-FixtureRuns17).Count -or
        (Test-Path $warmups)) { throw 'Repeat translated, retained temporary runtime, or switched to partial generation.' }
    $time=[IO.File]::GetLastWriteTimeUtc($shader)
    $healthy=(Get-FileHash $shader).Hash
    foreach ($mode in 'checker-failed','checker-malformed') {
        'mock' | Set-Content "$cache\$mode"
        $rejected=$false
        try { & $start -GameExe $game -Preload } catch { $rejected=$true }
        Remove-Item -LiteralPath "$cache\$mode"
        if (!$rejected -or (Get-FileHash $shader).Hash -ne $healthy -or
            [IO.File]::GetLastWriteTimeUtc($shader) -ne $time -or (Test-Path $warmups)) {
            throw "Unsafe handling of $mode."
        }
    }
    $priorFailures=@(Get-FixtureRuns17)
    # The indexed length, timestamp and file key all still match. Only the
    # native integrity result distinguishes these corrupt bytes.
    $broken=[byte[]]::new(128)
    $broken[0]=99
    [IO.File]::WriteAllBytes($shader,$broken)
    [IO.File]::SetLastWriteTimeUtc($shader,$time)
    & $start -GameExe $game -Preload
    if ((Get-FileHash $shader).Hash -ne $healthy -or @(Get-Content $warmups).Count -ne 1) {
        throw 'Missed same-size corruption or failed to recreate the affected key.'
    }
    Remove-Item -LiteralPath $shader
    & $start -GameExe $game -Preload
    if ((Get-FileHash $shader).Hash -ne $healthy -or @(Get-Content $warmups).Count -ne 2) {
        throw 'An extra runtime shader concealed a missing indexed key.'
    }
    $time=[IO.File]::GetLastWriteTimeUtc($shader)
    $audit=(Get-FileHash "$cache\patrick-assets16.csv").Hash
    '0123456789abcdef,fedcba9876543210' | Set-Content "$parent\observed16.csv"
    Remove-Item -LiteralPath $layout
    'mock' | Set-Content "$cache\interrupt"
    $interrupted=$false
    try { & $start -GameExe $game -Preload } catch {
        if ($_.Exception.Message -ne 'Simulated interruption') { throw }
        $interrupted=$true
    }
    if (!$interrupted -or (Get-FileHash "$cache\patrick-assets16.csv").Hash -ne $audit -or
        (Get-PatrickGeneration $parent) -ne $cache) { throw 'Interrupted repair changed the selection or audit.' }
    $failed=@(Get-FixtureRuns17 | Where-Object { $_.FullName -notin $priorFailures.FullName })
    if ($failed.Count -ne 1) { throw 'Failed preparation was not retained for diagnostics.' }
    Remove-Item -LiteralPath "$cache\interrupt"
    & $start -GameExe $game -Preload
    & $start -GameExe $game -Preload
    if (@(Get-FixtureRuns17).Count -ne ($priorFailures.Count + 1) -or !(Test-Path $layout) -or
        !(Test-Path $blob) -or [IO.File]::GetLastWriteTimeUtc($shader) -ne $time -or
        !(Test-Path "$cache\patrick-pairs16.csv") -or @(Get-Content $warmups).Count -ne 3) {
        throw 'Repair repeated, lost intact files or left a temporary stage.'
    }
    $runtime=Join-Path $failed[0].FullName 'Runtime'
    foreach ($full in '0','1') {
        $env:PATRICK_T17_FULL_REPLAY=$full
        & "$root\Run-Patrick-Test16.ps1" -RuntimeRoot $runtime -Trial PatrickUnified -Tuning Release -GameExe $game -TestCache $cache -ReleaseUserDataRoot "$base\copy"
        if ((Get-Content "$runtime\played.txt") -ne "$cache|0|0|0|all|0|1") { throw 'Incorrect startup replay policy.' }
    }
    Write-Host 'Test 17 cache checks, migration, corruption and missing-file repair, cleanup and startup policy passed.'
} finally {
    $env:LOCALAPPDATA=$priorLocal
    $env:PATRICK_T17_FULL_REPLAY=$priorFull
    if (Test-Path -LiteralPath $base) { Remove-Item -LiteralPath $base -Recurse -Force }
}
