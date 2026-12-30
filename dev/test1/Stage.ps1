[CmdletBinding()]
param([Parameter(Mandatory)][string]$Runtime,
      [Parameter(Mandatory)][string]$Installed,
      [Parameter(Mandatory)][string]$Packages,
      [Parameter(Mandatory)]$Pin,
      [string]$CandidateZip,
      [switch]$BrowserFallback)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Storage.ps1"
if ($Pin.sha256 -notmatch '^[a-f0-9]{64}$' -or $Pin.commit -notmatch '^[a-f0-9]{40}$' -or "$($Pin.artifact)" -notmatch '^\d+$') {
    throw 'Invalid candidate identity.'
}
function Confirm-Archive([string]$Path) {
    return (Test-Path -LiteralPath $Path -PathType Leaf) -and (Get-FileHash -LiteralPath $Path).Hash -eq $Pin.sha256
}
$generation = if ($Pin.generation -in 2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { [int]$Pin.generation } else { 1 }
$audit = $generation -eq 3 -and $Pin.kind -eq 'Profile'
$tag = if ($audit) { '-Profile' } else { '' }
$name = "Patrick-102-T$generation$tag-$($Pin.commit).zip"
if (!$CandidateZip -or $generation -ge 13) {
    $CandidateZip = & "$PSScriptRoot\Get-Candidate.ps1" -Pin $Pin -Packages $Packages -Name $name -CandidateZip $CandidateZip -BrowserFallback:$BrowserFallback
}
if (!(Confirm-Archive $CandidateZip)) { throw 'Candidate ZIP checksum mismatch.' }
Assert-PlainPath $Runtime
if (Test-Path -LiteralPath $Runtime) { throw 'Runtime destination must be fresh.' }
$baseExe = Join-Path $Installed 'vodka.exe'
if ((Get-FileHash -LiteralPath $baseExe).Hash -ne '9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7') {
    throw 'Launch Patrick 1.0.1 first to restore its clean installation.'
}
$entries = Get-Content -LiteralPath (Join-Path $Installed 'bundle-files.json') -Raw | ConvertFrom-Json
$staged = Join-Path (Split-Path $Runtime -Parent) 'payload'
Expand-Archive -LiteralPath $CandidateZip -DestinationPath $staged
$target = Join-Path $staged 'vodka-candidate-test16\target'
$report = Join-Path $staged 'test16-build-only-result.txt'
$metadata = @{}
foreach ($line in (Get-Content -LiteralPath $report)) {
    if ($line -match '^(\w+)=(.+)$') { $metadata[$Matches[1]] = $Matches[2].Trim() }
}
if ($generation -ge 2 -and $metadata.PatrickTest2Patch -ne (Get-FileHash "$PSScriptRoot\..\test2\runtime.patch").Hash) {
    throw 'Test 2 source patch differs from the pinned Windows build. Update the branch.'
}
if ($generation -ge 3) {
    if ($generation -eq 62 -and $metadata.PatrickTest62Patch -ne (Get-FileHash "$PSScriptRoot\..\test62\runtime.patch").Hash) { throw 'Test 62 patch mismatch' }
    if ($generation -ge 61 -and $metadata.PatrickTest61Patch -ne (Get-FileHash "$PSScriptRoot\..\test61\runtime.patch").Hash) { throw 'Test 61 patch mismatch' }
    if ($generation -ge 60 -and $metadata.PatrickTest60Patch -ne (Get-FileHash "$PSScriptRoot\..\test60\runtime.patch").Hash) { throw 'Test 60 patch mismatch' }
    if ($generation -ge 59 -and $metadata.PatrickTest59Patch -ne (Get-FileHash "$PSScriptRoot\..\test59\runtime.patch").Hash) { throw 'Test 59 patch mismatch' }
    if ($generation -ge 58 -and $metadata.PatrickTest58Patch -ne (Get-FileHash "$PSScriptRoot\..\test58\runtime.patch").Hash) { throw 'Test 58 patch mismatch' }
    if ($generation -ge 57 -and $metadata.PatrickTest57Patch -ne (Get-FileHash "$PSScriptRoot\..\test57\runtime.patch").Hash) { throw 'Test 57 patch mismatch' }
    if ($generation -ge 56 -and $metadata.PatrickTest56Patch -ne (Get-FileHash "$PSScriptRoot\..\test56\runtime.patch").Hash) { throw 'Test 56 patch mismatch' }
    if ($generation -ge 55 -and $metadata.PatrickTest55Patch -ne (Get-FileHash "$PSScriptRoot\..\test55\runtime.patch").Hash) { throw 'Test 55 patch mismatch' }
    if ($generation -ge 54 -and $metadata.PatrickTest54Patch -ne (Get-FileHash "$PSScriptRoot\..\test54\runtime.patch").Hash) { throw 'Test 54 patch mismatch' }
    if ($generation -ge 53 -and $metadata.PatrickTest53Patch -ne (Get-FileHash "$PSScriptRoot\..\test53\runtime.patch").Hash) { throw 'Test 53 patch mismatch' }
    if ($generation -ge 52 -and $metadata.PatrickTest52Patch -ne (Get-FileHash "$PSScriptRoot\..\test52\runtime.patch").Hash) { throw 'Test 52 patch mismatch' }
    if ($generation -ge 51 -and $metadata.PatrickTest51Patch -ne (Get-FileHash "$PSScriptRoot\..\test51\runtime.patch").Hash) { throw 'Test 51 patch mismatch' }
    if ($generation -ge 50 -and $metadata.PatrickTest50Patch -ne (Get-FileHash "$PSScriptRoot\..\test50\runtime.patch").Hash) { throw 'Test 50 patch mismatch' }
    if ($generation -ge 49 -and $metadata.PatrickTest49Patch -ne (Get-FileHash "$PSScriptRoot\..\test49\runtime.patch").Hash) { throw 'Test 49 patch mismatch' }
    if ($generation -ge 48 -and $metadata.PatrickTest48Patch -ne (Get-FileHash "$PSScriptRoot\..\test48\runtime.patch").Hash) { throw 'Test 48 patch mismatch' }
    if ($generation -ge 47 -and $metadata.PatrickTest47Patch -ne (Get-FileHash "$PSScriptRoot\..\test47\runtime.patch").Hash) { throw 'Test 47 patch mismatch' }
    if ($generation -ge 46 -and $metadata.PatrickTest46Patch -ne (Get-FileHash "$PSScriptRoot\..\test46\runtime.patch").Hash) { throw 'Test 46 patch mismatch' }
    if ($generation -ge 45 -and $metadata.PatrickTest45Patch -ne (Get-FileHash "$PSScriptRoot\..\test45\runtime.patch").Hash) { throw 'Test 45 patch mismatch' }
    if ($generation -ge 44 -and $metadata.PatrickTest44Patch -ne (Get-FileHash "$PSScriptRoot\..\test44\runtime.patch").Hash) { throw 'Test 44 patch mismatch' }
    if ($generation -ge 43 -and $metadata.PatrickTest43Patch -ne (Get-FileHash "$PSScriptRoot\..\test43\runtime.patch").Hash) { throw 'Test 43 patch mismatch' }
    if ($generation -ge 42 -and $metadata.PatrickTest42Patch -ne (Get-FileHash "$PSScriptRoot\..\test42\runtime.patch").Hash) { throw 'Test 42 patch mismatch' }
    if ($generation -ge 41 -and $metadata.PatrickTest41Patch -ne (Get-FileHash "$PSScriptRoot\..\test41\runtime.patch").Hash) { throw 'Test 41 patch mismatch' }
    if ($generation -ge 40 -and $metadata.PatrickTest40Patch -ne (Get-FileHash "$PSScriptRoot\..\test40\runtime.patch").Hash) { throw 'Test 40 patch mismatch' }
    if ($generation -ge 39 -and $metadata.PatrickTest39Patch -ne (Get-FileHash "$PSScriptRoot\..\test39\runtime.patch").Hash) { throw 'Test 39 patch mismatch' }
    if ($generation -ge 38 -and $metadata.PatrickTest38Patch -ne (Get-FileHash "$PSScriptRoot\..\test38\runtime.patch").Hash) { throw 'Test 38 patch mismatch' }
    if ($generation -ge 37 -and $metadata.PatrickTest37Patch -ne (Get-FileHash "$PSScriptRoot\..\test37\runtime.patch").Hash) { throw 'Test 37 patch mismatch' }
    if ($generation -ge 36 -and $metadata.PatrickTest36Patch -ne (Get-FileHash "$PSScriptRoot\..\test36\runtime.patch").Hash) { throw 'Test 36 patch mismatch' }
    if ($generation -ge 35 -and $metadata.PatrickTest35Patch -ne (Get-FileHash "$PSScriptRoot\..\test35\runtime.patch").Hash) { throw 'Test 35 patch mismatch' }
    if ($generation -ge 34 -and $metadata.PatrickTest34Patch -ne (Get-FileHash "$PSScriptRoot\..\test34\runtime.patch").Hash) { throw 'Test 34 patch mismatch' }
    if ($generation -ge 33 -and $metadata.PatrickTest33Patch -ne (Get-FileHash "$PSScriptRoot\..\test33\runtime.patch").Hash) { throw 'Test 33 patch mismatch' }
    if ($generation -ge 32 -and $metadata.PatrickTest32Patch -ne (Get-FileHash "$PSScriptRoot\..\test32\runtime.patch").Hash) { throw 'Test 32 patch mismatch' }
    if ($generation -ge 31 -and $metadata.PatrickTest31Patch -ne (Get-FileHash "$PSScriptRoot\..\test31\runtime.patch").Hash) { throw 'Test 31 patch mismatch' }
    if ($generation -ge 30 -and $metadata.PatrickTest30Patch -ne (Get-FileHash "$PSScriptRoot\..\test30\runtime.patch").Hash) { throw 'Test 30 patch mismatch' }
    if ($generation -ge 29 -and $metadata.PatrickTest29Patch -ne (Get-FileHash "$PSScriptRoot\..\test29\runtime.patch").Hash) { throw 'Test 29 patch mismatch' }
    if ($generation -ge 28 -and $metadata.PatrickTest28Patch -ne (Get-FileHash "$PSScriptRoot\..\test28\runtime.patch").Hash) { throw 'Test 28 patch mismatch' }
    if ($generation -ge 27 -and $metadata.PatrickTest27Patch -ne (Get-FileHash "$PSScriptRoot\..\test27\runtime.patch").Hash) { throw 'Test 27 patch mismatch' }
    if ($generation -ge 26 -and $metadata.PatrickTest26Patch -ne (Get-FileHash "$PSScriptRoot\..\test26\runtime.patch").Hash) { throw 'Test 26 patch mismatch' }
    if ($generation -ge 25 -and $metadata.PatrickTest25Patch -ne (Get-FileHash "$PSScriptRoot\..\test25\runtime.patch").Hash) { throw 'Test 25 patch mismatch' }
    if ($generation -ge 24 -and $metadata.PatrickTest24Patch -ne (Get-FileHash "$PSScriptRoot\..\test24\runtime.patch").Hash) { throw 'Test 24 patch mismatch' }
    if ($generation -ge 24 -and $metadata.PatrickDiscovery24Patch -ne (Get-FileHash "$PSScriptRoot\..\test24\discovery.patch").Hash) { throw 'Test 24 discovery patch mismatch' }
    if ($generation -ge 23 -and $metadata.PatrickTest23Patch -ne (Get-FileHash "$PSScriptRoot\..\test23\runtime.patch").Hash) { throw 'Test 23 patch mismatch' }
    if ($generation -ge 22 -and $metadata.PatrickTest22Patch -ne (Get-FileHash "$PSScriptRoot\..\test22\runtime.patch").Hash) { throw 'Test 22 patch mismatch' }
    if ($generation -ge 21 -and $metadata.PatrickTest21Patch -ne (Get-FileHash "$PSScriptRoot\..\test21\runtime.patch").Hash) { throw 'Test 21 patch mismatch' }
    if ($generation -ge 20 -and $metadata.PatrickTest20Patch -ne (Get-FileHash "$PSScriptRoot\..\test20\runtime.patch").Hash) { throw 'Test 20 patch mismatch' }
    if ($generation -ge 19 -and $metadata.PatrickTest19Patch -ne (Get-FileHash "$PSScriptRoot\..\test19\runtime.patch").Hash) { throw 'Test 19 patch mismatch' }
    if ($generation -ge 18 -and $metadata.PatrickTest18Patch -ne (Get-FileHash "$PSScriptRoot\..\test18\runtime.patch").Hash) { throw 'Test 18 patch mismatch' }
    if ($generation -ge 17 -and $metadata.PatrickCache17Patch -ne (Get-FileHash "$PSScriptRoot\..\test17\cache.patch").Hash) { throw 'Cache verifier and build do not match. Update the prerelease branch.' }
    if ($generation -ge 17 -and $metadata.PatrickTest17Patch -ne (Get-FileHash "$PSScriptRoot\..\test17\runtime.patch").Hash) { throw 'Test 17 patch mismatch' }
    if ($generation -ge 16 -and $metadata.PatrickTest16Patch -ne (Get-FileHash "$PSScriptRoot\..\test16\runtime.patch").Hash) { throw 'Test 16 patch mismatch' }
    if ($generation -ge 16 -and $metadata.PatrickAssets16Patch -ne (Get-FileHash "$PSScriptRoot\..\test16\assets.patch").Hash) { throw 'Test 16 asset patch mismatch' }
    if ($generation -ge 15 -and $metadata.PatrickHybridPatch -ne (Get-FileHash "$PSScriptRoot\..\test15\hybrid.patch").Hash) { throw 'Test 15 hybrid patch mismatch' }
    if ($generation -ge 15 -and $metadata.PatrickTest15Patch -ne (Get-FileHash "$PSScriptRoot\..\test15\runtime.patch").Hash) { throw 'Test 15 patch mismatch' }
    if ($generation -ge 14 -and $metadata.PatrickTest14Patch -ne (Get-FileHash "$PSScriptRoot\..\test14\runtime.patch").Hash) { throw 'Test 14 patch mismatch' }
    if ($generation -ge 13 -and $metadata.PatrickTest13Patch -ne (Get-FileHash "$PSScriptRoot\..\test13\runtime.patch").Hash) { throw 'Test 13 patch mismatch' }
    if ($generation -ge 12 -and $metadata.PatrickTest12Patch -ne (Get-FileHash "$PSScriptRoot\..\test12\runtime.patch").Hash) { throw 'Test 12 patch mismatch' }
    if ($generation -ge 11 -and $metadata.PatrickTest11Patch -ne (Get-FileHash "$PSScriptRoot\..\test11\runtime.patch").Hash) { throw 'Test 11 patch mismatch' }
    if ($generation -ge 10 -and $metadata.PatrickTest10Patch -ne (Get-FileHash "$PSScriptRoot\..\test10\runtime.patch").Hash) { throw 'Patrick Test 10 runtime mismatch' }
    if ($generation -ge 9 -and $metadata.PatrickTest9Patch -ne (Get-FileHash "$PSScriptRoot\..\test9\runtime.patch").Hash) { throw 'Patrick Test 9 runtime mismatch' }
    if ($generation -ge 8 -and $metadata.PatrickTest8Patch -ne (Get-FileHash "$PSScriptRoot\..\test8\runtime.patch").Hash) { throw 'Patrick Test 8 runtime mismatch' }
    if ($generation -ge 7 -and $metadata.PatrickTest7Startup -ne (Get-FileHash "$PSScriptRoot\..\test7\startup.patch").Hash) { throw 'Test 7 startup patch mismatch. Update the prerelease branch.' }
    if ($generation -ge 7 -and $metadata.PatrickTest7Patch -ne (Get-FileHash "$PSScriptRoot\..\test7\runtime.patch").Hash) { throw 'Test 7 patch mismatch' }
    if ($generation -ge 6 -and $metadata.PatrickTest6Patch -ne (Get-FileHash "$PSScriptRoot\..\test6\runtime.patch").Hash) { throw 'Test 6 patch mismatch' }
    if ($generation -ge 5 -and $metadata.PatrickTest5Patch -ne (Get-FileHash "$PSScriptRoot\..\test5\runtime.patch").Hash) { throw 'Test 5 patch mismatch' }
    if ($generation -ge 4) {
        if ($metadata.PatrickTest4Patch -ne (Get-FileHash "$PSScriptRoot\..\test4\runtime.patch").Hash) { throw 'Test 4 patch mismatch' }
        $audit = $true
    }
    if ($audit -ne $metadata.ContainsKey('PatrickDiagnostics')) { throw 'Unexpected runtime instrumentation.' }
    if ($audit -and $metadata.PatrickDiagnostics -ne (Get-FileHash "$PSScriptRoot\..\test3\diagnostics.patch").Hash) {
        throw 'The Windows diagnostic probes differ from the local patch. Update the branch.'
    }
    if ($metadata.PatrickPatch -ne (Get-FileHash "$PSScriptRoot\runtime.patch").Hash -or
        $metadata.PatrickTest3Patch -ne (Get-FileHash "$PSScriptRoot\..\test3\runtime.patch").Hash) {
        throw 'The local patch chain differs from the tested Windows build. Update the prerelease branch.'
    }
}
$exe = Join-Path $target 'release\vodka.exe'
if ($metadata.PatrickCommit -ne $Pin.commit -or $metadata.Tests -notlike 'passed*' -or
    $metadata.ExeSHA256 -ne (Get-FileHash -LiteralPath $exe).Hash -or
    $metadata.ExeSHA256 -ne $Pin.exe_sha256 -or !$metadata.BuildId) { throw 'Build identity or native tests invalid.' }
[void][IO.Directory]::CreateDirectory($Runtime)
foreach ($entry in $entries.PSObject.Properties) {
    $rel = $entry.Name
    if ($rel -notmatch '^(launch-larp-nomesh\.ps1|(?:[a-z0-9_.-]+/)*[a-z0-9_.-]+\.dll)$' -or
        $rel -match '(^|/)\.\.?/' -or $rel -like 'shader-replace/*') { continue }
    $src = Join-Path $Installed $rel
    $dest = Join-Path $Runtime $rel
    Assert-PlainPath $src
    if ((Get-FileHash -LiteralPath $src).Hash -ne $entry.Value) { throw "Damaged launcher dependency: $rel" }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
    [IO.File]::Copy($src,$dest,$false)
}
foreach ($dep in 'Launch-LARP-NoMesh.ps1','SDL3.dll') {
    if (!(Test-Path -LiteralPath (Join-Path $Runtime $dep))) { throw "Missing $dep" }
}
if ($generation -ge 11) {
    $sampler = "$target\release\PatrickAmd.exe"
    if ($Pin.amd_sha256 -notmatch '^[a-f0-9]{64}$' -or (Get-FileHash -LiteralPath $sampler).Hash -ne $Pin.amd_sha256) { throw 'AMD sampler mismatch' }
    Copy-Item -LiteralPath $sampler,"$target\release\ADLX-LICENSE.txt" -Destination $Runtime
}
Move-Item -LiteralPath $exe -Destination (Join-Path $Runtime 'vodka.exe')
Move-Item -LiteralPath (Join-Path $target 'shader-replace') -Destination $Runtime
Copy-Item -LiteralPath $report -Destination (Join-Path $Runtime 'test16-runtime-build.txt')
Copy-Item -LiteralPath (Join-Path $staged 'candidate-test16.json') -Destination (Join-Path $Runtime 'SOURCE-LEDGER.json')
Set-Content (Join-Path $Runtime 'BUILD-ID.txt') $metadata.BuildId -Encoding Ascii
Set-Content (Join-Path $Runtime 'VERSION.txt') "patrick-1.0.2-test$generation" -Encoding Ascii
Set-Content (Join-Path $Runtime '.patrick-test16-v080-candidate') 'supported' -Encoding Ascii
