[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cli,[ValidateRange(5,1000000)][int]$Frame=5000,
      [Parameter(Mandatory)][string]$Session,[switch]$Preview)
$ErrorActionPreference='Stop'
$destination=Join-Path $Session 'Patrick.rgp'
$options=@('--mode','profiling','--process','vodka.exe','--rgp-auto-capture',"frame:$Frame",
    '--rgp-capture-mode','frame','--rgp-counter-collection','--rgp-sqtt-buffer-size','low',
    '--output',('"'+$destination+'"'))
if ($Preview) { return $options }
$file=Get-Item -LiteralPath $Cli
if ($file.PSIsContainer -or $file.Name -ne 'RadeonDeveloperPanelCLI.exe') { throw 'Select AMD RadeonDeveloperPanelCLI.exe' }
if (Get-Process RadeonDeveloperPanel,RadeonDeveloperPanelCLI -ErrorAction SilentlyContinue) { throw 'Close existing Radeon Developer Panel sessions before tracing.' }
if (Test-Path -LiteralPath $destination) { throw 'Trace destination exists.' }
Set-Content "$Session\amd-status.txt" "RequestedFrame=$Frame"
$process=Start-Process -FilePath $file.FullName -WorkingDirectory $file.DirectoryName -ArgumentList $options -PassThru -WindowStyle Hidden -RedirectStandardOutput "$Session\rgp.out" -RedirectStandardError "$Session\rgp.err"
# Hold the child handle so its exit code is available after it closes.
try { $null=$process.Handle } catch { Write-Verbose 'CLI already exited' }
if ($process.WaitForExit(2000)) {
    Write-Warning "AMD CLI exited early. Check $Session\rgp.err. Continuing diagnostic capture."
}
return $process
