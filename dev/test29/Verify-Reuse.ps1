# Isolated launcher fixture. Rust exercises the actual key-bound checksums.
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test29 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
. "$PSScriptRoot\..\test16\Assets.ps1"
. "$PSScriptRoot\..\test17\Cache.ps1"
. "$PSScriptRoot\..\test18\Cache.ps1"
Initialize-PatrickIndex17
try {
    $env:LOCALAPPDATA="$Root\reuse28"
    $runtime="$env:LOCALAPPDATA\runtime"
    [void][IO.Directory]::CreateDirectory($runtime)
    $parent=New-TestCache '3edca40b7952-PatrickUnified' -Generation 24
    $cache=New-PatrickGeneration $parent
    $index="$cache\patrick-index17.txt"
    $oldKey='1'*64
    $newKey='2'*64
    $old="$cache\shaders\11\$('1'*62)"
    $new="$cache\shaders\22\$('2'*62)"
    $layout="$cache\PatrickLayouts16\33\$('3'*62)"
    $warm="$cache\shaders\warmed-pipelines-v1-$('0'*64).bin"
    $blob="$cache\pipelines\blobs\44\$('4'*30)"
    $mesh="$cache\PatrickGeometry24\active24.bin"
    foreach ($path in $old,$new,$layout,$warm,$blob,$mesh) {
        [void][IO.Directory]::CreateDirectory((Split-Path $path -Parent))
        [IO.File]::WriteAllBytes($path,[byte[]]::new(96))
    }
    foreach ($name in 'created-pipelines.bin','created-shaders.bin') {
        [IO.File]::WriteAllText("$cache\pipelines\$name",'retained')
    }
    $inputs=[pscustomobject]@{Inputs=('x/y'+'a'*40+'='); DriverKnown=$true}
    $pair='1111111111111111,2222222222222222'
    $pair | Set-Content "$cache\patrick-pairs16.csv" -Encoding Ascii
    "$pair,0,compact,reused" | Set-Content "$cache\patrick-assets16.csv" -Encoding Ascii
    @('Trial=PatrickUnified','ExitCode=0','Patrick local containers=1 mesh_variants=1 mesh_skipped=0',
        'Patrick assets16 pairs=1 matched=1 indexed_ready=1 input_limit=0 bytes_written=192 report_failed=false standard_ready=1',
        'prepared     1/1 shaders (1 cached, 0 newly translated, 0 pipelines, 0 skipped)') |
        Set-Content "$cache\patrick-preload.txt" -Encoding Ascii
    Set-PatrickGeneration $parent $cache
    $inventory=[Patrick.Test17.CacheIndex]::Scan($cache,$false)
    $stamp=Get-PatrickStamp17 $cache $inputs
    $inventory.Save($index,$stamp)
    if ($inventory.Compare28($index,('bad'+$stamp))) { throw 'Wrong identity trusted' }
    if ($inventory.Compare28($index,$stamp).Check.Count -ne 0) { throw 'Re-reading unchanged payloads' }

    # Changing a runtime hint does not invalidate the prepared work list.
    "$oldKey,0" | Set-Content "$cache\patrick-variants.csv" -Encoding Ascii
    $plan=Resolve-PatrickCache17 $parent $inputs 24 -Incremental28
    $reuse=Initialize-PatrickReuse18 $plan $cache $runtime '' $inputs $null -Version 24
    if (!$reuse.Ready -or !$reuse.Incremental28 -or $reuse.Check -ne 'ChangedKeys') { throw 'Variant history caused compilation' }
    $stamp=Get-PatrickStamp17 $cache $inputs
    $plan=Resolve-PatrickCache17 $parent $inputs 24 -Incremental28
    if (!$plan.Ready) { throw 'Repaired index failed second invocation' }

    # The executable stub supplies protocol replies only in this private fixture.
    Add-Type -OutputAssembly "$runtime\vodka.exe" -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
public class Fixture28 {
    static int Main() {
        string list=Environment.GetEnvironmentVariable("PATRICK_CHECK_DELTA28");
        if (list!=null) {
            string[] keys=File.ReadAllLines(list);
            if (keys.Length!=1 || keys[0]!="layout "+new string('3',64)) return 1;
            Console.WriteLine("PATRICK_CHECK 0 1");
            Console.WriteLine("PATRICK_COMPLETE 1 0");
            return 0;
        }
        list=Environment.GetEnvironmentVariable("PATRICK_RETIRE_VERIFY28");
        if (list==null) return 2;
        string[] lines=File.ReadAllLines(list);
        if (lines.Length!=1 || lines[0]!="S,"+new string('1',64)+","+new string('2',64)) return 3;
        Console.WriteLine("PATRICK_SAFE "+lines[0]);
        if (File.Exists("incomplete")) return 0;
        Console.WriteLine("PATRICK_END 1 1");
        return 0;
    }
}
'@
    [IO.File]::SetLastWriteTimeUtc($layout,[IO.File]::GetLastWriteTimeUtc($layout).AddMinutes(-1))
    @($pair,'3333333333333333,4444444444444444') | Set-Content "$parent\observed16.csv" -Encoding Ascii
    $plan=Resolve-PatrickCache17 $parent $inputs 24 -Incremental28
    $reuse=Initialize-PatrickReuse18 $plan $cache $runtime '' $inputs $null -Version 24
    if (!$reuse.Incremental28 -or $reuse.Mode -ne 'Refresh' -or $reuse.Delta.Count -ne 1 -or
        $reuse.Delta[0] -ne '3333333333333333,4444444444444444') { throw 'Unexpected full scan for one new pair' }
    [IO.File]::Move($new,"$cache\hold")
    $inventory=[Patrick.Test17.CacheIndex]::Scan($cache,$false)
    if ($inventory.Compare28($index,$stamp).Missing -ne 1) { throw 'Missing requirement undetected' }
    $journal="$cache\patrick-retire28.txt"
    @("S,$oldKey,$newKey","S,$oldKey,$newKey","S,..\escape,$newKey",'A,partial') | Set-Content $journal -Encoding Ascii
    Invoke-PatrickRetire28 $cache $runtime $inputs 24
    if (![IO.File]::Exists($old)) { throw 'Deleted original without replacement' }
    [IO.File]::Move("$cache\hold",$new)
    [IO.File]::WriteAllText("$runtime\incomplete",'test')
    Invoke-PatrickRetire28 $cache $runtime $inputs 24
    if (![IO.File]::Exists($old) -or ![IO.File]::Exists($journal)) { throw 'Partial receipt permitted deletion' }
    [IO.File]::Delete("$runtime\incomplete")
    Invoke-PatrickRetire28 $cache $runtime $inputs 24
    $inventory=[Patrick.Test17.CacheIndex]::Scan($cache,$false)
    if ([IO.File]::Exists($old) -or !$inventory.Covers($index,$stamp)) { throw 'Retirement or atomic index replacement failed' }
    foreach ($path in $new,$layout,$warm,$blob,$mesh,"$cache\pipelines\created-shaders.bin") {
        if (![IO.File]::Exists($path)) { throw "Collateral deletion at $path" }
    }
    Write-Host 'Verified Test 29 incremental checks, pair refresh, retirement guards and index publication.'
} finally { $env:LOCALAPPDATA=$Root }
