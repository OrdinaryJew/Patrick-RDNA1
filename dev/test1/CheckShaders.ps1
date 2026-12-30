# Reconstruct only the two affected files. No game or graphics device is needed.
param([string]$Recipe,[string]$Legacy)
$ErrorActionPreference = 'Stop'
$target = Join-Path $env:RUNNER_TEMP 'PatrickHlsl'
New-Item -ItemType Directory $target | Out-Null
$fxc = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin\*\x64\fxc.exe' |
    Sort-Object FullName -Descending | Select-Object -First 1
if (!$fxc) { throw 'Windows SDK fxc.exe missing' }
$packed = [IO.MemoryStream]::new()
Get-ChildItem "$Legacy\tools\vodka080_candidate\legacy-overlay.patch.gz.*" | Sort-Object Name | ForEach-Object {
    $bytes = [IO.File]::ReadAllBytes($_.FullName)
    $packed.Write($bytes,0,$bytes.Length)
}
$packed.Position = 0
$reader = [IO.Compression.GZipStream]::new($packed,[IO.Compression.CompressionMode]::Decompress)
$overlay = Join-Path $target 'overlay.patch'
$stream = [IO.File]::Create($overlay)
try { $reader.CopyTo($stream) } finally { $stream.Dispose(); $reader.Dispose(); $packed.Dispose() }
$patches = @($overlay,"$Recipe\tools\patches\test8-visual-quality.patch","$Recipe\tools\patches\test8-repair.patch")
foreach ($n in 9..16) {
    $file = @(Get-ChildItem "$Recipe\tools\patches\test$n-*.txt")
    if ($file.Count -ne 1) { throw "Missing patch $n" }
    $patches += $file[0].FullName
}
$patches += "$PSScriptRoot\runtime.patch"
$patches += "$PSScriptRoot/../test2/runtime.patch"
$patches += "$PSScriptRoot/../test3/runtime.patch"
$patches += "$PSScriptRoot/../test3/diagnostics.patch"
$patches += "$PSScriptRoot/../test4/runtime.patch"
$patches += "$PSScriptRoot/../test5/runtime.patch"
$patches += "$PSScriptRoot/../test6/runtime.patch"
$patches += "$PSScriptRoot/../test7/runtime.patch"
$patches += "$PSScriptRoot/../test8/runtime.patch"
$patches += "$PSScriptRoot/../test9/runtime.patch"
$patches += "$PSScriptRoot/../test10/runtime.patch"
$patches += "$PSScriptRoot/../test11/runtime.patch"
$patches += "$PSScriptRoot/../test12/runtime.patch"
$patches += "$PSScriptRoot/../test13/runtime.patch"
$patches += "$PSScriptRoot/../test14/runtime.patch"
$patches += "$PSScriptRoot/../test15/runtime.patch"
$patches += "$PSScriptRoot/../test15/hybrid.patch"
$patches += "$PSScriptRoot/../test16/runtime.patch"
$patches += "$PSScriptRoot/../test16/assets.patch"
$patches += "$PSScriptRoot/../test17/runtime.patch"
$patches += "$PSScriptRoot/../test17/cache.patch"
$patches += "$PSScriptRoot/../test18/runtime.patch"
$patches += "$PSScriptRoot/../test19/runtime.patch"
$patches += "$PSScriptRoot/../test20/runtime.patch"
$patches += "$PSScriptRoot/../test21/runtime.patch"
$patches += "$PSScriptRoot/../test22/runtime.patch"
$patches += "$PSScriptRoot/../test23/runtime.patch"
$patches += "$PSScriptRoot/../test24/runtime.patch"
$patches += "$PSScriptRoot/../test24/discovery.patch"
$patches += "$PSScriptRoot/../test25/runtime.patch"
$patches += "$PSScriptRoot/../test26/runtime.patch"
$patches += "$PSScriptRoot/../test27/runtime.patch"
$patches += "$PSScriptRoot/../test28/runtime.patch"
$patches += "$PSScriptRoot/../test29/runtime.patch"
$patches += "$PSScriptRoot/../test30/runtime.patch"
$patches += "$PSScriptRoot/../test31/runtime.patch"
$patches += "$PSScriptRoot/../test32/runtime.patch"
$patches += "$PSScriptRoot/../test33/runtime.patch"
$patches += "$PSScriptRoot/../test34/runtime.patch"
$patches += "$PSScriptRoot/../test35/runtime.patch"
$patches += "$PSScriptRoot/../test36/runtime.patch"
$patches += "$PSScriptRoot/../test37/runtime.patch"
$patches += "$PSScriptRoot/../test38/runtime.patch"
$patches += "$PSScriptRoot/../test39/runtime.patch"
$patches += "$PSScriptRoot/../test40/runtime.patch"
$patches += "$PSScriptRoot/../test41/runtime.patch"
$patches += "$PSScriptRoot/../test42/runtime.patch"
$patches += "$PSScriptRoot/../test43/runtime.patch"
$patches += "$PSScriptRoot/../test44/runtime.patch"
$patches += "$PSScriptRoot/../test45/runtime.patch"
$patches += "$PSScriptRoot/../test46/runtime.patch"
$patches += "$PSScriptRoot/../test47/runtime.patch"
$patches += "$PSScriptRoot/../test48/runtime.patch"
$patches += "$PSScriptRoot/../test49/runtime.patch"
$patches += "$PSScriptRoot/../test50/runtime.patch"
$patches += "$PSScriptRoot/../test51/runtime.patch"
$patches += "$PSScriptRoot/../test52/runtime.patch"
$patches += "$PSScriptRoot/../test53/runtime.patch"
$patches += "$PSScriptRoot/../test54/runtime.patch"
$patches += "$PSScriptRoot/../test55/runtime.patch"
$patches += "$PSScriptRoot/../test56/runtime.patch"
$patches += "$PSScriptRoot/../test57/runtime.patch"
$patches += "$PSScriptRoot/../test58/runtime.patch"
$patches += "$PSScriptRoot/../test59/runtime.patch"
$patches += "$PSScriptRoot/../test60/runtime.patch"
$patches += "$PSScriptRoot/../test61/runtime.patch"
$patches += "$PSScriptRoot/../test62/runtime.patch"
foreach ($patch in $patches) {
    git -C $target apply --whitespace=nowarn --include=crates/larp-gpu/src/ambient.rs --include=crates/larp-gpu/src/mesh_emu.rs $patch
    if ($LASTEXITCODE) { throw "Shader reconstruction failed: $patch" }
}
function Test-Shader([string]$File,[string]$Constant,[string]$Entry,[string]$Defines) {
    $source = [IO.File]::ReadAllText("$target\crates\larp-gpu\src\$File.rs")
    $match = [regex]::Match($source,'(?s)const '+$Constant+': &str = r#"(.*?)"#;')
    if (!$match.Success) { throw "Missing source: $Constant" }
    $hlsl = "$target\$Entry.hlsl"
    [IO.File]::WriteAllText($hlsl,$Defines + [Environment]::NewLine + $match.Groups[1].Value)
    & $fxc.FullName /nologo /T cs_5_1 /E $Entry /Fo "$target\$Entry.cso" $hlsl
    if ($LASTEXITCODE) { throw "Shader failed: $Entry" }
}
Test-Shader mesh_emu ORDERED_INDEX_SOURCE main '#define PATRICK_MESH 1'
$light = @'
#define PATRICK_LIGHT 1
#define KEEP
#define FLOOR 0.55
#define HOLD 0.45
'@
Test-Shader ambient SOURCE mean $light
Test-Shader ambient SOURCE keep $light

