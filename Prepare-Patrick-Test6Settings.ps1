[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$SettingsPath = ''
)
$ErrorActionPreference = 'Stop'

if (-not $SettingsPath) {
    $SettingsPath = Join-Path $RuntimeRoot 'data\7952987A\settings.ini'
}
if (-not (Test-Path -LiteralPath $SettingsPath)) {
    $candidates = @(Get-ChildItem (Join-Path $RuntimeRoot 'data') -Filter 'settings.ini' -File -Recurse -ErrorAction SilentlyContinue)
    if ($candidates.Count -eq 1) {
        $SettingsPath = $candidates[0].FullName
    } else {
        throw "Could not identify the active settings.ini. Expected $SettingsPath. Found $($candidates.Count) candidate files."
    }
}

$original = [IO.File]::ReadAllText($SettingsPath)
$lines = [regex]::Split($original, "\r?\n")
$hits = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*texture_detail\s*=') {
        $hits += $i
    }
}
if ($hits.Count -ne 1) { throw "Expected exactly one texture_detail setting in $SettingsPath; found $($hits.Count)." }

$index = $hits[0]
$current = $lines[$index]
if ($current -match '^\s*texture_detail\s*=\s*1 level down(?:\s*(?:#.*)?)$') {
    Write-Host 'Texture detail is already set to one level down. No change made.' -ForegroundColor Green
    Write-Host $current
    exit 0
}
if ($current -notmatch '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$') {
    throw "Unexpected texture_detail syntax/value; no change made. Current line: $current"
}

$backup = "$SettingsPath.pre-test6-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $SettingsPath -Destination $backup -Force
$lines[$index] = [regex]::Replace($current, '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$', '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
) {
    Write-Host 'Texture detail is already set to one level down. No change made.' -ForegroundColor Green
    Write-Host $current
    exit 0
}
if ($current -notmatch '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$') {
    throw "Unexpected texture_detail syntax/value; no change made. Current line: $current"
}

$backup = "$SettingsPath.pre-test6-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $SettingsPath -Destination $backup -Force
$lines[$index] = [regex]::Replace($current, '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$', '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
) {
    throw "Unexpected texture_detail syntax/value; no change made. Current line: $current"
}

$backup = "$SettingsPath.pre-test6-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $SettingsPath -Destination $backup -Force
$lines[$index] = [regex]::Replace($current, '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$', '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
) {
    Write-Host 'Texture detail is already set to one level down. No change made.' -ForegroundColor Green
    Write-Host $current
    exit 0
}
if ($current -notmatch '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$') {
    throw "Unexpected texture_detail syntax/value; no change made. Current line: $current"
}

$backup = "$SettingsPath.pre-test6-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $SettingsPath -Destination $backup -Force
$lines[$index] = [regex]::Replace($current, '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$', '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
, '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
) {
    Write-Host 'Texture detail is already set to one level down. No change made.' -ForegroundColor Green
    Write-Host $current
    exit 0
}
if ($current -notmatch '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$') {
    throw "Unexpected texture_detail syntax/value; no change made. Current line: $current"
}

$backup = "$SettingsPath.pre-test6-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $SettingsPath -Destination $backup -Force
$lines[$index] = [regex]::Replace($current, '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$', '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
) {
    throw "Unexpected texture_detail syntax/value; no change made. Current line: $current"
}

$backup = "$SettingsPath.pre-test6-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $SettingsPath -Destination $backup -Force
$lines[$index] = [regex]::Replace($current, '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$', '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
) {
    Write-Host 'Texture detail is already set to one level down. No change made.' -ForegroundColor Green
    Write-Host $current
    exit 0
}
if ($current -notmatch '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$') {
    throw "Unexpected texture_detail syntax/value; no change made. Current line: $current"
}

$backup = "$SettingsPath.pre-test6-$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
Copy-Item -LiteralPath $SettingsPath -Destination $backup -Force
$lines[$index] = [regex]::Replace($current, '^(\s*texture_detail\s*=\s*)2 levels down(\s*(?:#.*)?)$', '${1}1 level down${2}')
$updated = [string]::Join([Environment]::NewLine, $lines)
[IO.File]::WriteAllText($SettingsPath, $updated, [System.Text.UTF8Encoding]::new($false))

Write-Host 'Prepared Test 6 texture streaming policy.' -ForegroundColor Green
Write-Host "Settings: $SettingsPath"
Write-Host "Backup:   $backup"
Write-Host "Before:   $current"
Write-Host "After:    $($lines[$index])"
Write-Host 'This changes the base streamed-texture drop from two levels to one. Test 6 pressure then targets far/middle bands first, keeping the nearest band at the selected detail.'
