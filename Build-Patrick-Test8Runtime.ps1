# Reconstruct the pinned Vodka Legacy 0.8.0 development candidate, run full tests,
# build release, verify shader deployment, then install with automatic rollback.
[CmdletBinding()]
param(
    [string]$SourceRoot = (Join-Path $env:USERPROFILE 'Documents\GitHub\Patrick-Vodka-Test8'),
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [switch]$BuildOnly
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$LegacyCommit = '5df866d324069c4991508f8d14d1492eebae852e'
$UpstreamCommit = '7fc1ea06e380a0159d895c24743615d24f23bcdc'
$ExpectedTree = 'f6aff8e7f8bc2568f8f46377d91a373c3fb1cd41'

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed with exit code $LASTEXITCODE" }
}
function Invoke-PythonChecked {
    param([string[]]$Arguments)
    if (Get-Command py -ErrorAction SilentlyContinue) { Invoke-Checked 'py' (@('-3') + $Arguments) }
    elseif (Get-Command python -ErrorAction SilentlyContinue) { Invoke-Checked 'python' $Arguments }
    else { throw 'Python 3 not found. Install Python 3 and ensure the py launcher is available.' }
}

foreach ($tool in @('git','cargo')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) { throw "Required tool not found: $tool" }
}
if (-not $BuildOnly) {
    if (-not (Test-Path (Join-Path $RuntimeRoot 'vodka.exe'))) { throw "Installed Patrick runtime not found: $RuntimeRoot" }
    if (-not (Test-Path (Join-Path $RuntimeRoot 'Launch-LARP-NoMesh.ps1'))) { throw 'Patrick runtime launcher not found.' }
}

if (-not (Test-Path (Join-Path $SourceRoot '.git'))) {
    if (Test-Path $SourceRoot) { throw "SourceRoot exists but is not a Git checkout: $SourceRoot" }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $SourceRoot) | Out-Null
    Invoke-Checked git @('clone','--no-tags','--branch','vodka-dev','https://github.com/cgz12345/vodka-legacy.git',$SourceRoot)
}
Invoke-Checked git @('-C',$SourceRoot,'fetch','--no-tags','origin','vodka-dev')
Invoke-Checked git @('-C',$SourceRoot,'checkout','--detach',$LegacyCommit)
$legacyHead = (& git -C $SourceRoot rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $legacyHead -ne $LegacyCommit) { throw "Unexpected Legacy source commit: $legacyHead" }
$prepare = Join-Path $SourceRoot 'tools\prepare-vodka080.py'
if (-not (Test-Path $prepare)) { throw "Pinned Legacy 0.8.0 preparation recipe missing: $prepare" }

