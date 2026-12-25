[CmdletBinding(SupportsShouldProcess,ConfirmImpact='High')]
param()
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
$pin=Get-Content -LiteralPath "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
if ($pin.generation -ne 16 -or $pin.commit -cnotmatch '^[a-f0-9]{40}$') { throw 'Unexpected build metadata' }
$key=$pin.commit.Substring(0,12)+'-PatrickUnified'
$root=Join-Path (Get-TestCacheRoot 16) $key
$lock=[Threading.Mutex]::new($false,'Local\Patrick102Test1')
$taken=$false
try {
    try { $taken=$lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $taken=$true }
    if (!$taken -or (Get-Process vodka,Patrick -ErrorAction SilentlyContinue)) { throw 'Close Patrick before clearing layouts.' }
    $active=Get-PatrickGeneration $root
    if (!$active) { Write-Host 'No active shader generation.'; return }
    $path=Join-Path $active 'PatrickLayouts16'
    $stamp=Join-Path $root '.patrick-cache'
    Assert-PlainPath $stamp
    if ([IO.File]::ReadAllText($stamp) -cne "Patrick-102-T16/$key") { throw 'Cache ownership mismatch.' }
    Assert-PlainPath $path
    if (!(Test-Path -LiteralPath $path -PathType Container)) { Write-Host 'No generated layouts.'; return }
    if (!$PSCmdlet.ShouldProcess($path,'Remove generated layouts only')) { return }
    Get-PlainFiles $path | Out-Null
    Remove-Item -LiteralPath $path -Recurse -Force -Confirm:$false
    Write-Host 'Generated layouts removed. Option 1 rebuilds them.'
} finally {
    if ($taken) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
