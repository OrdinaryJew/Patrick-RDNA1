# Run in a clean Windows build environment with the 1.0.1 recipe checked out separately.
[CmdletBinding()]
param([switch]$Test2,[switch]$Test3,[switch]$Diagnostics,[switch]$Test4,[switch]$Test5,[switch]$Test6,[switch]$Test7,[switch]$Test8,[switch]$Test9,[switch]$Test10,[switch]$Test11,[switch]$Test12,[switch]$Test13,[switch]$Test14,[switch]$Test15,[switch]$Test16,[switch]$Test17,[switch]$Test18,[switch]$Test19,[switch]$Test20,[switch]$Test21,[switch]$Test22,[switch]$Test23,[switch]$Test24,[switch]$Test25,[switch]$Test26,[switch]$Test27,[Parameter(Mandatory)][string]$Recipe,
      [Parameter(Mandatory)][string]$SourceRoot,
      [ValidateSet('Tests','Release','All')][string]$Phase='All')
$ErrorActionPreference = 'Stop'
if ($Test27) { $Test26 = $true }
if ($Test26) { $Test25 = $true }
if ($Test25) { $Test24 = $true }
if ($Test24) { $Test23 = $true }
if ($Test23) { $Test22 = $true }
if ($Test22) { $Test21 = $true }
if ($Test21) { $Test20 = $true }
if ($Test20) { $Test19 = $true }
if ($Test19) { $Test18 = $true }
if ($Test18) { $Test17 = $true }
if ($Test17) { $Test16 = $true }
if ($Test16) { $Test15 = $true }
if ($Test15) { $Test14 = $true }
if ($Test14) { $Test13 = $true }
if ($Test13) { $Test12 = $true }
if ($Test12) { $Test11 = $true }
if ($Test11) { $Test10 = $true }
if ($Test10) { $Test9 = $true }
if ($Test9) { $Test8 = $true }
if ($Test8) { $Test7 = $true }
if ($Test7) { $Test6 = $true }
if ($Test6) { $Test5 = $true }
if ($Test5) { $Test4 = $true }
if ($Test4) { $Test3 = $true; $Diagnostics = $true }
if ($Diagnostics -and !$Test3) { throw 'Diagnostics requires Test 3' }
$pin = '5806dd798f8cc609c9e94d33e8e1f4915ab72b12'
if ((git -C $Recipe rev-parse HEAD) -ne $pin -or $LASTEXITCODE) { throw 'Incorrect recipe revision' }
if (git -C $Recipe status --porcelain --untracked-files=no) { throw 'Modified build recipe' }
$base = Join-Path $Recipe 'Build-Patrick-Test16.ps1'
$patch = (Resolve-Path (Join-Path $PSScriptRoot 'runtime.patch')).Path
$body = [IO.File]::ReadAllText($base)
# The original origin no longer serves this commit. Change only the
# transport. The pinned recipe verifies the exact commit and tree before use.
if ($Test14) {
    $origin = 'https://github.com/skuza-oss/vodka.git'
    if (!$body.Contains($origin) -or !$body.Contains('f6aff8e7f8bc2568f8f46377d91a373c3fb1cd41')) {
        throw 'Unexpected upstream recipe'
    }
    $body = $body.Replace($origin,'https://github.com/isitrunningonounce/anachronic.git')
}
$boundary = '# All Rust changes are checked in as unified diffs against the pinned candidate.'
if ($body.Split([string[]]@($boundary),[StringSplitOptions]::None).Count -ne 2) { throw 'Recipe boundary changed' }
$hook = @'
foreach ($trialPatch in ($env:PATRICK_PATCH -split [IO.Path]::PathSeparator)) {
foreach ($args102 in @('--check','--verbose','--reverse')) {
    $options = @('-C',$SourceRoot,'apply',$destination,'--whitespace=error-all',$args102)
    if ($args102 -eq '--reverse') { $options += '--check' }
    Invoke-Checked git ($options + $trialPatch)
}
}
if (!(Select-String -LiteralPath (Join-Path $Candidate 'crates/larp-gpu/src/benchmark.rs') -SimpleMatch 'ambient_ok_total' -Quiet)) { throw 'Probe patch missing' }
'@
$runner = Join-Path $Recipe 'Patrick102.generated.ps1'
if (Test-Path $runner) { throw 'Use a fresh recipe checkout' }
$old = $env:PATRICK_PATCH
try {
    $env:PATRICK_PATCH = $patch
    if ($Test2 -or $Test3) {
        $second = (Resolve-Path "$PSScriptRoot/../test2/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $second
    }
    if ($Test3) {
        $third = (Resolve-Path "$PSScriptRoot/../test3/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $third
        # Alternate transport for exactly the same commit. Keep the recipe's
        # tree and per-file verification before any patches can be applied.
        $body = $body.Replace('https://github.com/skuza-oss/vodka.git','https://github.com/LuckyVand/Vodka_AMD_Low_End_PC.git')
    }
    if ($Diagnostics) {
        $audit = (Resolve-Path "$PSScriptRoot/../test3/diagnostics.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $audit
    }
    if ($Test4) {
        $fourth = (Resolve-Path "$PSScriptRoot/../test4/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fourth
    }
    if ($Test5) {
        $fifth = (Resolve-Path "$PSScriptRoot/../test5/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fifth
    }
    if ($Test6) {
        $sixth = (Resolve-Path "$PSScriptRoot/../test6/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $sixth
    }
    if ($Test7) {
        $seventh = (Resolve-Path "$PSScriptRoot/../test7/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $seventh
        $startup = (Resolve-Path "$PSScriptRoot/../test7/startup.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $startup
    }
    if ($Test8) {
        $eighth = (Resolve-Path "$PSScriptRoot/../test8/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $eighth
    }
    if ($Test9) {
        $ninth = (Resolve-Path "$PSScriptRoot/../test9/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $ninth
    }
    if ($Test10) {
        $tenth = (Resolve-Path "$PSScriptRoot/../test10/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $tenth
    }
    if ($Test11) {
        $eleventh = (Resolve-Path "$PSScriptRoot/../test11/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $eleventh
    }
    if ($Test12) {
        $twelfth = (Resolve-Path "$PSScriptRoot/../test12/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twelfth
    }
    if ($Test13) {
        $thirteenth = (Resolve-Path "$PSScriptRoot/../test13/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirteenth
    }
    if ($Test14) {
        $fourteenth = (Resolve-Path "$PSScriptRoot/../test14/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fourteenth
    }
    if ($Test15) {
        $fifteenth = (Resolve-Path "$PSScriptRoot/../test15/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fifteenth
        $hybrid = (Resolve-Path "$PSScriptRoot/../test15/hybrid.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $hybrid
    }
    if ($Test16) {
        $sixteenth = (Resolve-Path "$PSScriptRoot/../test16/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $sixteenth
        $assets16 = (Resolve-Path "$PSScriptRoot/../test16/assets.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $assets16
    }
    if ($Test17) {
        $seventeenth = (Resolve-Path "$PSScriptRoot/../test17/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $seventeenth
        $cache17 = (Resolve-Path "$PSScriptRoot/../test17/cache.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $cache17
        $testPackages = "'-p','larp-game','-p','larp-gpu'"
        if (!$body.Contains($testPackages)) { throw 'Native test package list changed' }
        $body = $body.Replace($testPackages, "'-p','larp-pipeline'," + $testPackages)
    }
    if ($Test18) {
        $eighteenth = (Resolve-Path "$PSScriptRoot/../test18/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $eighteenth
    }
    if ($Test19) {
        $nineteenth = (Resolve-Path "$PSScriptRoot/../test19/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $nineteenth
    }
    if ($Test20) {
        $twentieth = (Resolve-Path "$PSScriptRoot/../test20/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentieth
    }
    if ($Test21) {
        $twentyFirst = (Resolve-Path "$PSScriptRoot/../test21/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentyFirst
    }
    if ($Test22) {
        $twentySecond = (Resolve-Path "$PSScriptRoot/../test22/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentySecond
    }
    if ($Test23) {
        $twentyThird = (Resolve-Path "$PSScriptRoot/../test23/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentyThird
    }
    if ($Test24) {
        $twentyFourth = (Resolve-Path "$PSScriptRoot/../test24/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentyFourth
        $discovery = (Resolve-Path "$PSScriptRoot/../test24/discovery.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $discovery
    }
    if ($Test25) {
        $twentyFifth = (Resolve-Path "$PSScriptRoot/../test25/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentyFifth
    }
    if ($Test26) {
        $twentySixth = (Resolve-Path "$PSScriptRoot/../test26/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentySixth
    }
    if ($Test27) {
        $twentySeventh = (Resolve-Path "$PSScriptRoot/../test27/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentySeventh
    }
    [IO.File]::WriteAllText($runner,$body.Replace($boundary,$hook))
    & $runner -SourceRoot $SourceRoot -Phase $Phase
    if ($Phase -ne 'Tests') {
        $report = Join-Path $SourceRoot 'test16-build-only-result.txt'
        Add-Content $report "PatrickPatch=$((Get-FileHash $patch).Hash)"
        if ($Test2 -or $Test3) { Add-Content $report "PatrickTest2Patch=$((Get-FileHash $second).Hash)" }
        if ($Test3) { Add-Content $report "PatrickTest3Patch=$((Get-FileHash $third).Hash)" }
        if ($Test4) { Add-Content $report "PatrickTest4Patch=$((Get-FileHash $fourth).Hash)" }
        if ($Test5) { Add-Content $report "PatrickTest5Patch=$((Get-FileHash $fifth).Hash)" }
        if ($Test6) { Add-Content $report "PatrickTest6Patch=$((Get-FileHash $sixth).Hash)" }
        if ($Test10) { Add-Content $report "PatrickTest10Patch=$((Get-FileHash $tenth).Hash)" }
        if ($Test11) { Add-Content $report "PatrickTest11Patch=$((Get-FileHash $eleventh).Hash)" }
        if ($Test12) { Add-Content $report "PatrickTest12Patch=$((Get-FileHash $twelfth).Hash)" }
        if ($Test13) { Add-Content $report "PatrickTest13Patch=$((Get-FileHash $thirteenth).Hash)" }
        if ($Test14) { Add-Content $report "PatrickTest14Patch=$((Get-FileHash $fourteenth).Hash)" }
        if ($Test27) { Add-Content $report "PatrickTest27Patch=$((Get-FileHash $twentySeventh).Hash)" }
        if ($Test26) { Add-Content $report "PatrickTest26Patch=$((Get-FileHash $twentySixth).Hash)" }
        if ($Test25) { Add-Content $report "PatrickTest25Patch=$((Get-FileHash $twentyFifth).Hash)" }
        if ($Test24) { Add-Content $report "PatrickTest24Patch=$((Get-FileHash $twentyFourth).Hash)" }
        if ($Test24) { Add-Content $report "PatrickDiscovery24Patch=$((Get-FileHash $discovery).Hash)" }
        if ($Test23) { Add-Content $report "PatrickTest23Patch=$((Get-FileHash $twentyThird).Hash)" }
        if ($Test22) { Add-Content $report "PatrickTest22Patch=$((Get-FileHash $twentySecond).Hash)" }
        if ($Test21) { Add-Content $report "PatrickTest21Patch=$((Get-FileHash $twentyFirst).Hash)" }
        if ($Test20) { Add-Content $report "PatrickTest20Patch=$((Get-FileHash $twentieth).Hash)" }
        if ($Test19) { Add-Content $report "PatrickTest19Patch=$((Get-FileHash $nineteenth).Hash)" }
        if ($Test18) { Add-Content $report "PatrickTest18Patch=$((Get-FileHash $eighteenth).Hash)" }
        if ($Test17) {
            Add-Content $report "PatrickTest17Patch=$((Get-FileHash $seventeenth).Hash)"
            Add-Content $report "PatrickCache17Patch=$((Get-FileHash $cache17).Hash)"
        }
        if ($Test16) { Add-Content $report "PatrickAssets16Patch=$((Get-FileHash $assets16).Hash)" }
        if ($Test16) { Add-Content $report "PatrickTest16Patch=$((Get-FileHash $sixteenth).Hash)" }
        if ($Test15) { Add-Content $report "PatrickHybridPatch=$((Get-FileHash $hybrid).Hash)" }
        if ($Test15) { Add-Content $report "PatrickTest15Patch=$((Get-FileHash $fifteenth).Hash)" }
        if ($Test9) { Add-Content $report "PatrickTest9Patch=$((Get-FileHash $ninth).Hash)" }
        if ($Test8) { Add-Content $report "PatrickTest8Patch=$((Get-FileHash $eighth).Hash)" }
        if ($Test7) { Add-Content $report "PatrickTest7Startup=$((Get-FileHash $startup).Hash)" }
        if ($Test7) { Add-Content $report "PatrickTest7Patch=$((Get-FileHash $seventh).Hash)" }
        if ($Diagnostics) { Add-Content $report "PatrickDiagnostics=$((Get-FileHash $audit).Hash)" }
        Add-Content $report "PatrickCommit=$env:GITHUB_SHA"
    }
} finally {
    $env:PATRICK_PATCH = $old
    Remove-Item -LiteralPath $runner -ErrorAction SilentlyContinue
}