$Base = Join-Path $SourceRoot 'vodka-base'
$Candidate = Join-Path $SourceRoot 'vodka-candidate-test8'
if (Test-Path $Candidate) {
    $archive = Join-Path $SourceRoot ("vodka-candidate-test8-previous-" + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    Move-Item -LiteralPath $Candidate -Destination $archive
    Write-Host "Previous Test 8 candidate moved aside: $archive" -ForegroundColor Yellow
}
if (-not (Test-Path (Join-Path $Base '.git'))) {
    New-Item -ItemType Directory -Force -Path $Base | Out-Null
    Invoke-Checked git @('-C',$Base,'init')
}
Invoke-Checked git @('-C',$Base,'config','core.autocrlf','false')
Invoke-Checked git @('-C',$Base,'config','core.longpaths','true')
Invoke-Checked git @('-C',$Base,'fetch','--depth=1','--no-tags','https://github.com/skuza-oss/vodka.git',"$($UpstreamCommit):refs/heads/vodka080")
$upstreamTree = (& git -C $Base rev-parse 'vodka080^{tree}').Trim()
if ($LASTEXITCODE -ne 0 -or $upstreamTree -ne $ExpectedTree) { throw "Upstream 0.8.0 tree mismatch: $upstreamTree" }

Push-Location $SourceRoot
try {
    Invoke-PythonChecked @('tools/prepare-vodka080.py','--vodka','vodka-base','--out','vodka-candidate-test8','--ledger','candidate-test8.json')
    $VisualPatch = Join-Path $PSScriptRoot 'tools\patches\test8-visual-quality.patch'
    if (-not (Test-Path $VisualPatch)) { throw "Test 8 visual-quality patch missing: $VisualPatch" }
    Push-Location $Candidate
    try {
        Write-Host 'Checking selective AMD visual-correctness backport (VODKA-RDNA PR #348)...' -ForegroundColor Cyan
        Invoke-Checked git @('apply','--check','--whitespace=error-all',$VisualPatch)
        Invoke-Checked git @('apply','--whitespace=error-all',$VisualPatch)
        $RepairPatch = Join-Path $PSScriptRoot 'tools\patches\test8-repair.patch'
        if (-not (Test-Path $RepairPatch)) { throw "Test 8 repair patch missing: $RepairPatch" }
        Write-Host 'Applying Test 8 RDNA1 reliability repair (worker pool sizing/fence retirement, card-memory vendor policy, VRAM model)...' -ForegroundColor Cyan
        Invoke-Checked git @('apply','--check','--whitespace=error-all',$RepairPatch)
        Invoke-Checked git @('apply','--whitespace=error-all',$RepairPatch)
    }
    finally { Pop-Location }
    if (-not (Test-Path (Join-Path $Candidate 'tools\fetch-ffx.ps1'))) { throw 'FFX preparation script missing from candidate.' }
    Push-Location $Candidate
    try {
        & .\tools\fetch-ffx.ps1
        if ($LASTEXITCODE -ne 0) { throw "FidelityFX preparation failed: $LASTEXITCODE" }
        Write-Host 'Running Rust tests for larp, larp-game, larp-gpu, larp-shader and larp-hle...' -ForegroundColor Cyan
        Invoke-Checked cargo @('test','--locked','-p','larp','-p','larp-game','-p','larp-gpu','-p','larp-shader','-p','larp-hle')
        $buildDate = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')
        $buildId = "$($UpstreamCommit.Substring(0,12))-$buildDate"
        $previousBuildId = $env:VODKA_BUILD_ID
        $env:VODKA_BUILD_ID = $buildId
        try { Invoke-Checked cargo @('build','--locked','--release','-p','larp') }
        finally { $env:VODKA_BUILD_ID = $previousBuildId }
        Invoke-PythonChecked @((Join-Path $SourceRoot 'tools\verify-vodka071-deployment.py'),'--source',$Candidate,'--deployment',(Join-Path $Candidate 'target\shader-replace'))
        $VerifyScript = Join-Path $SourceRoot 'tools\verify-vodka071-deployment.py'
        if (Get-Command py -ErrorAction SilentlyContinue) {
            $ShaderFingerprint = & py -3 $VerifyScript --source $Candidate --deployment (Join-Path $Candidate 'target\shader-replace') --fingerprint
        } else {
            $ShaderFingerprint = & python $VerifyScript --source $Candidate --deployment (Join-Path $Candidate 'target\shader-replace') --fingerprint
        }
        if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace(($ShaderFingerprint -join '').Trim())) { throw 'Could not fingerprint the verified shader replacement pack.' }
        $ShaderFingerprint = ($ShaderFingerprint -join '').Trim()
    }
    finally { Pop-Location }
}
finally { Pop-Location }

$BuiltExe = Join-Path $Candidate 'target\release\vodka.exe'
$BuiltShaders = Join-Path $Candidate 'target\shader-replace'
if (-not (Test-Path $BuiltExe)) { throw "Release executable missing: $BuiltExe" }
if (-not (Test-Path $BuiltShaders)) { throw "Shader replacement pack missing: $BuiltShaders" }

