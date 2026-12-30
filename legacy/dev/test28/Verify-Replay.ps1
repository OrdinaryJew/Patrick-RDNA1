# Fast Windows PowerShell checks. Use the real launch arguments against
# a recorder in a disposable profile, with no game files or driver work.
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
. "$repo\dev\test1\Storage.ps1"
. "$repo\dev\test17\Cache.ps1"
. "$PSScriptRoot\Replay.ps1"
$root=Join-Path $env:TEMP ('Patrick Test28 '+[guid]::NewGuid().ToString('N'))
$original=$env:LOCALAPPDATA
$oldDir=$env:LARP_CACHE_DIR
try {
    [void][IO.Directory]::CreateDirectory($root)
    $env:LOCALAPPDATA=$root
    $pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
    $inputs=[pscustomobject]@{DriverKnown=$true; Inputs='fixture'}
    $leaf='local-123456789abc'
    function New-History28([int]$Number) {
        $parent=New-TestCache '3edca40b7952-PatrickUnified' $Number
        $cache="$parent\$leaf"
        [void][IO.Directory]::CreateDirectory("$cache\pipelines\blobs\11")
        [void][IO.Directory]::CreateDirectory("$cache\shaders")
        [IO.File]::WriteAllBytes("$cache\pipelines\blobs\11\$('1'*30)",[byte[]]::new(50))
        [IO.File]::WriteAllText("$parent\active.txt",$leaf)
        [IO.File]::WriteAllText("$cache\patrick-preload.txt","ExitCode=0")
        [IO.File]::WriteAllText("$cache\patrick-index17.txt","Patrick17/2 fixture/test")
        [IO.File]::WriteAllBytes("$cache\pipelines\created-shaders.bin",[byte[]]([Text.Encoding]::ASCII.GetBytes('VICPSHD1')+@(4,0,0,0,68,88,66,67)))
        [IO.File]::WriteAllBytes("$cache\pipelines\created-pipelines.bin",[byte[]]([Text.Encoding]::ASCII.GetBytes('VICPSOS1')+@(1,0,0,0,1)))
        return $cache
    }
    $cache=New-History28 24
    $other=New-History28 27
    $warm=New-History28 28
    [IO.File]::Delete("$other\pipelines\created-pipelines.bin")
    [IO.File]::WriteAllText("$warm\pipelines\created-shaders.bin",'VICPSHD1')
    foreach ($hint in $true,$false) {
        $selected=Find-PatrickPipelineCache 28 $pin.cachePrefix $inputs -Hint:$hint
        if ($selected.Owner -ne 24 -or $selected.Label -match '24' -or !$selected.Replay.Complete) { throw 'Expected complete, unnumbered shared history.' }
    }
    Copy-Item "$cache\pipelines\created-shaders.bin" "$warm\pipelines" -Force
    if ((Find-PatrickPipelineCache 28 $pin.cachePrefix $inputs).Owner -ne 28) { throw 'Current warm cache lost precedence.' }
    [IO.File]::WriteAllText("$warm\patrick-index17.txt","Patrick17/2 changed/test")
    if ((Find-PatrickPipelineCache 28 $pin.cachePrefix $inputs).Owner -ne 24) { throw 'Mismatched input selected.' }
    Initialize-PatrickIndex17
    $runtime="$root\Runtime"
    [void][IO.Directory]::CreateDirectory($runtime)
    Add-Type -OutputAssembly "$runtime\vodka.exe" -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
public class Replay28Fixture {
    static int Main(string[] a) {
        string cache=Environment.GetEnvironmentVariable("LARP_CACHE_DIR");
        if(a.Length!=6 || a[0]!="prepare-shaders" || a[1]!="--console" || a[2]!="series-s" ||
            a[3]!="--prepare-mode" || a[4]!="fast") return 2;
        // Windows runner TEMP can contain an 8.3 alias. Compare normalized paths.
        string expected=Path.GetFullPath(Path.Combine(cache,"pipelines","created-shaders.bin"));
        if(!String.Equals(Path.GetFullPath(a[5]), expected, StringComparison.OrdinalIgnoreCase)) return 4;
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
    'supported' | Set-Content "$runtime\.patrick-test16-v080-candidate"
    'test' | Set-Content "$runtime\BUILD-ID.txt"
    'patrick-1.0.2-test28' | Set-Content "$runtime\VERSION.txt"
    'throw "Unexpected game launch"' | Set-Content "$runtime\Launch-LARP-NoMesh.ps1"
    @('BuildId=test',"ExeSHA256=$((Get-FileHash "$runtime\vodka.exe").Hash)") | Set-Content "$runtime\test16-runtime-build.txt"
    'fixture' | Set-Content "$root\title.exe"
    $id=Get-PatrickProof28 $cache $pin $inputs
    if (!$id -or (Test-PatrickReplayProof28 $cache $id)) { throw 'Missing initial check' }
    Invoke-PatrickReplay28 $cache $runtime $repo "$root\title.exe" "$root\data" $pin $inputs
    if (!(Test-PatrickReplayProof28 $cache $id) -or $oldDir -ne $env:LARP_CACHE_DIR) { throw 'Replay receipt or environment leak' }
    'stop' | Set-Content "$cache\stop"
    Invoke-PatrickReplay28 $cache $runtime $repo "$root\title.exe" "$root\data" $pin $inputs
    if ([IO.File]::ReadAllText("$cache\patrick-preload.txt") -cne "ExitCode=0") { throw 'Modified the full scan receipt' }
    [IO.File]::AppendAllText("$cache\pipelines\created-shaders.bin",'added')
    $next=Get-PatrickProof28 $cache $pin $inputs
    if (!$next -or (Test-PatrickReplayProof28 $cache $next)) { throw 'Ignored new replay inputs' }
    $failed=$false
    try { Invoke-PatrickReplay28 $cache $runtime $repo "$root\title.exe" "$root\data" $pin $inputs }
    catch { if ($_.Exception.Message -notlike 'Shader replay exited with code 3*') { throw }; $failed=$true }
    if (!$failed -or (Test-PatrickReplayProof28 $cache $next)) { throw 'Failure marked ready' }
    $global:LASTEXITCODE=0
    $row=[pscustomobject]@{DriverCheckpoint='Startup';Startup_shader_hits='41537';Startup_shader_misses='0'
        Startup_loaded_with_blob='15227';Startup_made_without='0';Startup_shader_store_failures='0'
        ReplayQueued='83546';ReplayListed='83546';ReplayDrawnOnly='false';without_a_stored_shader='0';Session_shader_misses='0'}
    Show-PatrickStartup28 $row $cache $pin $inputs
    if (!(Test-PatrickReplayProof28 $cache $next)) { throw 'Warm run did not update replay receipt' }
    Write-Host 'Test 28 shader history, selection, fast mode, second check, startup counters and interrupted check passed.'
    & "$PSScriptRoot\Verify-Reuse.ps1" -Root $root
} finally {
    $env:LOCALAPPDATA=$original
    if (Test-Path -LiteralPath $root) { [IO.Directory]::Delete($root,$true) }
}
