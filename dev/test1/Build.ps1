# Run in a clean Windows build environment with the 1.0.1 recipe checked out separately.
[CmdletBinding()]
param([switch]$Test2,[switch]$Test3,[switch]$Diagnostics,[switch]$Test4,[switch]$Test5,[switch]$Test6,[switch]$Test7,[switch]$Test8,[switch]$Test9,[switch]$Test10,[switch]$Test11,[switch]$Test12,[switch]$Test13,[switch]$Test14,[switch]$Test15,[switch]$Test16,[switch]$Test17,[switch]$Test18,[switch]$Test19,[switch]$Test20,[switch]$Test21,[switch]$Test22,[switch]$Test23,[switch]$Test24,[switch]$Test25,[switch]$Test26,[switch]$Test27,[switch]$Test28,[switch]$Test29,[switch]$Test30,[switch]$Test31,[switch]$Test32,[switch]$Test33,[switch]$Test34,[switch]$Test35,[switch]$Test36,[switch]$Test37,[switch]$Test38,[switch]$Test39,[switch]$Test40,[switch]$Test41,[switch]$Test42,[switch]$Test43,[switch]$Test44,[switch]$Test45,[switch]$Test46,[switch]$Test47,[switch]$Test48,[switch]$Test49,[switch]$Test50,[switch]$Test51,[switch]$Test52,[switch]$Test53,[switch]$Test54,[switch]$Test55,[switch]$Test56,[switch]$Test57,[switch]$Test58,[switch]$Test59,[switch]$Test60,[switch]$Test61,[switch]$Test62,[Parameter(Mandatory)][string]$Recipe,
      [Parameter(Mandatory)][string]$SourceRoot,
      [ValidateSet('Tests','Release','All')][string]$Phase='All')
