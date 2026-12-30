[CmdletBinding()]
param([Parameter(Mandatory)][string]$GameExe,
      [Parameter(Mandatory)][ValidateSet('Preload','Play')][string]$Action,
      [Parameter(Mandatory)][ValidateSet('rdna1','stock_s','stock_x')][string]$Preset,
      [ValidateSet('Native','Quality')][string]$Scale='Native',
      [ValidateSet('borderless','windowed')][string]$Display='borderless',
      [ValidateSet('Off','Clean','Diagnostic')][string]$Capture='Off')
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Drive.ps1"
$mutex = [Threading.Mutex]::new($false,'Local\Patrick102NaviSharedV1')
$owned = $false
try {
    try { $owned = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }
    if (!$owned) { throw 'Another Patrick session is active.' }
    Invoke-PatrickRelease -Install (Split-Path -Parent $PSScriptRoot) -HomeDir (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) '1.0.2') -GameExe $GameExe -Action $Action -Preset $Preset -Scale $Scale -Display $Display -Capture $Capture
} catch {
    Write-Host "PATRICK_ERROR=$($_.Exception.Message)"
    throw
} finally {
    if ($owned) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
