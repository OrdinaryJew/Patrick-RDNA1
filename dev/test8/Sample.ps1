# Optional out-of-process counters. Never change Windows tracing or driver settings.
param([string]$Session,[string]$Runtime,[int]$ParentId,[switch]$Extended)
$ErrorActionPreference = 'Stop'
$owner = Get-Process -Id $ParentId
$status = "$Session\hardware-status.txt"
'Sampling every 4 s. Empty columns mean unavailable.' | Set-Content $status
$retry = @{}
$failures = @{}
function Read-PatrickCounter($Class,$Filter) {
    if ($retry[$Class] -gt [datetime]::UtcNow.Ticks) { return }
    $options = @{ ClassName="Win32_PerfFormattedData_$Class"; OperationTimeoutSec=3 }
    if ($Filter) { $options.Filter=$Filter }
    try {
        $value=Get-CimInstance @options
        if ($failures[$Class]) { "$Class recovered after $($failures[$Class]) failures" | Add-Content $status }
        $failures[$Class]=0
        return $value
    }
    catch {
        $failures[$Class]=[int]$failures[$Class]+1
        $delay=[Math]::Min(60,4*$failures[$Class])
        $retry[$Class]=[datetime]::UtcNow.AddSeconds($delay).Ticks
        if ($failures[$Class] -le 3) { "$Class unavailable. Retry in $delay s. $($_.Exception.Message)" | Add-Content $status }
    }
}
while (!$owner.HasExited -and !(Test-Path "$Session\capture-stop.txt")) {
    $game = Get-Process -Name vodka -ErrorAction SilentlyContinue | Where-Object Path -eq "$Runtime\vodka.exe" | Select-Object -First 1
    if (!$game) { Start-Sleep -Seconds 1; continue }
    $id=$game.Id
    $begin=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $adapters=@(Read-PatrickCounter 'GPUPerformanceCounters_GPUProcessMemory' "Name LIKE 'pid_${id}_%'" | Where-Object Name -like "pid_${id}_*")
    $cpu=Read-PatrickCounter 'PerfProc_Process' "IDProcess=$id"
    $mem=Read-PatrickCounter 'PerfOS_Memory'
    if ($Extended) {
        $cores=@(Read-PatrickCounter 'PerfOS_Processor' "Name <> '_Total'" | Where-Object { $_.Name -match '^\d+$' })
    }
    if ($game.HasExited) { break }
    $end=[DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $Dedicated=if ($adapters.Count) { ($adapters | Measure-Object DedicatedUsage -Sum).Sum }
    $Shared=if ($adapters.Count) { ($adapters | Measure-Object SharedUsage -Sum).Sum }
    $Committed=if ($adapters.Count) { ($adapters | Measure-Object TotalCommitted -Sum).Sum }
    $row=[ordered]@{
        UTCms=$end; ReadMs=($end-$begin); ProcessId=$id; GpuInstances=$adapters.Count
        DedicatedBytes=$Dedicated
        SharedBytes=$Shared
        CommittedBytes=$Committed
        ProcessCPUPercentAllCores=$cpu.PercentProcessorTime; ReadBytesPerSec=$cpu.IOReadBytesPersec
        FaultsPerSec=$cpu.PageFaultsPersec; SystemPagesInPerSec=$mem.PagesInputPersec
        FreeMiB=$mem.AvailableMBytes; CommitBytes=$mem.CommittedBytes; CommitLimit=$mem.CommitLimit
    }
    if ($Extended) {
        $row.SystemPageReadsPerSec=$mem.PageReadsPersec
        $row.SystemPagesOutPerSec=$mem.PagesOutputPersec
        $row.Threads=$cpu.ThreadCount
        $row.LogicalCpuCount=$cores.Count
        $row.BusiestLogicalCpuPct=($cores | Measure-Object PercentProcessorTime -Maximum).Maximum
        $row.LogicalCpuPct=($cores | Sort-Object { [int]$_.Name } | ForEach-Object { "$($_.Name)=$($_.PercentProcessorTime)" }) -join '|'
    }
    [pscustomobject]$row | Export-Csv "$Session\hardware.csv" -Append -NoTypeInformation
    for ($i=0; $i -lt 4 -and !(Test-Path "$Session\capture-stop.txt"); $i++) { Start-Sleep -Seconds 1 }
}
