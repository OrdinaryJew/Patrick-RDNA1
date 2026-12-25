# Isolated Windows CI check with the actual candidate and a mock game boundary.
param([Parameter(Mandatory)][string]$Sandbox,[Parameter(Mandatory)][string]$Archive)
$ErrorActionPreference='Stop'
$pin=Get-Content "$Sandbox\dev\test16\build.json" -Raw | ConvertFrom-Json
$stem="Patrick-102-T16-$($pin.commit)"
$packages="$env:LOCALAPPDATA\Patrick\Prerelease-1.0.2\Test16\Caches\Packages"
$profileDir=Join-Path $Sandbox 'Offline user'
$downloads=Join-Path $profileDir 'Downloads'
$original=$env:USERPROFILE
if ($env:LOCALAPPDATA -ne "$Sandbox\isolated" -or (Test-Path $profileDir)) { throw 'Expected fresh test sandbox' }
try {
    $env:USERPROFILE=$profileDir
    [void][IO.Directory]::CreateDirectory($downloads)
    # A prior gateway error must not mask a verified browser duplicate.
    $bad="$downloads\$stem.zip"
    Set-Content -LiteralPath $bad -Value '504 Gateway Timeout'
    Copy-Item -LiteralPath $Archive -Destination "$downloads\$stem (1).zip"
    & "$Sandbox\dev\test16\Start.ps1" -GameExe "$Sandbox\fixture.exe" -Preload -BrowserFallback
    $cached=Join-Path $packages "$stem.zip"
    if ((Get-FileHash -LiteralPath $cached).Hash -ne $pin.sha256) { throw 'Verified browser ZIP was not cached' }
    if ((Get-Content -LiteralPath $bad) -ne '504 Gateway Timeout') { throw 'Downloads changed' }
    Remove-Item -LiteralPath "$downloads\$stem (1).zip"
    $resolver="$Sandbox\dev\test1\Get-Candidate.ps1"
    $again=& $resolver -Name "$stem.zip" -Packages $packages -Pin $pin
    if ($again -ne $cached) { throw 'Cache reuse failed' }
    $rejected=$false
    try { & $resolver -Name "$stem.zip" -Packages $packages -Pin $pin -CandidateZip $bad }
    catch { if ($_.Exception.Message -notlike '*checksum mismatch*') { throw }; $rejected=$true }
    if (!$rejected -or (Get-FileHash $cached).Hash -ne $pin.sha256 -or (Get-ChildItem $packages -Filter '*.partial')) {
        throw 'Bad ZIP was accepted, cache changed or temporary file left behind'
    }
    Write-Host 'Test 16 browser ZIP import, cache reuse and invalid archive rejection passed.'
} finally { $env:USERPROFILE=$original }
