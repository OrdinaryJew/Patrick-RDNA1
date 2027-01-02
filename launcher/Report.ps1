# The session contains Patrick diagnostics. Only named diagnostics can enter an archive.
. "$PSScriptRoot\Storage.ps1"
. "$PSScriptRoot\SharedCache.ps1"
. "$PSScriptRoot\Workload.ps1"

function Write-PatrickResolution([string]$Session) {
    $counts = @{}
    $total = 0
    $absent = @()
    foreach ($file in 'play.log','play.err') {
        $path = Join-Path $Session $file
        if (![IO.File]::Exists($path)) { $absent += $file; continue }
        foreach ($line in [IO.File]::ReadLines($path)) {
            if (!$line.Contains('Patrick FSR ok')) { continue }
            if ($line -cmatch '\bPatrick FSR ok input=([1-9]\d{0,4}x[1-9]\d{0,4}) output=([1-9]\d{0,4}x[1-9]\d{0,4})\b') {
                $counts["$($Matches[1])/$($Matches[2])"]++
                $total++
            }
        }
    }
    $sizes = @(foreach ($key in ($counts.Keys | Sort-Object)) {
        $src,$dst = $key.Split('/')
        [pscustomobject]@{Input=$src; Output=$dst; Samples=$counts[$key]}
    })
    [ordered]@{
        Status = if ($total) { 'Observed' } else { 'Missing' }
        SuccessfulSamples = $total
        Dimensions = $sizes
        MissingLogs = $absent
        Scope = 'Sparse successful dispatch messages only. No inference about unsampled frames, frame rate or a fallback.'
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath "$Session\resolution.json" -Encoding UTF8
}

function Get-PatrickResourceSummary([string]$Session,$Segments) {
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $windows = @([pscustomobject]@{Scene='Overall'; Begin=0L; End=[long]::MaxValue})
    foreach ($part in $Segments) {
        $clock = Join-Path $part.FullName 'capture-clock.txt'
        if (![IO.File]::Exists($clock)) { continue }
        try {
            $meta = Get-Content -LiteralPath $clock -Raw | ConvertFrom-StringData
            # Compare instants, not local time strings. Preserve sub-ms scene boundaries.
            $begin = [datetimeoffset]::Parse($meta.CaptureStartUTC,$inv).UtcDateTime.Ticks
            $end = [datetimeoffset]::Parse($meta.CaptureEndUTC,$inv).UtcDateTime.Ticks
            $windows += [pscustomobject]@{Scene=$part.Name; Begin=$begin; End=$end}
        } catch { Write-Warning "Could not align sensor samples for $($part.Name)." }
    }
    foreach ($source in 'AMD','Process') {
        if ($source -eq 'AMD') {
            $file = "$Session\amd-adlx.csv"
            $stamp = 'UtcMs'
            $id = 'Adapter'
            $fields = [ordered]@{VramMB='VramMB'; BusyPct='BusyPct'; CoreMHz='CoreMHz'; MemoryMHz='MemoryMHz'
                EdgeC='EdgeC'; HotspotC='HotspotC'; PowerW='PowerW'; FanRPM='FanRPM'}
        } else {
            $file = "$Session\process-memory.csv"
            $stamp = 'utc_ms'
            $id = 'pid'
            $fields = [ordered]@{working_set_bytes='WorkingSetMiB'; private_bytes='PrivateMiB'; obs_open='ObsOpenPct'}
        }
        if (![IO.File]::Exists($file)) { continue }
        try {
            $rows = @(foreach ($row in (Import-Csv -LiteralPath $file)) {
                if ($row.$stamp -notmatch '^[0-9]{1,14}$' -or $row.$id -notmatch '^[0-9]{1,10}$') { continue }
                $ticks = [datetimeoffset]::FromUnixTimeMilliseconds([long]$row.$stamp).UtcDateTime.Ticks
                $row | Add-Member NoteProperty Instant $ticks -PassThru
            })
            foreach ($group in ($rows | Group-Object -Property $id)) {
                foreach ($w in $windows) {
                    $slice = @($group.Group | Where-Object { $_.Instant -ge $w.Begin -and $_.Instant -lt $w.End })
                    foreach ($field in $fields.Keys) {
                        $values = @(foreach ($sample in $slice) {
                            $v = 0.0
                            if (![double]::TryParse($sample.$field,[Globalization.NumberStyles]::Float,$inv,[ref]$v) -or
                                [double]::IsInfinity($v) -or [double]::IsNaN($v)) { continue }
                            if ($field -eq 'obs_open') { if ($v -in 0,1) { $v * 100 } }
                            elseif ($field.EndsWith('_bytes')) { $v / 1MB }
                            else { $v }
                        })
                        if (!$values.Count) { continue }
                        $stats = $values | Measure-Object -Average -Minimum -Maximum
                        [pscustomobject]@{
                            Scene=$w.Scene; Source=$source; AdapterOrPid=$group.Name; Metric=$fields[$field]
                            Samples=$stats.Count; Minimum=$stats.Minimum.ToString('0.###',$inv)
                            Average=$stats.Average.ToString('0.###',$inv); Peak=$stats.Maximum.ToString('0.###',$inv)
                        }
                    }
                }
            }
        } catch { Write-Warning "Could not summarize $source sensor data. $_" }
    }
}

function Export-PatrickReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Session,
        [Parameter(Mandatory)][string]$Cache,
        [Parameter(Mandatory)][string]$Desktop,
        [switch]$ReadOnly
    )
    $ErrorActionPreference = 'Stop'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    Add-Type -AssemblyName System.IO.Compression
    Assert-PlainPath $Session
    $dir = Get-Item -LiteralPath $Session
    $Session = $dir.FullName
    foreach ($item in (Get-ChildItem -LiteralPath $Session -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected link in diagnostics folder.' }
    }
    $mode = (Get-Content -LiteralPath "$Session\mode.txt" -Raw).Trim()
    if ($mode -cnotin 'Diagnostic','Clean','External') { throw 'Unknown capture mode.' }
    try { & "$PSScriptRoot\Mark-Patrick.ps1" -Session $Session -Split }
    catch { Write-Warning "Timing analysis interrupted. Keeping raw data. $_" }
    if ($mode -eq 'Diagnostic') {
        try {
            $scale = if ([IO.File]::Exists("$Session\scale.txt")) { [IO.File]::ReadAllText("$Session\scale.txt").Trim() } else { 'Unknown' }
            if ($scale -cnotin 'Native','Quality','Unknown') { throw 'Unknown FSR scale.' }
            # Recovery may be running under another preset. Never update
            # that profile's discovery history with a recovered session.
            $publish = !$ReadOnly -and $scale -ne 'Unknown' -and (Get-PatrickReportProfile $Session) -ne 'Unknown' -and
                [IO.File]::Exists("$Session\exit.txt") -and
                [IO.File]::ReadAllText("$Session\exit.txt").Trim() -ceq '0'
            $static = if ($publish) { New-PatrickFolder "$Cache\$scale" } else { Join-Path $Cache $scale }
            & "$PSScriptRoot\Measure-Geometry.ps1" -Session $Session -Cache $static -ReadOnly:(!$publish)
            Export-PatrickStatic $Session $Session $static $dir.Name -Publish:$publish
            Export-PatrickSharedCache $Session $static $dir.Name -Publish:$publish
        } catch { Write-Warning "Geometry analysis interrupted. Keeping raw data. $_" }
    }
    $segments = @(Get-ChildItem -LiteralPath $Session -Directory | Where-Object {
        $_.Name -match '^(Opening|Manual[0-9]+)-[0-9]+$' -and !($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
    })
    if ($mode -eq 'External') {
        # Keep the full trace local for recovery. Export only filtered, explicitly marked timings.
        $allowed = @('mode.txt','capture-error.txt','capture-status.txt','markers.csv')
        $segments = @($segments | Where-Object {
            $_.Name -like 'Manual*' -and [IO.File]::Exists("$($_.FullName)\scene-summary.csv") -and
                (Import-Csv -LiteralPath "$($_.FullName)\scene-summary.csv").Source -eq 'External Larp-Navi (larp.exe)'
        })
        if (!$segments.Count) { Write-Warning 'No external manual timings available. Saving recorder status only.' }
    } else {
        try { Write-PatrickResolution $Session }
        catch { Write-Warning "FSR sample summary unavailable. $_" }
        try {
            $resources = @(Get-PatrickResourceSummary $Session $segments)
            if ($resources.Count) { $resources | Export-Csv -LiteralPath "$Session\resources.csv" -Encoding UTF8 -NoTypeInformation }
            else { Write-Warning 'No sensor samples available.' }
        } catch { Write-Warning "Sensor analysis unavailable. $_" }

        try { Export-PatrickWorkload $Session $segments }
        catch { Write-Warning "Runtime workload summary unavailable. $_" }
        $allowed = @('mode.txt','scale.txt','last-preload.json','workload.json','workload-windows.csv','build.json','requested.ini','after.ini','preset.txt','source.txt','capture-error.txt','exit.txt',
            'play.log','play.err','opening-anchor.csv','continuous.csv','markers.csv','events.csv',
            'presentmon-stderr.txt','capture-status.txt','capture-ready.txt','capture-stop.txt','process-memory.csv',
            'amd-adlx.csv','amd-status.txt','resolution.json','resources.csv','cache-before.json','cache-after.json')
        if ((Get-PatrickReportProfile $Session) -ne 'Unknown') { $allowed += 'profile.txt' }
        if ($mode -eq 'Diagnostic') {
            $allowed += 'geometry.csv','geometry-summary.json','geometry-layouts.csv','families.csv',
                'static-summary.json','static-windows.csv','static-candidates.csv',
                'topology.csv','topology-summary.json','topology-candidates.csv','sharedcache-summary.json','sharedcache-candidates.csv'
        }
    }
    $entries = @(foreach ($file in $allowed) { $file }
        foreach ($part in $segments) {
            foreach ($name in 'capture-clock.txt','Patrick-PresentMon.csv','scene-summary.csv','frame-summary.csv',
                'frame-windows.csv','per-second.csv','capture-validation.txt') { "$($part.Name)/$name" }
        }
    )
    [void][IO.Directory]::CreateDirectory($Desktop)
    $stem = if ($mode -eq 'External') {
        Join-Path $Desktop "Patrick 1.0.3 T1 - External Larp-Navi - $($dir.Name)"
    } else { Join-Path $Desktop "Patrick 1.0.3 T1 - Driving - $mode - $($dir.Name)" }
    $path = "$stem.zip"
    $index = 1
    while (Test-Path -LiteralPath $path) { $path = "$stem - Recovery $index.zip"; $index++ }
    $tmp = Join-Path $Desktop ("Patrick-" + [guid]::NewGuid().ToString('N') + '.partial')
    try {
        $zip = [IO.Compression.ZipFile]::Open($tmp,[IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($entry in $entries) {
                $from = Join-Path $Session $entry
                if (![IO.File]::Exists($from)) { continue }
                if ((Get-Item -LiteralPath $from -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$from,$entry)
            }
        } finally { $zip.Dispose() }
        $check = [IO.Compression.ZipFile]::OpenRead($tmp)
        try {
            if (!$check.GetEntry('mode.txt')) { throw 'The Patrick report is missing its mode.' }
        } finally { $check.Dispose() }
        [IO.File]::Move($tmp,$path)
    } finally { [IO.File]::Delete($tmp) }
    Write-Host "Patrick report saved to $path"
    return $path
}
