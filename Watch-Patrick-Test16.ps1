[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$RuntimeRoot,
      [Parameter(Mandatory=$true)][string]$Session,
      [Parameter(Mandatory=$true)][string]$PresentMon,
      [ValidateRange(30,600)][int]$Seconds=120)
$ErrorActionPreference='Stop'
$timer=[Diagnostics.Stopwatch]::StartNew()
$expected=Join-Path $RuntimeRoot 'vodka.exe'
Write-Host 'Waiting for the staged runtime. Load your local save, then use Ctrl+Shift+1/2/3.'
do {
    $game=@(Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $expected })
    if ($game.Count -eq 1) { break }
    if ($game.Count -gt 1) { throw 'Multiple matching processes.' }
    if ($timer.Elapsed.TotalSeconds -ge 120) { throw 'Runtime did not appear within 120 seconds.' }
    Start-Sleep -Milliseconds 250
} while ($true)
& (Join-Path $PSScriptRoot 'Mark-Patrick-Test16.ps1') -Session $Session -PresentMon $PresentMon -GameId $game[0].Id -Seconds $Seconds
