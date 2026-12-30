# Local synthetic families, timestamps, and marker presses. No game assets.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Static.ps1"
$work = Join-Path ([IO.Path]::GetTempPath()) ('Patrick views ' + [guid]::NewGuid().ToString('N'))
$cache = Join-Path $work 'static'
$index = Join-Path $cache 'view-leads-v1.json'
$familyHeader = 'UtcMs,Frame,Family,Path,Dispatch,Phase3Class,DepthCommutative,GroupBytes,MaxPrimitives,Draws,DirectGroups,IndirectCapSum,ComputeAcross,FullAcross,DroppedDrawsTotal'
$geoHeader = 'UtcMs,Frame,Path,Dispatch,Phase3Class,DepthCommutative,GroupBytes,MaxPrimitives,Draws,DirectGroups,IndirectCapSum,ComputeAcross,FullAcross,FullSameFrame,ComputeEvictions,FullEvictions,DroppedDrawsTotal'

function New-ViewFixture([string]$Id,[long]$Begin,[switch]$Capped) {
    $dir = New-PatrickFolder "$work\$Id"
    $events = @('Event,QPC,UTC'
        "Road,1000,$([datetimeoffset]::FromUnixTimeMilliseconds($Begin+6000).UtcDateTime.ToString('o'))"
        "Guardrail,11000,$([datetimeoffset]::FromUnixTimeMilliseconds($Begin+16000).UtcDateTime.ToString('o'))"
        "Reference,21000,$([datetimeoffset]::FromUnixTimeMilliseconds($Begin+26000).UtcDateTime.ToString('o'))")
    [IO.File]::WriteAllLines("$dir\events.csv",[string[]]$events)
    [IO.File]::WriteAllLines("$dir\opening-anchor.csv",[string[]]@('QPC,Frequency,UTC,ProcessID',
        "500,1000,$([datetimeoffset]::FromUnixTimeMilliseconds($Begin+5500).UtcDateTime.ToString('o')),42"))
    $families = @($familyHeader)
    $geometryRows = @($geoHeader)
    foreach ($n in 0..16) {
        $ms = $Begin + 2000*$n
        $frame = 1+31*$n
        $road = if ($n -in 1..4) { 5 } else { 1 }
        $rail = if ($n -in 6..9) { 3 } else { 1 }
        $total = $road + $rail + 1
        if ($Capped -and $n -in 11..14) {
            foreach ($j in 4..97) {
                $families += "$ms,$frame,$($j.ToString('x16')),arena,single,1,0,512,128,1,0,100,0,0,0"
            }
            $total += 94
        } else { $families += "$ms,$frame,abcdef0000000001,arena,single,1,0,512,128,$road,0,100,0,0,0" }
        $families += "$ms,$frame,abcdef0000000002,arena,single,1,0,512,128,$rail,0,100,0,0,0"
        $families += "$ms,$frame,abcdef0000000003,arena,single,1,0,512,128,1,0,100,0,0,0"
        $geometryRows += "$ms,$frame,arena,single,1,0,512,128,$total,0,$($total*100),0,0,0,0,0,0"
    }
    [IO.File]::WriteAllLines("$dir\families.csv",[string[]]$families)
    [IO.File]::WriteAllLines("$dir\geometry.csv",[string[]]$geometryRows)
    $a = 'a'*64
    $b = 'b'*64
    $topology = @('UtcMs,Frame,Family,Groups,Indices,Compacted,Status,Topology,UniqueIds,PackedBytes,VerifiedReturn,LostBatches'
        "$($Begin+2000),32,abcdef0000000001,1,6,1,Complete,$a,4,28,0,0"
        "$($Begin+6002),94,abcdef0000000001,1,6,1,Complete,$a,4,28,1,0"
        "$($Begin+4000),63,abcdef0000000001,1,0,1,Empty,,0,0,0,0"
        "$($Begin+16000),249,abcdef0000000002,1,3,1,Complete,$b,3,18,0,0"
        "$($Begin+24000),373,abcdef0000000002,1,3,1,Complete,$b,3,18,1,0"
        "$($Begin+34000),528,abcdef0000000001,1,6,1,Complete,$a,4,28,1,0")
    [IO.File]::WriteAllLines("$dir\topology.csv",[string[]]$topology)
    & "$PSScriptRoot\..\launcher\Measure-Geometry.ps1" -Session $dir -Cache "$work\layouts"
}

function Test-ViewReport([string]$Id,[bool]$Record=$true) {
    $dir = Join-Path $work $Id
    Export-PatrickStatic $dir $dir $cache $Id -Publish:$Record -WarningAction SilentlyContinue
    [IO.File]::ReadAllText("$dir\static-summary.json") | ConvertFrom-Json
}

