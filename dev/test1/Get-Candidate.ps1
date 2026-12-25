# Return just the path to the verified archive. Keep binary responses out of
# Windows PowerShell 5.1's text pipeline and never unpack into the cache.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Packages,
    [Parameter(Mandatory)]$Pin,
    [Parameter(Mandatory)][ValidatePattern('^Patrick-102-T\d+(-Profile)?-[a-f0-9]{40}\.zip$')][string]$Name,
    [string]$CandidateZip,
    [switch]$BrowserFallback,
    [switch]$GitHubOnly
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\Storage.ps1"
if ($Pin.sha256 -notmatch '^[a-f0-9]{64}$' -or "$($Pin.artifact)" -notmatch '^[0-9]+$' -or "$($Pin.run)" -notmatch '^[0-9]+$') {
    throw 'Invalid pinned artifact.'
}
$repo='OrdinaryJew/Patrick-RDNA1'
$artifact=$Pin.artifact
$runUrl="https://github.com/$repo/actions/runs/$($Pin.run)"
$direct="$runUrl/artifacts/$artifact"
$dest=Join-Path $Packages $Name
Assert-PlainPath $dest
function Test-ArchiveHash([string]$Path) {
    (Test-Path -LiteralPath $Path -PathType Leaf) -and
        (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $Pin.sha256
}
function Find-LocalArchive {
    $downloads=Join-Path $env:USERPROFILE 'Downloads'
    if (!(Test-Path -LiteralPath $downloads -PathType Container)) { return }
    $stem=[IO.Path]::GetFileNameWithoutExtension($Name)
    $pattern='^'+[regex]::Escape($stem)+'( ?\(\d+\))?\.zip$'
    foreach ($file in (Get-ChildItem -LiteralPath $downloads -File -Filter "$stem*.zip" -ErrorAction SilentlyContinue)) {
        if ($file.Name -notmatch $pattern -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
        try {
            if (Test-ArchiveHash $file.FullName) { return $file.FullName }
            Write-Warning "Ignoring $($file.Name). The ZIP is incomplete or has the wrong checksum."
        } catch { Write-Warning "Cannot read $($file.Name) yet." }
    }
}
function Receive-GitHubArchive([string]$Path) {
    $cli=Get-Command gh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$cli) { return $false }
    Write-Host "Downloading $Name directly from GitHub Actions."
    $info=[Diagnostics.ProcessStartInfo]::new()
    $info.FileName=$cli.Source
    $info.Arguments="api --hostname github.com repos/$repo/actions/artifacts/$artifact/zip"
    $info.UseShellExecute=$false
    $info.RedirectStandardOutput=$true
    $info.EnvironmentVariables['GH_PROMPT_DISABLED']='1'
    $proc=[Diagnostics.Process]::Start($info)
    try {
        $stream=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try {
            $copy=$proc.StandardOutput.BaseStream.CopyToAsync($stream)
            if (!$proc.WaitForExit(90000)) { throw 'GitHub CLI download timed out.' }
            if (!$copy.Wait(10000)) { throw 'GitHub CLI response was incomplete.' }
        } finally { $stream.Dispose() }
        return $proc.ExitCode -eq 0 -and (Test-ArchiveHash $Path)
    } finally {
        if (!$proc.HasExited) { $proc.Kill() }
        $proc.Dispose()
    }
}
function Receive-MirrorArchive([string]$Path) {
    Write-Host 'Trying the download mirror. A stalled connection will time out.'
    $url="https://nightly.link/$repo/actions/artifacts/$artifact.zip"
    & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 10 --speed-time 20 --speed-limit 1024 --max-time 45 --output $Path $url
    return $LASTEXITCODE -eq 0 -and (Test-ArchiveHash $Path)
}
if ($CandidateZip) {
    if (!(Test-ArchiveHash $CandidateZip)) { throw 'Candidate ZIP checksum mismatch.' }
    $source=(Get-Item -LiteralPath $CandidateZip).FullName
    if ($source -eq $dest) { return $dest }
} elseif (Test-ArchiveHash $dest) {
    Write-Host "Using verified $Name from the package cache."
    return $dest
} elseif (!$GitHubOnly) {
    $source=Find-LocalArchive
} else { $source=$null }
$temp=Join-Path $Packages "$([guid]::NewGuid()).partial"
try {
    $ok=$false
    if (!$source) {
        try { $ok=Receive-GitHubArchive $temp } catch { Write-Warning $_.Exception.Message }
        if (!$ok -and !$GitHubOnly) {
            if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
            try { $ok=Receive-MirrorArchive $temp } catch { Write-Warning $_.Exception.Message }
        }
        if (!$ok -and $BrowserFallback -and !$GitHubOnly) {
            # A manual download may already have finished while the mirror was unavailable.
            $source=Find-LocalArchive
        }
        if (!$source -and !$ok -and $BrowserFallback -and !$GitHubOnly) {
            Write-Host "Automatic download unavailable. Sign in to GitHub in your browser and save the original ZIP." -ForegroundColor Yellow
            Write-Host $direct
            Write-Host "If you see a sign-in page, sign in and use the link again. The build page is $runUrl"
            try { Start-Process -FilePath $direct } catch { Write-Warning 'Open the link above manually.' }
            $choice=Read-Host 'After the ZIP finishes, press Enter to check Downloads, paste a ZIP path, or type Q to return'
            if ($choice -eq 'Q') { throw 'Download cancelled. No shader cache was changed.' }
            if ([string]::IsNullOrWhiteSpace($choice)) { $source=Find-LocalArchive }
            else { $source=$choice.Trim().Trim('"').Trim("'") }
        }
    }
    if ($source) {
        if (!(Test-ArchiveHash $source)) { throw "The selected file does not match $Name. Save the original ZIP from $direct" }
        Write-Host "Caching verified ZIP from $source"
        [IO.File]::Copy((Get-Item -LiteralPath $source).FullName,$temp,$true)
        $ok=$true
    }
    if (!$ok -or !(Test-ArchiveHash $temp)) {
        throw "Could not verify $Name. Download $direct in a signed-in browser, keep the ZIP in Downloads and retry. Build page $runUrl"
    }
    Move-Item -LiteralPath $temp -Destination $dest -Force
    Write-Host "Verified $Name"
    return $dest
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force }
}