Test-Shader mesh_emu ORDERED_INDEX_SOURCE main "#define PATRICK_MESH 1`n#define PATRICK_THROUGHPUT 1"
$room = $light.Replace('PATRICK_LIGHT','PATRICK_ROOM')
Test-Shader ambient SOURCE mean $room
Test-Shader ambient SOURCE raise ($room.Replace('#define KEEP','#define RAISE'))

Test-Shader mesh_emu ORDERED_INDEX_SOURCE main "#define PATRICK_MESH 1`n#define PATRICK_THROUGHPUT 1`n#define PATRICK_BATCH 1"
$steady = $light.Replace('PATRICK_LIGHT','PATRICK_STEADY')
Test-Shader ambient SOURCE mean $steady
Test-Shader ambient SOURCE keep $steady
Test-Shader ambient SOURCE raise ($steady.Replace('#define KEEP','#define RAISE'))

Test-Shader mesh_emu ORDERED_INDEX_SOURCE main "#define PATRICK_MESH 1`n#define PATRICK_THROUGHPUT 1`n#define PATRICK_BATCH 1`n#define PATRICK_FUSION 1"
Test-Shader mesh_emu ORDERED_INDEX_SOURCE main "#define PATRICK_MESH 1`n#define PATRICK_THROUGHPUT 1`n#define PATRICK_BATCH 1`n#define PATRICK_FUSION 1`n#define PATRICK_SHARED 1"
Test-Shader mesh_emu ORDERED_INDEX_SOURCE main "#define PATRICK_MESH 1`n#define PATRICK_THROUGHPUT 1`n#define PATRICK_BATCH 1`n#define PATRICK_FUSION 1`n#define PATRICK_SCALAR 1"

