[CmdletBinding(DefaultParameterSetName='Menu')]
param(
    [Parameter(Mandatory,ParameterSetName='Drive')][string]$Cache,
    [Parameter(Mandatory,ParameterSetName='Drive')][string]$RunLogs
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
$afterDrive=$PSCmdlet.ParameterSetName -eq 'Drive'
$pin=Get-Content -LiteralPath "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
if ($pin.generation -ne 24 -or $pin.cachePrefix -cne '3edca40b7952') { throw 'Unknown Test 24 geometry cache version.' }
$root=Join-Path (Get-TestCacheRoot 24) "$($pin.cachePrefix)-PatrickUnified"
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
        [IO.File]::ReadAllText($owner) -cne "Patrick-102-T24/$($pin.cachePrefix)-PatrickUnified") {
        throw 'No verified Test 24 cache. Choose 1 to prepare it first.'
    }
    $selected=Get-PatrickGeneration $root
    if (!$selected) { throw 'Choose 1 to prepare the active Test 24 cache first.' }
    if ($afterDrive -and $Cache -ne $selected) { throw 'Active generation changed. No discoveries applied.' }
    $library=Join-Path $selected 'PatrickGeometry24'
    Assert-PlainPath $library
    $inputs=@(Get-ChildItem -LiteralPath $library -Filter 'study-*.bin' -Force |
        Where-Object Name -CMatch '\Astudy-[0-9]{1,10}-[0-9]{1,20}\.bin\z')
    if ($afterDrive -and !$inputs.Count) {
        Write-Host 'Patrick Assets    No new geometry study found in this drive.'
        return
    }
    & "$PSScriptRoot\Bake.ps1" -Cache $selected
    if ($afterDrive) {
        # Preserve the launch receipt. This separate receipt describes the NEXT launch.
        $out=Join-Path $RunLogs 'patrick-discoveries24.csv'
        Assert-PlainPath $out
        [IO.File]::Copy((Join-Path $selected 'patrick-bake24.csv'),$out,$false)
    }
    Write-Host 'Patrick Assets    Active cache ready for the next launch. Prepared shaders unchanged.'
} finally {
    if ($owned) { $guard.ReleaseMutex() }
    $guard.Dispose()
}
