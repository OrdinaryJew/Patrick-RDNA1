# Dot-sourced in Report.ps1. Cache lifetime is one invocation, including recovery.
# Child analyzers check the output path. Direct and historical runs stay independent.
function New-PatrickReport17 {
    param([Parameter(Mandatory)][string]$Output)
    $cache = @{
        Output=$Output; Frames=@(); Cpu=@(); Windows=$null; PhaseReader='Not requested'; FrameFields='Not requested'
        Clock=[Diagnostics.Stopwatch]::StartNew(); LastMs=0L; LogLines=@{}; WarningCounts=$null
    }
    if (Test-Path -LiteralPath "$Output\native.csv") {
        $cache.Frames = @(Import-Csv -LiteralPath "$Output\native.csv")
    }
    if (Test-Path -LiteralPath "$Output\native.cpu.csv") {
        $cache.Cpu = @(Import-Csv -LiteralPath "$Output\native.cpu.csv")
    }
    return $cache
}

function Read-PatrickPhases17 {
    param([Parameter(Mandatory)][hashtable]$Cache,[double]$Origin)
    if ($null -ne $Cache.Windows) { return }
    try {
        if (!('Patrick.Test17.Phases' -as [type])) {
            Add-Type -Path "$PSScriptRoot\Fast.cs" -ErrorAction Stop
        }
        $Cache.Windows = [Patrick.Test17.Phases]::Read((Join-Path $Cache.Output 'native.phases.csv'),$Origin)
        $Cache.PhaseReader = 'Streaming'
    } catch {
        # In particular, allow hosts with Add-Type disabled to finish collection.
        $Cache.Windows = $null
        $Cache.PhaseReader = 'PowerShell'
        Write-Warning "Using the original phase reader. $($_.Exception.Message)"
    }
}

function Write-PatrickStage17 {
    param([hashtable]$Cache,[string]$Stage)
    $now = $Cache.Clock.ElapsedMilliseconds
    $elapsed = $now - $Cache.LastMs
    $Cache.LastMs = $now
    Write-Host "Report    $Stage    $elapsed ms"
    $count = if ($null -ne $Cache.Windows) { $Cache.Windows.Count } else { 0 }
    [pscustomobject]@{
        Stage=$Stage; DurationMs=$elapsed; ElapsedMs=$now; NativeRows=$Cache.Frames.Count
        PhaseReader=$Cache.PhaseReader; GpuWindows=$count; FrameFields=$Cache.FrameFields
    } | Export-Csv -LiteralPath (Join-Path $Cache.Output 'report-timing.csv') -NoTypeInformation -Append
}

function Compress-PatrickReport17 {
    param([Parameter(Mandatory)][string]$Output,[Parameter(Mandatory)][string]$Partial)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    Add-Type -AssemblyName System.IO.Compression
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $root = (Get-Item -LiteralPath $Output).FullName.TrimEnd([char[]]'\/')
    $files = @{}
    foreach ($file in (Get-ChildItem -LiteralPath $root -Recurse -Force -File)) {
        $key = $file.FullName.Substring($root.Length + 1).Replace('\','/')
        $files.Add($key,$file.Length)
    }
    [IO.Compression.ZipFile]::CreateFromDirectory($root,$Partial,[IO.Compression.CompressionLevel]::Fastest,$false)
    $zip = [IO.Compression.ZipFile]::OpenRead($Partial)
    try {
        foreach ($entry in $zip.Entries) {
            $key = $entry.FullName.Replace('\','/')
            if ($key.EndsWith('/') -and !$entry.Length) { continue }
            if (!$files.ContainsKey($key) -or $files[$key] -ne $entry.Length) {
                throw "Unexpected, duplicate or truncated ZIP entry $key"
            }
            $files.Remove($key)
        }
        if ($files.Count) { throw "Missing $($files.Count) ZIP entries" }
    } finally { $zip.Dispose() }
    Write-Host "Report    ZIP and file checks    $($timer.ElapsedMilliseconds) ms"
}