$ErrorActionPreference = 'Stop'
if ($Test62) { $Test61 = $true }
if ($Test61) { $Test60 = $true }
if ($Test60) { $Test59 = $true }
if ($Test59) { $Test58 = $true }
if ($Test58) { $Test57 = $true }
if ($Test57) { $Test56 = $true }
if ($Test56) { $Test55 = $true }
if ($Test55) { $Test54 = $true }
if ($Test54) { $Test53 = $true }
if ($Test53) { $Test52 = $true }
if ($Test52) { $Test51 = $true }
if ($Test51) { $Test50 = $true }
if ($Test50) { $Test49 = $true }
if ($Test49) { $Test48 = $true }
if ($Test48) { $Test47 = $true }
if ($Test47) { $Test46 = $true }
if ($Test46) { $Test45 = $true }
if ($Test45) { $Test44 = $true }
if ($Test44) { $Test43 = $true }
if ($Test43) { $Test42 = $true }
if ($Test42) { $Test41 = $true }
if ($Test41) { $Test40 = $true }
if ($Test40) { $Test39 = $true }
if ($Test39) { $Test38 = $true }
if ($Test38) { $Test37 = $true }
if ($Test37) { $Test36 = $true }
if ($Test36) { $Test35 = $true }
if ($Test35) { $Test34 = $true }
if ($Test34) { $Test33 = $true }
if ($Test33) { $Test32 = $true }
if ($Test32) { $Test31 = $true }
if ($Test31) { $Test30 = $true }
if ($Test30) { $Test29 = $true }
if ($Test29) { $Test28 = $true }
if ($Test28) { $Test27 = $true }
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
# Capture the precise previous compiler inputs in this disposable build
# tree. The shipping archive contains only the calculated digests.
$parent=Split-Path (Split-Path $trialPatch -Parent) -Leaf
if ($parent -eq 'test39' -or $parent -eq 'test33' -or $parent -in 'test27','test28' -and $env:PATRICK_PATCH -match 'test28[\\/]runtime\.patch') {
    $snapshot = if ($parent -eq 'test39') { 38 } elseif ($parent -eq 'test27') { 26 } elseif ($parent -eq 'test33') { 32 } else { 27 }
    $snap = Join-Path $Candidate "target/patrick-key$snapshot"
    [void][IO.Directory]::CreateDirectory($snap)
    foreach ($part in 'Cargo.toml','build.rs','translation_format.rs','src') {
        Copy-Item -LiteralPath "$Candidate/crates/larp-shader/$part" -Destination $snap -Recurse
    }
    Copy-Item -LiteralPath "$Candidate/crates/larp-gpu/src/shader_cache.rs" -Destination $snap
    if ($snapshot -eq 27) {
        $src=[IO.File]::ReadAllText("$snap/shader_cache.rs")
        $begin=$src.IndexOf('fn hash_source_normalized(')
        $end=$src.IndexOf('struct BuildState {',$begin)
        if ($begin -lt 0 -or $end -le $begin) { throw 'Missing shader source normalizer' }
        [IO.File]::WriteAllText("$snap/normalizer.rs",$src.Substring($begin,$end-$begin))
    }
}
foreach ($args102 in @('--check','--verbose','--reverse')) {
    $options = @('-C',$SourceRoot,'apply',$destination,'--whitespace=error-all',$args102)
    if ($args102 -eq '--reverse') { $options += '--check' }
    Invoke-Checked git ($options + $trialPatch)
}
}
# Permit historical identities for unchanged translation modes only for
# the audited direct-only emitter diff. Any future general change must
# qualify its affected modes separately before it can share a namespace.
if ($env:PATRICK_PATCH -match 'test28[\\/]runtime\.patch') {
    $pins28=@{
        'src/emit/bitcode.rs'='dd054eb15a5c1cebacf02090a2cd8d1905c1d4186a802f5cf3955efda8a32d0f'
        'src/emit/lower.rs'='f63c7ab494f114550ee20c44375e9fda296e1710599d7ec30abab8c34dff59eb'
        'src/emit/mesh_emu.rs'='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        'src/emit/mod.rs'='27507a03f5fd7e411338445d8f63843ab7b73ec0702746c8f0d0f7e8b67fca09'
        'shader_cache.rs'='39e90e207c9b002db9ef05f61518e40ddadd1f4898fafdbb78f821190dfd4770'
    }
    if ($env:PATRICK_PATCH -match 'test29[\\/]runtime\.patch') {
        # Only the reviewed direct vertex lowering and derived asset lookups
        # may change while the ordinary translator key remains shared.
        $pins28['src/emit/bitcode.rs']='f409f47220a11fbf0c26e873957b9e8eabd3571595f6a263d6d66893fe146d8b'
        $pins28['src/emit/lower.rs']='4ae361dc3e7b7a08733ef2a06b959e06a0f5e4633b582883dd25a5fac6f1c26b'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='27507a03f5fd7e411338445d8f63843ab7b73ec0702746c8f0d0f7e8b67fca09'
        $pins28['shader_cache.rs']='026020a69460fe10c973a94cf50ab4b5da9f2e47ac1c4d54b55b4c79517ef1e5'
    }
    if ($env:PATRICK_PATCH -match 'test30[\\/]runtime\.patch') {
        # Only the reviewed direct vertex lowering and derived asset lookups
        # may change while the ordinary translator key remains shared.
        $pins28['src/emit/bitcode.rs']='595d8321092ce2509937c017e810138a866de1fdd6ef518d9cf77e96d8e14295'
        $pins28['src/emit/lower.rs']='4ae361dc3e7b7a08733ef2a06b959e06a0f5e4633b582883dd25a5fac6f1c26b'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='27507a03f5fd7e411338445d8f63843ab7b73ec0702746c8f0d0f7e8b67fca09'
        $pins28['shader_cache.rs']='ed6301400ad302aad60ec82a3e2c06e2f096c01912f5754bbe1b26ee5554b23b'
    }
    if ($env:PATRICK_PATCH -match 'test31[\\/]runtime\.patch') {
        # Only the reviewed direct vertex lowering and derived asset lookups
        # may change while the ordinary translator key remains shared.
        $pins28['src/emit/bitcode.rs']='90c628841e48912c70dd88268acd3ad300a120a72ed8e94b9639b440f3154f60'
        $pins28['src/emit/lower.rs']='4ae361dc3e7b7a08733ef2a06b959e06a0f5e4633b582883dd25a5fac6f1c26b'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='4b870dac152cf3e1632e6dd4acccecc62fb2817c6ac983ff1ee0bdbc2fa87567'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='d6b1f8cc2937c1d1373135672e9129d72bb8a1853a95ffbcbffe82dc4d2a2662'
    }
    if ($env:PATRICK_PATCH -match 'test32[\\/]runtime\.patch') {
        # The versioned compute modes and direct vertex paths have private
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='0672fdbabb885b404b77fc6e14d6fad9075eef6cc9794c432d42c1d1d456e01b'
        $pins28['src/emit/lower.rs']='6f8f8cb5968bc58c221a6f7c01e5ea63e4abd1074f455915ce36e0bf8ea2e48e'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='bafb91e9c733aadabab105016922313d6e21b4d7bde53059fba05a26dfe5125b'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='bb97d54cb1f9ef78bf0bcd7b2ba659b837d44ba97902c2d3dd73d04ec2d101a9'
    }
    if ($env:PATRICK_PATCH -match 'test33[\\/]runtime\.patch') {
        # The versioned compute modes and direct vertex paths have private
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='197a52ee33c3a12cdc9879de410bd0b4b5692d1217888bed3c636aef0987e74a'
        $pins28['src/emit/lower.rs']='64241cca050faabc04832c6a5fe9cf83b833f1aa0378ab495c6820022bd8ed5e'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='0d35ef348203c7f41e0c6836e4b4b102cb124ad8df4862ef001bee2fb5242245'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='fd69136094a85d7c072afe37858b3a24a7a402864d601de00014124e3c986df5'
    }
    if ($env:PATRICK_PATCH -match 'test36[\\/]runtime\.patch') {
        # The selected Test 36 compute and pixel variants have private
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='b245c40089e400520851040332da6ea09a6c05bc51e77135ef6fa3fca92dda5f'
        $pins28['src/emit/lower.rs']='08c06e131cf15e9c9726594b05d7567917db6efd646e2df31fcfc92407270327'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='eecfbcd1413fa0e588956d37080328f76fc79449cb8b7bd919b895d9e1e6deac'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='aedfc906e464429339365246b95d379d67b634e8dacdd24c0805d1daf4f3eb74'
    }
    if ($env:PATRICK_PATCH -match 'test37[\\/]runtime\.patch') {
        # The selected Test 37 compute and pixel variants have private
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='3544fe944adb3adf892d0d4d0ea3157d621903657c334bf5bce0bb28e7956746'
        $pins28['src/emit/lower.rs']='0a0845e49e984e1e160aefc888220f4ee3d35d019b404483ff28010d76651c8a'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='c889f0f3500ebaa5ad84a48819284098fd8b41bcf52f77888a5212a744790f7c'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='04d9e877c00bdef58f7c7fd79e8015d66f9d7d46790af0f23d896e6893ae31a1'
    }
    if ($env:PATRICK_PATCH -match 'test38[\\/]runtime\.patch') {
        # The selected Test 38 compute and pixel variants have private
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='3544fe944adb3adf892d0d4d0ea3157d621903657c334bf5bce0bb28e7956746'
        $pins28['src/emit/lower.rs']='0a0845e49e984e1e160aefc888220f4ee3d35d019b404483ff28010d76651c8a'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='c889f0f3500ebaa5ad84a48819284098fd8b41bcf52f77888a5212a744790f7c'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='04d9e877c00bdef58f7c7fd79e8015d66f9d7d46790af0f23d896e6893ae31a1'
    }
    if ($env:PATRICK_PATCH -match 'test39[\\/]runtime\.patch') {
        # The selected Test 39 compute and pixel variants have private
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='8c2f11f537947756d308afd04103af24467069ec37fe12ddc6dc6800c5c5f9b7'
        $pins28['src/emit/lower.rs']='3251cf9ab86324ba5e3cca2299bc47bbd0916a0539a5d48fde72c028fc0076dd'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='bb2a2363ff3e4a62a5e41e5ad5fa4d9c2124a6c6e265d631c15ac3a92dbcf3f4'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='3fc92399bc4f1afcd8223701902ba56e4cfb0726500de25790e4fd8b2da9f69b'
    }
    if ($env:PATRICK_PATCH -match 'test40[\\/]runtime\.patch') {
        # The selected Test 40 compute and pixel variants have private
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='79c78400d7458a3546a304d7825bf9a940f8c329e5bf65c34a58f3523d18dc3c'
        $pins28['src/emit/lower.rs']='5c61db604216ccbd7bc509c61a0e64c228ed68ac8f4a0156779bcda6a0cf366b'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='f01eff308f67d4716e26ce11ce0e83251c8a76b51d9584669f6366c4789e9c4f'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='f65c996f13a981bde40d0ebe9013ce946e034993de6f0c7eafaca6aaad81f6c4'
    }
    if ($env:PATRICK_PATCH -match 'test41[\\/]runtime\.patch') {
        # The indexed vertex decoder has private corner41 cache
        # keys. The baseline and non-target shader keys remain shared.
        $pins28['src/emit/bitcode.rs']='371b8d5e4d64282d24d71073b25280094588a459206a0febd292cde5b3dcd69e'
        $pins28['src/emit/lower.rs']='5c61db604216ccbd7bc509c61a0e64c228ed68ac8f4a0156779bcda6a0cf366b'
        $pins28['src/emit/mesh_emu.rs']='62e209f1e57cf6a246b0a6d146d0854e5a01357d48353abb543bfda07ebb2dd4'
        $pins28['src/emit/mod.rs']='f01eff308f67d4716e26ce11ce0e83251c8a76b51d9584669f6366c4789e9c4f'
        $pins28['src/emit/bary_gs.rs']='42c2bcf70a0e7f230fb01fafa450fbdab31eaf401c77f9f5c079b9add3b4656d'
        $pins28['shader_cache.rs']='2bc085b99594bc1ebe62c6d5a4519dddf154a9a979e11f7a91c76c53c17b5ba5'
    }
    if ($env:PATRICK_PATCH -match 'test46[\\/]runtime\.patch') {
        # Read-only constant-extent analysis. Preserve translation and layout keys.
        $pins28['src/emit/lower.rs']='811658a9fa11b42ae6ddeddfd30c9694a0899977a2d1eb5ec03176d08c01ceaf'
        $pins28['src/emit/mod.rs']='ae08dac810ac846606b360c8a8751a850fc195c0e2315d7f0d06532559dc3050'
    }
    if ($env:PATRICK_PATCH -match 'test47[\\/]runtime\.patch') {
        # Read-only compute access audit. No change to translated shader keys.
        $pins28['src/emit/lower.rs']='74f686eb30042421454b8ea0d51f3973a828b0436143b0bf7f4aa5e29d9ef281'
        $pins28['src/emit/mod.rs']='27787b9bf8e274d6172aaf8d06e5006b7aa8d9f8545f4510a66de6ca47275a5e'
    }
    $shaderRoot=Join-Path $Candidate 'crates/larp-shader'
    $source=@(Get-ChildItem "$shaderRoot/src" -File -Recurse)
    $prev=Join-Path $Candidate 'target/patrick-key27'
    if ($source.Count -ne @(Get-ChildItem "$prev/src" -File -Recurse).Count) { throw 'Shader source membership changed' }
    $alg=[Security.Cryptography.SHA256]::Create()
    try {
        foreach ($file in @($source.FullName)+@("$shaderRoot/Cargo.toml","$shaderRoot/translation_format.rs","$shaderRoot/build.rs","$Candidate/crates/larp-gpu/src/shader_cache.rs")) {
            $rel=if ($file.EndsWith('shader_cache.rs')) { 'shader_cache.rs' } else {
                [IO.Path]::GetRelativePath($shaderRoot,$file).Replace('\','/')
            }
            if ($pins28.ContainsKey($rel)) {
                $bytes=[Text.Encoding]::UTF8.GetBytes([IO.File]::ReadAllText($file).Replace("`r`n","`n"))
                $hash=[BitConverter]::ToString($alg.ComputeHash($bytes)).Replace('-','')
                if ($hash -ne $pins28[$rel]) { throw "Unreviewed translation change in $rel" }
            } elseif ([IO.File]::ReadAllText($file) -cne [IO.File]::ReadAllText("$prev/$rel")) {
                throw "Unexpected shader change in $rel"
            }
        }
    } finally { $alg.Dispose() }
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
    if ($Test28) {
        $twentyEighth = (Resolve-Path "$PSScriptRoot/../test28/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentyEighth
    }
    if ($Test29) {
        $twentyNinth = (Resolve-Path "$PSScriptRoot/../test29/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $twentyNinth
    }
    if ($Test30) {
        $thirtieth = (Resolve-Path "$PSScriptRoot/../test30/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtieth
    }
    if ($Test31) {
        $thirtyFirst = (Resolve-Path "$PSScriptRoot/../test31/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtyFirst
    }
    if ($Test32) {
        $thirtySecond = (Resolve-Path "$PSScriptRoot/../test32/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtySecond
    }
    if ($Test33) {
        $thirtyThird = (Resolve-Path "$PSScriptRoot/../test33/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtyThird
    }
    if ($Test34) {
        $thirtyFourth = (Resolve-Path "$PSScriptRoot/../test34/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtyFourth
    }
    if ($Test35) {
        $thirtyFifth = (Resolve-Path "$PSScriptRoot/../test35/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtyFifth
    }
    if ($Test36) {
        $thirtySixth = (Resolve-Path "$PSScriptRoot/../test36/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtySixth
    }
    if ($Test37) {
        $thirtySeventh = (Resolve-Path "$PSScriptRoot/../test37/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtySeventh
    }
    if ($Test38) {
        $thirtyEighth = (Resolve-Path "$PSScriptRoot/../test38/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtyEighth
    }
    if ($Test39) {
        $thirtyNinth = (Resolve-Path "$PSScriptRoot/../test39/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $thirtyNinth
    }
    if ($Test40) {
        $fortieth = (Resolve-Path "$PSScriptRoot/../test40/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortieth
    }
    if ($Test41) {
        $fortyFirst = (Resolve-Path "$PSScriptRoot/../test41/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortyFirst
    }
    if ($Test42) {
        $fortySecond = (Resolve-Path "$PSScriptRoot/../test42/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortySecond
    }
    if ($Test43) {
        $fortyThird = (Resolve-Path "$PSScriptRoot/../test43/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortyThird
    }
    if ($Test44) {
        $fortyFourth = (Resolve-Path "$PSScriptRoot/../test44/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortyFourth
    }
    if ($Test45) {
        $fortyFifth = (Resolve-Path "$PSScriptRoot/../test45/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortyFifth
    }
    if ($Test46) {
        $fortySixth = (Resolve-Path "$PSScriptRoot/../test46/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortySixth
    }
    if ($Test47) {
        $fortySeventh = (Resolve-Path "$PSScriptRoot/../test47/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortySeventh
    }
    if ($Test48) {
        $fortyEighth = (Resolve-Path "$PSScriptRoot/../test48/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortyEighth
    }
    if ($Test49) {
        $fortyNinth = (Resolve-Path "$PSScriptRoot/../test49/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fortyNinth
    }
    if ($Test50) {
        $fiftieth = (Resolve-Path "$PSScriptRoot/../test50/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftieth
    }
    if ($Test51) {
        $fiftyFirst = (Resolve-Path "$PSScriptRoot/../test51/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftyFirst
    }
    if ($Test52) {
        $fiftySecond = (Resolve-Path "$PSScriptRoot/../test52/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftySecond
    }
    if ($Test53) {
        $fiftyThird = (Resolve-Path "$PSScriptRoot/../test53/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftyThird
    }
    if ($Test54) {
        $fiftyFourth = (Resolve-Path "$PSScriptRoot/../test54/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftyFourth
    }
    if ($Test55) {
        $fiftyFifth = (Resolve-Path "$PSScriptRoot/../test55/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftyFifth
    }
    if ($Test56) {
        $fiftySixth = (Resolve-Path "$PSScriptRoot/../test56/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftySixth
    }
    if ($Test57) {
        $fiftySeventh = (Resolve-Path "$PSScriptRoot/../test57/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftySeventh
    }
    if ($Test58) {
        $fiftyEighth = (Resolve-Path "$PSScriptRoot/../test58/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftyEighth
    }
    if ($Test59) {
        $fiftyNinth = (Resolve-Path "$PSScriptRoot/../test59/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $fiftyNinth
    }
    if ($Test60) {
        $sixtieth = (Resolve-Path "$PSScriptRoot/../test60/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $sixtieth
    }
    if ($Test61) {
        $sixtyFirst = (Resolve-Path "$PSScriptRoot/../test61/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $sixtyFirst
    }
    if ($Test62) {
        $sixtySecond = (Resolve-Path "$PSScriptRoot/../test62/runtime.patch").Path
        $env:PATRICK_PATCH += [string][IO.Path]::PathSeparator + $sixtySecond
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
        if ($Test62) { Add-Content $report "PatrickTest62Patch=$((Get-FileHash $sixtySecond).Hash)" }
        if ($Test61) { Add-Content $report "PatrickTest61Patch=$((Get-FileHash $sixtyFirst).Hash)" }
        if ($Test60) { Add-Content $report "PatrickTest60Patch=$((Get-FileHash $sixtieth).Hash)" }
        if ($Test59) { Add-Content $report "PatrickTest59Patch=$((Get-FileHash $fiftyNinth).Hash)" }
        if ($Test58) { Add-Content $report "PatrickTest58Patch=$((Get-FileHash $fiftyEighth).Hash)" }
        if ($Test57) { Add-Content $report "PatrickTest57Patch=$((Get-FileHash $fiftySeventh).Hash)" }
        if ($Test56) { Add-Content $report "PatrickTest56Patch=$((Get-FileHash $fiftySixth).Hash)" }
        if ($Test55) { Add-Content $report "PatrickTest55Patch=$((Get-FileHash $fiftyFifth).Hash)" }
        if ($Test54) { Add-Content $report "PatrickTest54Patch=$((Get-FileHash $fiftyFourth).Hash)" }
        if ($Test53) { Add-Content $report "PatrickTest53Patch=$((Get-FileHash $fiftyThird).Hash)" }
        if ($Test52) { Add-Content $report "PatrickTest52Patch=$((Get-FileHash $fiftySecond).Hash)" }
        if ($Test51) { Add-Content $report "PatrickTest51Patch=$((Get-FileHash $fiftyFirst).Hash)" }
        if ($Test50) { Add-Content $report "PatrickTest50Patch=$((Get-FileHash $fiftieth).Hash)" }
        if ($Test49) { Add-Content $report "PatrickTest49Patch=$((Get-FileHash $fortyNinth).Hash)" }
        if ($Test48) { Add-Content $report "PatrickTest48Patch=$((Get-FileHash $fortyEighth).Hash)" }
        if ($Test47) { Add-Content $report "PatrickTest47Patch=$((Get-FileHash $fortySeventh).Hash)" }
        if ($Test46) { Add-Content $report "PatrickTest46Patch=$((Get-FileHash $fortySixth).Hash)" }
        if ($Test45) { Add-Content $report "PatrickTest45Patch=$((Get-FileHash $fortyFifth).Hash)" }
        if ($Test44) { Add-Content $report "PatrickTest44Patch=$((Get-FileHash $fortyFourth).Hash)" }
        if ($Test43) { Add-Content $report "PatrickTest43Patch=$((Get-FileHash $fortyThird).Hash)" }
        if ($Test42) { Add-Content $report "PatrickTest42Patch=$((Get-FileHash $fortySecond).Hash)" }
        if ($Test41) { Add-Content $report "PatrickTest41Patch=$((Get-FileHash $fortyFirst).Hash)" }
        if ($Test40) { Add-Content $report "PatrickTest40Patch=$((Get-FileHash $fortieth).Hash)" }
        if ($Test39) { Add-Content $report "PatrickTest39Patch=$((Get-FileHash $thirtyNinth).Hash)" }
        if ($Test38) { Add-Content $report "PatrickTest38Patch=$((Get-FileHash $thirtyEighth).Hash)" }
        if ($Test37) { Add-Content $report "PatrickTest37Patch=$((Get-FileHash $thirtySeventh).Hash)" }
        if ($Test36) { Add-Content $report "PatrickTest36Patch=$((Get-FileHash $thirtySixth).Hash)" }
        if ($Test35) { Add-Content $report "PatrickTest35Patch=$((Get-FileHash $thirtyFifth).Hash)" }
        if ($Test34) { Add-Content $report "PatrickTest34Patch=$((Get-FileHash $thirtyFourth).Hash)" }
        if ($Test33) { Add-Content $report "PatrickTest33Patch=$((Get-FileHash $thirtyThird).Hash)" }
        if ($Test32) { Add-Content $report "PatrickTest32Patch=$((Get-FileHash $thirtySecond).Hash)" }
        if ($Test31) { Add-Content $report "PatrickTest31Patch=$((Get-FileHash $thirtyFirst).Hash)" }
        if ($Test30) { Add-Content $report "PatrickTest30Patch=$((Get-FileHash $thirtieth).Hash)" }
        if ($Test29) { Add-Content $report "PatrickTest29Patch=$((Get-FileHash $twentyNinth).Hash)" }
        if ($Test28) { Add-Content $report "PatrickTest28Patch=$((Get-FileHash $twentyEighth).Hash)" }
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