if ($BuildOnly) {
    Write-Host ''
    Write-Host 'Patrick Test 8 build-only validation completed.' -ForegroundColor Green
    Write-Host 'Rust tests, release build, source shader checks and generated shader-pack validation passed.'
    Write-Host 'No runtime was installed or modified; no gameplay validation occurred.'
    Write-Host "Candidate executable: $BuiltExe"
    Write-Host "Candidate SHA-256: $((Get-FileHash $BuiltExe -Algorithm SHA256).Hash)"
    Write-Host "Shader pack: $BuiltShaders"
    Write-Host "Source ledger: $(Join-Path $SourceRoot 'candidate-test8.json')"
    return
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$Backup = Join-Path $RuntimeRoot "backups\test8-preinstall-$stamp"
New-Item -ItemType Directory -Force -Path $Backup | Out-Null
Copy-Item (Join-Path $RuntimeRoot 'vodka.exe') $Backup -Force
if (Test-Path (Join-Path $RuntimeRoot 'shader-replace')) { Copy-Item (Join-Path $RuntimeRoot 'shader-replace') $Backup -Recurse -Force }
$metadata = @('.patrick-upstream-version','BUILD-ID.txt','VERSION.txt','SOURCE-LEDGER.json','.patrick-test6-stream-pressure-margin','.patrick-test7-allocator','test6-runtime-build.txt','test7-runtime-build.txt','test8-runtime-build.txt','.patrick-test8-v080-candidate')
foreach ($name in $metadata) {
    $p = Join-Path $RuntimeRoot $name
    if (Test-Path $p) { Copy-Item $p $Backup -Force }
}

try {
    Copy-Item $BuiltExe (Join-Path $RuntimeRoot 'vodka.exe') -Force
    $LiveShaders = Join-Path $RuntimeRoot 'shader-replace'
    if (Test-Path $LiveShaders) { Remove-Item $LiveShaders -Recurse -Force }
    Copy-Item $BuiltShaders $LiveShaders -Recurse -Force
    Invoke-PythonChecked @((Join-Path $SourceRoot 'tools\verify-vodka071-deployment.py'),'--source',$Candidate,'--deployment',$LiveShaders)
    Copy-Item (Join-Path $SourceRoot 'candidate-test8.json') (Join-Path $RuntimeRoot 'SOURCE-LEDGER.json') -Force
    Set-Content (Join-Path $RuntimeRoot 'BUILD-ID.txt') $buildId -Encoding ASCII
    Set-Content (Join-Path $RuntimeRoot 'VERSION.txt') 'patrick-test8-vodka080-rdna1' -Encoding ASCII
    Set-Content (Join-Path $RuntimeRoot '.patrick-upstream-version') 'patrick-test8-vodka080-rdna1' -Encoding ASCII
    Set-Content (Join-Path $RuntimeRoot '.patrick-test8-v080-candidate') 'supported' -Encoding ASCII
    $manifest = @(
        'Patrick Test 8 runtime build'
        "BuiltLocal=$((Get-Date).ToString('o'))"
        "LegacyCommit=$LegacyCommit"
        "UpstreamVodkaCommit=$UpstreamCommit"
        "UpstreamTree=$ExpectedTree"
        'LegacyCandidateRecipe=tools/prepare-vodka080.py'
        'VisualPatch=VODKA-RDNA PR #348 selected sampler/water/fog/hair fixes; settings holds and texture-bias easing excluded'
        "ShaderPackFingerprint=$ShaderFingerprint"
        "VisualPatchSHA256=$((Get-FileHash $VisualPatch -Algorithm SHA256).Hash)"
        'RepairPatch=VRAM architecture precedence; centralized AMD card-copy policy; fitted warm-start worker pool and phase-fence retirement'
        "RepairPatchSHA256=$((Get-FileHash $RepairPatch -Algorithm SHA256).Hash)"
        'ShaderVerification=source metadata and DXIL container validation; installed copy rechecked after deployment'
        'CompiledVsDeploymentComparison=not claimed (verification script receives no duplicate compiled path)'
        "BuildId=$buildId"
        "ExeSHA256=$((Get-FileHash $BuiltExe -Algorithm SHA256).Hash)"
        "ExeBytes=$((Get-Item $BuiltExe).Length)"
        "SourceLedger=$(Join-Path $SourceRoot 'candidate-test8.json')"
        "Backup=$Backup"
        'GameLaunchedByBuilder=false'
        'SettingsModifiedByBuilder=false'
    )
    $manifest | Set-Content (Join-Path $RuntimeRoot 'test8-runtime-build.txt') -Encoding UTF8
}
catch {
    Copy-Item (Join-Path $Backup 'vodka.exe') (Join-Path $RuntimeRoot 'vodka.exe') -Force
    $live = Join-Path $RuntimeRoot 'shader-replace'
    if (Test-Path $live) { Remove-Item $live -Recurse -Force }
    if (Test-Path (Join-Path $Backup 'shader-replace')) { Copy-Item (Join-Path $Backup 'shader-replace') $live -Recurse -Force }
    foreach ($name in $metadata) {
        $saved = Join-Path $Backup $name
        $dest = Join-Path $RuntimeRoot $name
        if (Test-Path $saved) { Copy-Item $saved $dest -Force }
        elseif (Test-Path $dest) { Remove-Item $dest -Force }
    }
    throw
}
Write-Host ''
Write-Host 'Patrick Test 8 candidate built, tests passed, shader pack verified before and after install.' -ForegroundColor Green
Write-Host 'This is a development candidate; no gameplay validation has occurred.'
Write-Host "Backup: $Backup"
Write-Host "Runtime SHA-256: $((Get-FileHash (Join-Path $RuntimeRoot 'vodka.exe') -Algorithm SHA256).Hash)"
Write-Host 'Next: verify runtime hash, then run .\Run-Patrick-Test8.ps1'
