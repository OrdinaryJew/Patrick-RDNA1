[CmdletBinding(SupportsShouldProcess,ConfirmImpact='High')]
param([switch]$Delete)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Storage.ps1"
$lock = [Threading.Mutex]::new($false,'Local\Patrick102Test1')
try {
    try { $taken = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $taken = $true }
    if (!$taken) { throw 'Test 1 is running.' }
    $entries = @(Get-TestCaches)
    if (!$entries.Count) { Write-Host 'No managed Test 1 caches found.'; return }
    $entries | Format-List | Out-Host
    if (!$Delete) { Write-Host 'Preview only. Use -Delete for a confirmation prompt.'; return }
    foreach ($entry in $entries) {
        if ($PSCmdlet.ShouldProcess($entry.Path,'Delete managed Test 1 cache')) {
            if (Get-Process vodka -ErrorAction SilentlyContinue) { throw 'Close the runtime first.' }
            if (!(Get-TestCaches | Where-Object Path -eq $entry.Path)) { throw 'Cache ownership changed.' }
            Remove-Item -LiteralPath $entry.Path -Recurse -Force -Confirm:$false
        }
    }
} finally {
    if ($taken) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