Test-Shader mesh_emu PATRICK_MESH main '// Patrick Mesh'
$render = $steady.Replace('#define KEEP','#define RAISE') + "`n#define PATRICK_RENDER 1"
Test-Shader ambient SOURCE raise $render
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE")

Test-Shader mesh_emu PATRICK_MESH main "#define PATRICK_EIGHT 1"
Test-Shader mesh_emu PATRICK_MESH main "#define PATRICK_EIGHT 1`n#define PATRICK_PAIR 1"
Test-Shader mesh_emu PREP_COMPACT_SOURCE main '// Patrick preparation'
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE`n#define PATRICK_RENDER9")
Test-Shader mesh_emu PATRICK_MESH main "#define PATRICK_EIGHT 1`n#define PATRICK_128 1"
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE`n#define PATRICK_RENDER9`n#define PATRICK_RENDER10")
Test-Shader mesh_emu PATRICK_MESH main "#define PATRICK_PAIR128 1"
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE`n#define PATRICK_RENDER9`n#define PATRICK_RENDER10`n#define PATRICK_RENDER13")
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE`n#define PATRICK_RENDER9`n#define PATRICK_RENDER10`n#define PATRICK_RENDER13`n#define PATRICK_RENDER16")
Test-Shader mesh_emu PREP_ARENA16 main '// Patrick Mesh grouped preparation'
Test-Shader mesh_emu PATRICK_MESH main "#define PATRICK_ARENA16 1`n#define PATRICK_PAIR128 1"
Test-Shader mesh_emu PREP_STREAMS18 main '// Patrick Mesh multistream preparation'
Test-Shader mesh_emu PREP_GROUP19 main '// Patrick Mesh 19'
Test-Shader mesh_emu PREP_GROUP19 main '#define PATRICK_LIVE25 1'
Test-Shader mesh_emu PREP_GROUP19 main "#define PATRICK_LIVE25 1`n#define PATRICK_ARGUMENT27 1"
Test-Shader mesh_emu PATRICK_MESH main "#define PATRICK_GROUP19 1`n#define PATRICK_ARENA16 1`n#define PATRICK_PAIR128 1"
Test-Shader mesh_emu PATRICK_MESH main "#define PATRICK_GROUP19 1`n#define PATRICK_ARENA16 1`n#define PATRICK_PAIR128 1`n#define PATRICK_LIVE25 1`n#define PATRICK_RASTER36 1"
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE`n#define PATRICK_RENDER9`n#define PATRICK_RENDER10`n#define PATRICK_RENDER13`n#define PATRICK_RENDER16`n#define PATRICK_RENDER20")
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE`n#define PATRICK_RENDER9`n#define PATRICK_RENDER10`n#define PATRICK_RENDER13`n#define PATRICK_RENDER16`n#define PATRICK_RENDER20`n#define PATRICK_RENDER21")
Test-Shader ambient SOURCE raise ($render + "`n#define FAST_RESOLVE`n#define PROBE_Z_CACHE`n#define PATRICK_RENDER9`n#define PATRICK_RENDER10`n#define PATRICK_RENDER13`n#define PATRICK_RENDER16`n#define PATRICK_RENDER20`n#define PATRICK_RENDER21`n#define AO_TAPS 8")
$gather21 = "#define GATHER`n#define PROBE_Z_CACHE`n#define PERF_PROBES 80`n#define PATRICK_GATHER21"
Test-Shader ambient SOURCE gather $gather21
Test-Shader ambient SOURCE gather ($gather21 + "`n#define COHERENT_GATHER")
Test-Shader ambient SOURCE gather ($gather21.Replace('PROBES 80','PROBES 64') + "`n#define COHERENT_GATHER")
Test-Shader ambient SOURCE compact_cells '#define COMPACT_CELLS'
Test-Shader ambient SOURCE compact_cells "#define COMPACT_CELLS`n#define PATRICK_COMPACT22"
