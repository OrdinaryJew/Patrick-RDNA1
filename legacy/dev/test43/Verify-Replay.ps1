# Synthetic Windows check. Temp folders deliberately contain spaces.
# Pass -Runtime to also exercise the packaged selector without launching a game.
param([string]$Runtime)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
. "$repo\dev\test1\Storage.ps1"
. "$repo\dev\test17\Cache.ps1"
. "$PSScriptRoot\Replay.ps1"
Initialize-PatrickIndex17
$root=Join-Path $env:TEMP ('Patrick Test43 '+[guid]::NewGuid().ToString('N'))
$cache="$root\cache"
$stage="$root\stage"
$oldDir=$env:LARP_CACHE_DIR
try {
    foreach ($dir in $stage,"$cache\pipelines","$cache\shaders") { [void][IO.Directory]::CreateDirectory($dir) }
    $pin=[pscustomobject]@{generation=43;cachePrefix='3edca40b7952'}
    $inputs=[pscustomobject]@{DriverKnown=$true; Inputs='fixture'}
    [IO.File]::WriteAllText("$cache\patrick-preload.txt","ExitCode=0")
    [IO.File]::WriteAllText("$cache\patrick-index17.txt","Patrick17/2 fixture/test")
    if (Get-PatrickProof29 $cache $pin $inputs) { throw 'Missing history marked available.' }
    $source="$cache\pipelines\created-shaders.bin"
    $first=[byte[]]([Text.Encoding]::ASCII.GetBytes('VICPSHD1')+@(5,0,0,0,68,88,66,67,1))
    $second=[byte[]]($first+@(5,0,0,0,68,88,66,67,2))
    [IO.File]::WriteAllBytes($source,$first)
    [IO.File]::WriteAllBytes("$cache\pipelines\created-pipelines.bin",[byte[]]([Text.Encoding]::ASCII.GetBytes('VICPSOS1')+@(1,0,0,0,1)))
    $proof=Get-PatrickProof29 $cache $pin $inputs
    if (!$proof.Identity.EndsWith(' C40')) { throw 'Missing compute revision on target receipt.' }
    if ((Get-PatrickReplayMode29 $cache $proof) -cne 'cold') { throw 'Unexpected migration without prior receipt.' }
    [IO.File]::WriteAllText("$cache\patrick-replay28.txt",$proof.Compatible)
    if ((Get-PatrickReplayMode29 $cache $proof) -cne 'seed') { throw 'Compatible earlier receipt rejected.' }
    if ($Runtime) {
        $real="$root\native"
        [void][IO.Directory]::CreateDirectory($real)
        Copy-Item -LiteralPath "$Runtime\vodka.exe" -Destination "$real\vodka.exe"
        if ((New-PatrickReplayPlan29 $cache $real 'seed' $proof.Key) -ne 0) { throw 'Native adoption queued work.' }
        [IO.File]::Move("$real\replay29-ledger.bin","$cache\patrick-replay29.bin")
        [IO.File]::WriteAllBytes($source,$second)
        if ((New-PatrickReplayPlan29 $cache $real 'delta' $proof.Key) -ne 1) { throw 'Native append plan incorrect.' }
        $queued=[IO.File]::ReadAllBytes("$real\replay29-input.bin")
        if ($queued.Length -ne 17 -or $queued[16] -ne 2) { throw 'Staged the wrong shader.' }
        [IO.File]::Delete("$cache\patrick-replay29.bin")
        [IO.File]::WriteAllBytes($source,$first)
        $proof=Get-PatrickProof29 $cache $pin $inputs
        [IO.File]::WriteAllText("$cache\patrick-replay28.txt",$proof.Compatible)
    }

    Add-Type -OutputAssembly "$stage\vodka.exe" -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
public class Replay29Fixture {
    static int Main(string[] a) {
        if (a.Length==2 && a[0]=="patrick-check-cache") {
            string mode=Environment.GetEnvironmentVariable("PATRICK_REPLAY29_PLAN").Split(':')[0];
            if (File.Exists(Path.Combine(a[1],"unexpected"))) return 90;
            bool refresh=Environment.GetEnvironmentVariable("PATRICK_REPLAY32_TARGETS")=="1";
            bool expectRefresh=mode=="seed" || File.Exists(Path.Combine(a[1],"changed-revision"));
            if (refresh!=expectRefresh) return 92;
            bool subset=Environment.GetEnvironmentVariable("PATRICK_REFRESH39")=="1";
            if (subset!=(mode=="delta" && expectRefresh)) return 93;
            if (mode=="seed") {
                File.WriteAllBytes("replay29-ledger.bin",new byte[141]);
                Console.WriteLine("PATRICK_REPLAY29 1 1 0 0 0 0");
            } else if (mode=="delta") {
                File.WriteAllBytes("replay29-ledger.bin",new byte[178]);
                File.WriteAllBytes("replay29-input.bin",new byte[17]);
                Console.WriteLine(File.Exists(Path.Combine(a[1],"patrick-variants.csv"))
                    ? "PATRICK_REPLAY29 2 0 1 0 1 1" : "PATRICK_REPLAY29 2 0 1 1 0 1");
            } else return 91;
            return 0;
        }
        string cache=Environment.GetEnvironmentVariable("LARP_CACHE_DIR");
        if(a.Length!=6 || a[0]!="prepare-shaders" || a[1]!="--console" || a[2]!="series-s" ||
            a[3]!="--prepare-mode" || a[4]!="fast") return 2;
        string expected=Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"replay29-input.bin"));
        if(!String.Equals(Path.GetFullPath(a[5]),expected,StringComparison.OrdinalIgnoreCase)) return 4;
        if(String.IsNullOrEmpty(Environment.GetEnvironmentVariable("PATRICK_VARIANTS"))) return 5;
        if(!String.IsNullOrEmpty(Environment.GetEnvironmentVariable("PATRICK_ASSET_CACHE"))) return 6;
        if(File.Exists(Path.Combine(cache,"stop"))) return 3;
        Console.WriteLine("Patrick local containers=1 mesh_variants=0 mesh_skipped=0");
        Console.WriteLine("timing       wall_ms=1 workers=1 mode=Fast history_ms=0");
        Console.WriteLine("prepared     1/1 shaders (2 cached, 0 newly translated, 0 pipelines, 0 skipped)");
        return 0;
    }
}
'@
    'supported' | Set-Content "$stage\.patrick-test16-v080-candidate"
    'test' | Set-Content "$stage\BUILD-ID.txt"
    'patrick-1.0.2-test43' | Set-Content "$stage\VERSION.txt"
    'throw "Unexpected game launch"' | Set-Content "$stage\Launch-LARP-NoMesh.ps1"
    @('BuildId=test',"ExeSHA256=$((Get-FileHash "$stage\vodka.exe").Hash)") | Set-Content "$stage\test16-runtime-build.txt"
    'fixture' | Set-Content "$root\title.exe"
    function Test-ReplayInvocation29 {
        Invoke-PatrickReplay29 $cache $stage $repo "$root\title.exe" "$root\data" $pin $inputs
    }
    Test-ReplayInvocation29
    if (!(Test-PatrickReplayProof29 $cache $proof) -or [IO.File]::Exists("$stage\replay28-output.txt")) {
        throw 'The initial index unexpectedly triggered shader translation.'
    }
    'stop' | Set-Content "$cache\unexpected"
    $t40=Get-PatrickProof29 $cache ([pscustomobject]@{generation=40;cachePrefix='3edca40b7952'}) $inputs
    if (!(Test-PatrickReplayProof29 $cache $t40) -or $t40.Identity -cne $proof.Identity) {
        throw 'Test 43 rejected a compatible Test 40 shader receipt.'
    }
    Test-ReplayInvocation29
    [IO.File]::Delete("$cache\unexpected")
    # Tests 40 and 41 share a compiler revision. An older Test 39 receipt must
    # reconsider only the targeted keys, even if the stream is unchanged.
    $file="$cache\patrick-replay29.txt"
    $receipt=[IO.File]::ReadAllText($file)
    [IO.File]::WriteAllText($file,$receipt.Replace(' C40 ',' C39 '))
    if ((Get-PatrickReplayMode29 $cache $proof) -cne 'delta') { throw 'Old receipt bypassed target refresh.' }
    'once' | Set-Content "$cache\changed-revision"
    Test-ReplayInvocation29
    [IO.File]::Delete("$cache\changed-revision")
    if (!(Test-PatrickReplayProof29 $cache $proof)) { throw 'Test 43 did not publish the new compute receipt.' }
    'stop' | Set-Content "$cache\unexpected"
    Test-ReplayInvocation29
    [IO.File]::Delete("$cache\unexpected")
    [IO.File]::WriteAllBytes($source,$second)
    $next=Get-PatrickProof29 $cache $pin $inputs
    if ((Get-PatrickReplayMode29 $cache $next) -cne 'delta') { throw 'Did not detect appended shader.' }
    'stop' | Set-Content "$cache\stop"
    $failed=$false
    try { Test-ReplayInvocation29 }
    catch { if ($_.Exception.Message -notlike 'Shader replay exited with code 3*') { throw }; $failed=$true }
    if (!$failed -or (Test-PatrickReplayProof29 $cache $next) -or !(Test-PatrickReplayProof29 $cache $proof)) {
        throw 'Failed preparation advanced the cursor.'
    }
    $global:LASTEXITCODE=0
    [IO.File]::Delete("$cache\stop")
    Test-ReplayInvocation29
    if (!(Test-PatrickReplayProof29 $cache $next) -or $oldDir -ne $env:LARP_CACHE_DIR) { throw 'Delta receipt or environment leak.' }
    if ([IO.File]::Exists("$stage\replay29-input.bin")) { throw 'Temporary replay subset leaked.' }
    if ([IO.File]::ReadAllText("$cache\patrick-preload.txt") -cne "ExitCode=0") { throw 'Modified the full scan receipt.' }
    [IO.File]::WriteAllText("$cache\patrick-variants.csv",('a'*64+',2'))
    $variants=Get-PatrickProof29 $cache $pin $inputs
    if ((Get-PatrickReplayMode29 $cache $variants) -cne 'delta') { throw 'Variant-only update ignored.' }
    Test-ReplayInvocation29
    if (!(Test-PatrickReplayProof29 $cache $variants)) { throw 'Variant-only update did not finish.' }
    $inputs.Inputs='different'
    if ((Get-PatrickReplayMode29 $cache (Get-PatrickProof29 $cache $pin $inputs)) -cne 'cold') { throw 'Wrong driver accepted.' }
    [IO.File]::AppendAllText("$cache\patrick-replay29.bin",'bad')
    if (Test-PatrickReplayProof29 $cache $variants) { throw 'Corrupt index passed.' }
    Write-Host 'Test 43 verified replay migration, unchanged history, selection, retry, variants and receipt validation.'
} finally {
    if ([IO.Directory]::Exists($root)) { [IO.Directory]::Delete($root,$true) }
}
