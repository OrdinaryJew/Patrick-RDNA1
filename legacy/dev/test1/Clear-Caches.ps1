[CmdletBinding(SupportsShouldProcess,ConfirmImpact='High')]
param([ValidateSet(1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18)][int]$Generation=1,[switch]$Delete,[switch]$IncludeLegacy)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Storage.ps1"
$lock = [Threading.Mutex]::new($false,'Local\Patrick102Test1')
try {
    try { $taken = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $taken = $true }
    if (!$taken) { throw 'Patrick is running.' }
    function Get-SelectedCaches {
        Get-TestCaches $Generation
        if ($IncludeLegacy) { Get-LegacyCaches }
    }
    $entries = @(Get-SelectedCaches)
    if (!$entries.Count) { Write-Host 'No selected Patrick test caches found.'; return }
    $entries | Format-List | Out-Host
    if (!$Delete) { Write-Host 'Preview only. Use -Delete for a confirmation prompt.'; return }
    foreach ($entry in $entries) {
        if ($PSCmdlet.ShouldProcess($entry.Path,'Delete selected Patrick test cache')) {
            if (Get-Process vodka -ErrorAction SilentlyContinue) { throw 'Close the runtime first.' }
            if (!(Get-SelectedCaches | Where-Object Path -eq $entry.Path)) { throw 'Cache ownership changed.' }
            Remove-Item -LiteralPath $entry.Path -Recurse -Force -Confirm:$false
        }
    }
} finally {
    if ($taken) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
