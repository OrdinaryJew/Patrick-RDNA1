[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache,[string]$RunLogs)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
$afterDrive=$PSBoundParameters.ContainsKey('RunLogs')
$pin=Get-Content -LiteralPath "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
if ($pin.generation -ne 47 -or $pin.cachePrefix -cne '3edca40b7952') { throw 'Unknown Test 47 geometry cache version.' }
# Only accept the active permanent cache. Never write through a legacy path.
if (![IO.Path]::IsPathRooted($Cache) -or (Split-Path $Cache -Leaf) -cnotmatch '\Alocal-[a-f0-9]{12}\z') {
    throw 'Expected an active Patrick cache generation.'
}
$root=Split-Path $Cache -Parent
$version=30
if ($root -ne (Join-Path (Get-TestCacheRoot 30) "$($pin.cachePrefix)-PatrickUnified")) { throw 'Unexpected cache location.' }
# Same launch mutex as Start.ps1. A drive holds it already on this thread.
$guard=[Threading.Mutex]::new($false,'Local\Patrick102Test1')
$owned=$false
try {
    try { $owned=$guard.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned=$true }
    if (!$owned -or (Get-Process vodka -ErrorAction SilentlyContinue)) {
        throw 'Wait for the game and the current Patrick operation to finish.'
    }
    $owner=Join-Path $root '.patrick-cache'
    Assert-PlainPath $owner
    if (![IO.File]::Exists($owner) -or [IO.FileInfo]::new($owner).Length -gt 128 -or
        [IO.File]::ReadAllText($owner) -cne "Patrick-102-T$version/$($pin.cachePrefix)-PatrickUnified") {
        throw 'No verified cache. Choose 1 to prepare it first.'
    }
    $selected=Get-PatrickGeneration $root
    if (!$selected) { throw 'Choose 1 to prepare the active cache first.' }
    if ($Cache -ne $selected) { throw 'Active generation changed. No discoveries applied.' }
    $library=Join-Path $selected 'PatrickGeometry24'
    Assert-PlainPath $library
    # Only an explicit rejection from the just-finished launch can retire
    # the optional vote journal. Keep a bounded backup. No archive is moved.
    if ($afterDrive -and [IO.Path]::IsPathRooted($RunLogs) -and [IO.Directory]::Exists($RunLogs)) {
        try {
            $status40=Join-Path $RunLogs 'patrick-residency40.txt'
            $votes40=Join-Path $library 'pc-hits40.local'
            $backup40=Join-Path $library 'pc-hits40.rejected'
            if ([IO.File]::Exists($status40) -and [IO.File]::Exists($votes40)) {
                foreach ($path40 in $status40,$votes40,$backup40) { Assert-PlainPath $path40 }
                if ([IO.FileInfo]::new($status40).Length -le 512 -and
                    [IO.File]::ReadAllText($status40) -cmatch '\AHistoryRows,ExactHints,AttributeHints,HotRows,HotResident,AllResident,HotBytes,HistoryValid\r?\n0,0,0,0,0,[0-9]{1,4},0,0\r?\n\z') {
                    if (![IO.File]::Exists($backup40)) {
                        [IO.File]::Move($votes40,$backup40)
                        Write-Warning 'Patrick Assets set aside unreadable residency hints. The next diagnostic will learn new hints.'
                    } else { Write-Warning 'Unreadable residency hints. An older backup already exists. Geometry and shader data are unaffected.' }
                }
            }
        } catch { Write-Warning "Could not set aside residency hints. $($_.Exception.Message)" }
    }
    $inputs=@(Get-ChildItem -LiteralPath $library -Filter 'study-*.bin' -Force |
        Where-Object Name -CMatch '\Astudy-[0-9]{1,10}-[0-9]{1,20}\.bin\z')
    if ($afterDrive -and !$inputs.Count) {
        Write-Host 'Patrick Assets    No new geometry study found in this drive.'
        return
    }
    if ($afterDrive) {
        if (![IO.Path]::IsPathRooted($RunLogs) -or ![IO.Directory]::Exists($RunLogs)) { throw 'Missing launch logs.' }
        $out=Join-Path $RunLogs 'patrick-discoveries24.csv'
        Assert-PlainPath $out
        if ([IO.File]::Exists($out)) { throw 'Discoveries already recorded for this run.' }
        # Read the private study BEFORE the compiler consumes it. Only numeric
        # rank metadata reaches the local logs. Analysis never changes admission.
        try {
            $tiles=Join-Path $RunLogs 'patrick-tiles23.txt'
            $ranks=Join-Path $RunLogs 'patrick-ranks25.csv'
            $archive=Join-Path $library 'active24.bin'
            foreach ($file in $tiles,$ranks,$archive) { Assert-PlainPath $file }
            if ($inputs.Count -eq 1 -and [IO.File]::Exists($tiles) -and [IO.File]::Exists($archive)) {
                $study=$inputs[0].FullName
                Assert-PlainPath $study
                if (!('Patrick.Test47.Archive' -as [type])) { Add-Type -Path "$PSScriptRoot\Archive.cs" -ErrorAction Stop }
                [Patrick.Test47.Archive]::Run($archive,$study,$tiles,$ranks)
            }
        } catch { Write-Warning "Optional launch archive comparison unavailable. $($_.Exception.Message)" }
    }
    & "$PSScriptRoot\Bake.ps1" -Cache $selected
    if ($afterDrive) {
        # Preserve the launch receipt. This separate receipt describes the NEXT launch.
        [IO.File]::Copy((Join-Path $selected 'patrick-bake24.csv'),$out,$false)
    }
    Write-Host 'Patrick Assets    Active cache ready for the next launch. Prepared shaders unchanged.'
} finally {
    if ($owned) { $guard.ReleaseMutex() }
    $guard.Dispose()
}