try {
    New-ViewFixture first 100000
    $s = Test-ViewReport first
    if ($s.Status -ne 'Compared' -or $s.History -ne 'Recorded' -or $s.Leads -ne 2 -or
        $s.CoveragePct -ne 100 -or $s.ReferenceFrames -ne 4 -or $s.PriorDrives -ne 0 -or $s.ReplacedDraws -ne 0) {
        throw "First view survey failed. $($s | ConvertTo-Json)"
    }
    $rows = @(Import-Csv -LiteralPath "$work\first\static-candidates.csv")
    if ($rows.Count -ne 6 -or $rows[0].Target -ne 'Road' -or $rows[0].ExcessPerSample -ne 4 -or
        $rows[0].Draws -ne 20 -or $rows[1].Target -ne 'Guardrail' -or $rows[1].Draws -ne 12 -or $rows[2].Lead -ne 'False') {
        throw 'Family counts or ranking mismatch'
    }
    New-ViewFixture second 200000 -Capped
    $s = Test-ViewReport second
    $rows = @(Import-Csv -LiteralPath "$work\second\static-candidates.csv")
    if ($s.CappedFrames -ne 4 -or $s.CoveragePct -ge 100 -or $s.PriorDrives -ne 1 -or $rows[0].ReferenceUpper -ne 4 -or
        $rows[0].ReferenceDraws -ne 0 -or $rows[0].PriorDrives -ne 1 -or $rows[1].PriorDrives -ne 1) {
        throw "Capped references or cross-drive lookup failed. $($s | ConvertTo-Json)"
    }
    $top = [IO.File]::ReadAllText("$work\second\topology-summary.json") | ConvertFrom-Json
    if ($top.Status -ne 'Observed' -or $top.History -ne 'Recorded' -or $top.Candidates -ne 1 -or
        $top.Matched -ne 4 -or $top.Unmatched -ne 1 -or $top.Empty -ne 1) { throw "Index join failed. $($top | ConvertTo-Json)" }
    $plans = @(Import-Csv -LiteralPath "$work\second\topology-candidates.csv")
    if ($plans.Count -ne 2 -or $plans[0].PriorDrives -ne 1 -or $plans[0].Draws -ne 2 -or
        $plans[0].VerifiedReturns -ne 1 -or $plans[1].SeenInReference -ne 'True' -or $plans[1].PriorDrives) {
        throw 'Incorrect topology shortlist or historical digest count'
    }
    $s = Test-ViewReport first
    $old = [IO.File]::ReadAllText($index)
    if ($s.PriorDrives -ne 0 -or ($old | ConvertFrom-Json).Runs.Count -ne 2) { throw 'Counted future or recovered run twice' }
    New-ViewFixture copied 100000
    if ((Test-ViewReport copied).History -ne 'Unavailable') { throw 'Reused a renamed capture' }
    New-ViewFixture dropped 250000
    foreach ($file in 'geometry.csv','families.csv') {
        $source = "$work\dropped\$file"
        $lines = [IO.File]::ReadAllLines($source)
        $lines[-1] = $lines[-1] -replace ',0$',',5'
        if ($file -eq 'families.csv') {
            $lines[-2] = $lines[-2] -replace ',0$',',5'
            $lines[-3] = $lines[-3] -replace ',0$',',5'
        }
        [IO.File]::WriteAllLines($source,$lines)
    }
    & "$PSScriptRoot\..\launcher\Measure-Geometry.ps1" -Session "$work\dropped" -Cache "$work\layouts"
    $dropped = Test-ViewReport dropped
    if ($dropped.Status -ne 'Partial' -or $dropped.DroppedDraws -ne 5 -or $dropped.Leads -or
        $dropped.History -ne 'Skipped' -or [IO.File]::ReadAllText($index) -cne $old) {
        throw 'Dropped frames leaked into history or hid surviving observations.'
    }
    New-ViewFixture third 300000
    if ((Test-ViewReport third $false).History -ne 'Skipped') { throw 'Recorded unconfirmed run' }
    $badTopology = "$work\third\topology.csv"
    [IO.File]::WriteAllText($badTopology,([IO.File]::ReadAllText($badTopology).Replace(',4,28,',',4,24,')))
    $s = Test-ViewReport third $false
    $bad = [IO.File]::ReadAllText("$work\third\topology-summary.json") | ConvertFrom-Json
    if ($s.Leads -ne 2 -or $bad.Status -ne 'Invalid' -or [IO.File]::Exists("$work\third\topology-candidates.csv")) {
        throw 'Damaged topology survived or interfered with independent family evidence'
    }
    $events = [IO.File]::ReadAllLines("$work\third\events.csv")
    [IO.File]::WriteAllLines("$work\third\events.csv",[string[]]$events[0..2])
    $s = Test-ViewReport third
    if ($s.Status -ne 'NoReference' -or $s.Leads) { throw 'Promoted unreferenced family' }
    $events[2] = 'Guardrail,11000,1970-01-01T00:05:10.0000000Z'
    [IO.File]::WriteAllLines("$work\third\events.csv",$events)
    if ((Test-ViewReport third).Status -ne 'Invalid') { throw 'QPC and UTC disagreement ignored' }
    $events[2] = 'Guardrail,5000,1970-01-01T00:05:10.0000000Z'
    [IO.File]::WriteAllLines("$work\third\events.csv",$events)
    if ((Test-ViewReport third).Status -ne 'NoTarget') { throw 'Overlapping windows counted twice' }
    $stream = "$work\third\families.csv"
    $raw = [IO.File]::ReadAllText($stream)
    [IO.File]::WriteAllText($stream,$raw.TrimEnd())
    if ((Test-ViewReport third).Status -ne 'Invalid' -or [IO.File]::Exists("$work\third\static-candidates.csv")) {
        throw 'Partial final record or stale lead survived recovery'
    }
    [IO.File]::WriteAllText($stream,$raw.Replace('abcdef0000000002','abcdef0000000001'))
    if ((Test-ViewReport third).Status -ne 'Invalid' -or [IO.File]::ReadAllText($index) -cne $old) {
        throw 'Repeated row or invalid export changed history'
    }
    [IO.File]::WriteAllText($index,'{"Version":1,"Runs":[{}]}')
    $s = Test-ViewReport second
    if ($s.History -ne 'Unavailable' -or $s.Leads -ne 2 -or [IO.File]::ReadAllText($index) -cne '{"Version":1,"Runs":[{}]}') {
        throw 'Corrupt history was overwritten or suppressed local results'
    }
    Write-Host 'Passed Navi marker ranking, reference limits, replay exclusion and history recovery.'
} finally {
    if ([IO.Directory]::Exists($work)) { Remove-Item -LiteralPath $work -Recurse -Force }
}
