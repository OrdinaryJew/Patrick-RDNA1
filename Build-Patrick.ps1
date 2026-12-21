# Build a single-file Patrick 1.0.1 launcher from the exact tested RC2 runtime.
[CmdletBinding()]
param(
    [string]$CandidateZip,
    [string]$DependencyZip,
    [string]$OutputDirectory = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick-1.0.1'),
    [switch]$PrepareOnly
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = $PSScriptRoot
$pin = Get-Content (Join-Path $root 'test16-artifact.json') -Raw | ConvertFrom-Json
if ($pin.candidate -ne 'RC2' -or $pin.exe_sha256 -ne '9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7') { throw 'Wrong runtime release pin.' }
$archive = & (Join-Path $root 'Get-Patrick-Test16.ps1') -Package Candidate -LocalFile $CandidateZip
$dependencyHash = '5bae52410780a4f5446ac9d705e174f38271b0d4c90e0e66b4303fff6812b8cd'
$work = Join-Path $env:TEMP ('Patrick-101-build-' + [guid]::NewGuid().ToString('N'))
$bundle = Join-Path $work 'bundle'
$zip = Join-Path $work 'runtime.zip'
New-Item -ItemType Directory -Force $bundle | Out-Null
try {
    if (!$DependencyZip) {
        $DependencyZip = Join-Path $work 'dependencies.zip'
        Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/cgz12345/vodka-legacy/releases/download/v0.8.8/vodka-nomesh-v0.8.8-win64.zip' -OutFile $DependencyZip
    }
    if ((Get-FileHash -LiteralPath $DependencyZip -Algorithm SHA256).Hash -ne $dependencyHash) { throw 'Dependency archive checksum mismatch; no release was built.' }
    $candidate = Join-Path $work 'candidate'
    $deps = Join-Path $work 'dependencies'
    Expand-Archive -LiteralPath $archive -DestinationPath $candidate
    Expand-Archive -LiteralPath $DependencyZip -DestinationPath $deps
    $target = Join-Path $candidate 'vodka-candidate-test16\target'
    $exe = Join-Path $target 'release\vodka.exe'
    if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ne $pin.exe_sha256) { throw 'Runtime executable checksum mismatch.' }
    $report = Join-Path $candidate 'test16-build-only-result.txt'
    $meta = @{}
    foreach ($line in (Get-Content -LiteralPath $report)) { if ($line -match '^(\w+)=(.*)$') { $meta[$Matches[1]] = $Matches[2] } }
    if ($meta['ExeSHA256'] -ne $pin.exe_sha256 -or $meta['ReleasePatchSHA256'] -ne (Get-FileHash -LiteralPath (Join-Path $root 'tools\patches\test16-release-headroom.txt')).Hash) { throw 'Candidate build report does not match source.' }
    $sourceExe = @(Get-ChildItem -LiteralPath $deps -Recurse -Filter vodka.exe -File)
    if ($sourceExe.Count -ne 1) { throw 'Unexpected dependency archive layout.' }
    $support = $sourceExe[0].Directory.FullName
    # Copy only runtime support from a clean checksum-pinned public package, never a user's live runtime.
    Get-ChildItem -LiteralPath $support -File | Where-Object { $_.Extension -eq '.dll' -or $_.Name -match '^(LICENSE|COPYING|NOTICE|THIRD[-_ ]PARTY)([._-].*)?$' } | Copy-Item -Destination $bundle
    $notices = Join-Path $bundle 'upstream-notices'
    New-Item -ItemType Directory -Force $notices | Out-Null
    foreach ($f in (Get-ChildItem -LiteralPath $deps -File -Recurse | Where-Object { $_.Name -match '^(LICENSE|COPYING|NOTICE|THIRD[-_ ]PARTY)([._-].*)?
        $p = Join-Path $support $sub
        if (Test-Path -LiteralPath $p -PathType Container) {
            foreach ($f in (Get-ChildItem -LiteralPath $p -File -Recurse -Filter '*.dll')) {
                $to = Join-Path $bundle ($f.FullName.Substring($support.Length+1))
                New-Item -ItemType Directory -Force (Split-Path $to -Parent) | Out-Null
                Copy-Item -LiteralPath $f.FullName -Destination $to
            }
        }
    }
    foreach ($required in @('Launch-LARP-NoMesh.ps1','SDL3.dll')) {
        $matches = @(Get-ChildItem -LiteralPath $deps -Recurse -File -Filter $required)
        if ($matches.Count -ne 1) { throw "Missing or ambiguous dependency: $required" }
        Copy-Item -LiteralPath $matches[0].FullName -Destination (Join-Path $bundle $required) -Force
    }
    Copy-Item -LiteralPath $exe -Destination (Join-Path $bundle 'vodka.exe')
    $shader = Join-Path $target 'shader-replace'
    if (!(Get-ChildItem -LiteralPath $shader -Recurse -File | Select-Object -First 1)) { throw 'Candidate shader replacement pack is empty.' }
    Copy-Item -LiteralPath $shader -Destination $bundle -Recurse
    Copy-Item -LiteralPath $report -Destination (Join-Path $bundle 'test16-runtime-build.txt')
    Copy-Item -LiteralPath (Join-Path $candidate 'candidate-test16.json') -Destination (Join-Path $bundle 'SOURCE-LEDGER.json')
    Set-Content -LiteralPath (Join-Path $bundle 'BUILD-ID.txt') -Value $meta['BuildId'] -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $bundle 'VERSION.txt') -Value 'patrick-1.0.1-rc2' -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $bundle '.patrick-test16-v080-candidate') -Value 'supported' -Encoding ASCII
    foreach ($name in @('Test16.ps1','Run-Patrick-Test16.ps1','Get-Patrick-Test16.ps1','Watch-Patrick-Test16.ps1','Mark-Patrick-Test16.ps1','Collect-Patrick-Test16Results.ps1','Measure-Patrick-Test16.ps1','test16-artifact.json','README-TEST16.md','LICENSE')) {
        Copy-Item -LiteralPath (Join-Path $root $name) -Destination $bundle
    }
    New-Item -ItemType Directory -Force (Join-Path $bundle 'tools\patches') | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'tools\patches\test16-release-headroom.txt') -Destination (Join-Path $bundle 'tools\patches')
    Copy-Item -LiteralPath (Join-Path $root 'docs\RELEASE-1.0.1.md') -Destination $bundle
    $entries = [ordered]@{}
    foreach ($f in (Get-ChildItem -LiteralPath $bundle -Recurse -File -Force | Sort-Object FullName)) {
        $rel = $f.FullName.Substring($bundle.Length+1).Replace('\','/')
        $entries[$rel] = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    }
    $entries | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $bundle 'bundle-files.json') -Encoding UTF8
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($bundle,$zip,[IO.Compression.CompressionLevel]::Optimal,$false)
    if ($PrepareOnly) { Write-Host 'Verified bundle preparation passed.'; return }
    $publish = Join-Path $work 'publish'
    & dotnet publish (Join-Path $root 'launcher\PatrickLauncher.Wpf.csproj') -c Release -r win-x64 --self-contained true "-p:RuntimeBundlePath=$zip" -o $publish
    if ($LASTEXITCODE -ne 0) { throw 'Patrick.exe publish failed.' }
    $published = Join-Path $publish 'Patrick.exe'
    if (!(Test-Path -LiteralPath $published -PathType Leaf)) { throw 'Patrick.exe missing.' }
    New-Item -ItemType Directory -Force $OutputDirectory | Out-Null
    $dest = Join-Path $OutputDirectory 'Patrick.exe'
    if (Test-Path -LiteralPath $dest) { throw "Output already exists at $dest; choose another output directory to preserve it." }
    Copy-Item -LiteralPath $published -Destination $dest
    $sha = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLowerInvariant()
    "$sha  Patrick.exe" | Set-Content -LiteralPath (Join-Path $OutputDirectory 'Patrick.exe.sha256') -Encoding ASCII
    Copy-Item -LiteralPath (Join-Path $root 'docs\RELEASE-1.0.1.md') -Destination $OutputDirectory
    Write-Host "Built Patrick 1.0.1: $dest" -ForegroundColor Green
    Write-Host "SHA-256: $sha"
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
 })) {
        $to = Join-Path $notices ($f.FullName.Substring($deps.Length+1))
        New-Item -ItemType Directory -Force (Split-Path $to -Parent) | Out-Null
        Copy-Item -LiteralPath $f.FullName -Destination $to
    }
    foreach ($sub in @('D3D12','bin','redist')) {
        $p = Join-Path $support $sub
        if (Test-Path -LiteralPath $p -PathType Container) {
            foreach ($f in (Get-ChildItem -LiteralPath $p -File -Recurse -Filter '*.dll')) {
                $to = Join-Path $bundle ($f.FullName.Substring($support.Length+1))
                New-Item -ItemType Directory -Force (Split-Path $to -Parent) | Out-Null
                Copy-Item -LiteralPath $f.FullName -Destination $to
            }
        }
    }
    foreach ($required in @('Launch-LARP-NoMesh.ps1','SDL3.dll')) {
        $matches = @(Get-ChildItem -LiteralPath $deps -Recurse -File -Filter $required)
        if ($matches.Count -ne 1) { throw "Missing or ambiguous dependency: $required" }
        Copy-Item -LiteralPath $matches[0].FullName -Destination (Join-Path $bundle $required) -Force
    }
    Copy-Item -LiteralPath $exe -Destination (Join-Path $bundle 'vodka.exe')
    $shader = Join-Path $target 'shader-replace'
    if (!(Get-ChildItem -LiteralPath $shader -Recurse -File | Select-Object -First 1)) { throw 'Candidate shader replacement pack is empty.' }
    Copy-Item -LiteralPath $shader -Destination $bundle -Recurse
    Copy-Item -LiteralPath $report -Destination (Join-Path $bundle 'test16-runtime-build.txt')
    Copy-Item -LiteralPath (Join-Path $candidate 'candidate-test16.json') -Destination (Join-Path $bundle 'SOURCE-LEDGER.json')
    Set-Content -LiteralPath (Join-Path $bundle 'BUILD-ID.txt') -Value $meta['BuildId'] -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $bundle 'VERSION.txt') -Value 'patrick-1.0.1-rc2' -Encoding ASCII
    Set-Content -LiteralPath (Join-Path $bundle '.patrick-test16-v080-candidate') -Value 'supported' -Encoding ASCII
    foreach ($name in @('Test16.ps1','Run-Patrick-Test16.ps1','Get-Patrick-Test16.ps1','Watch-Patrick-Test16.ps1','Mark-Patrick-Test16.ps1','Collect-Patrick-Test16Results.ps1','Measure-Patrick-Test16.ps1','test16-artifact.json','README-TEST16.md','LICENSE')) {
        Copy-Item -LiteralPath (Join-Path $root $name) -Destination $bundle
    }
    New-Item -ItemType Directory -Force (Join-Path $bundle 'tools\patches') | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'tools\patches\test16-release-headroom.txt') -Destination (Join-Path $bundle 'tools\patches')
    Copy-Item -LiteralPath (Join-Path $root 'docs\RELEASE-1.0.1.md') -Destination $bundle
    $entries = [ordered]@{}
    foreach ($f in (Get-ChildItem -LiteralPath $bundle -Recurse -File -Force | Sort-Object FullName)) {
        $rel = $f.FullName.Substring($bundle.Length+1).Replace('\','/')
        $entries[$rel] = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    }
    $entries | ConvertTo-Json -Depth 3 | Set-Content -LiteralPath (Join-Path $bundle 'bundle-files.json') -Encoding UTF8
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($bundle,$zip,[IO.Compression.CompressionLevel]::Optimal,$false)
    if ($PrepareOnly) { Write-Host 'Verified bundle preparation passed.'; return }
    $publish = Join-Path $work 'publish'
    & dotnet publish (Join-Path $root 'launcher\PatrickLauncher.Wpf.csproj') -c Release -r win-x64 --self-contained true "-p:RuntimeBundlePath=$zip" -o $publish
    if ($LASTEXITCODE -ne 0) { throw 'Patrick.exe publish failed.' }
    $published = Join-Path $publish 'Patrick.exe'
    if (!(Test-Path -LiteralPath $published -PathType Leaf)) { throw 'Patrick.exe missing.' }
    New-Item -ItemType Directory -Force $OutputDirectory | Out-Null
    $dest = Join-Path $OutputDirectory 'Patrick.exe'
    if (Test-Path -LiteralPath $dest) { throw "Output already exists at $dest; choose another output directory to preserve it." }
    Copy-Item -LiteralPath $published -Destination $dest
    $sha = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash.ToLowerInvariant()
    "$sha  Patrick.exe" | Set-Content -LiteralPath (Join-Path $OutputDirectory 'Patrick.exe.sha256') -Encoding ASCII
    Copy-Item -LiteralPath (Join-Path $root 'docs\RELEASE-1.0.1.md') -Destination $OutputDirectory
    Write-Host "Built Patrick 1.0.1: $dest" -ForegroundColor Green
    Write-Host "SHA-256: $sha"
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}
