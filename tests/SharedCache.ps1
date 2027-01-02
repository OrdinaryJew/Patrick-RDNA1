# Synthetic private index plans only. No graphics device, game data or cache required.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/../launcher/SharedCache.ps1"
$work = Join-Path ([IO.Path]::GetTempPath()) ('Patrick shared plans ' + [guid]::NewGuid().ToString('N'))
$cache = Join-Path $work 'Native'
$index = Join-Path $cache 'sharedcache-leads-v1.json'
$other = Join-Path $work 'Quality'
$header = 'UtcMs,Frame,Family,Groups,Indices,Compacted,Status,Topology,UniqueIds,PackedBytes,VerifiedReturn,LostBatches'

function New-PlanFixture([string]$Id,[long]$Begin,[int]$Compact=1) {
    $dir = New-PatrickFolder (Join-Path $work $Id)
    [ordered]@{Status='Valid';Session=$Id;FirstUtcMs=$Begin;DroppedDrawsTotal=0} | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $dir 'geometry-summary.json') -Encoding UTF8
    '{"Status":"NoMarkers"}' | Set-Content -LiteralPath (Join-Path $dir 'static-summary.json') -Encoding UTF8
    '{"Status":"Observed","Complete":7,"VerifiedReturns":3,"LostBatches":0,"Invalid":0,"Mismatch":0}' |
        Set-Content -LiteralPath (Join-Path $dir 'topology-summary.json') -Encoding UTF8
    $a = 'a'*64
    $b = 'b'*64
    $c = 'c'*64
    $d = 'd'*64
    # A is smaller and verified, B is larger, C is unverified, D has no
    # previous matching observation in this compaction mode.
    $rows = @($header
        "$Begin,1,1234567890abcdef,1,12,$Compact,Complete,$a,4,40,0,0"
        "$Begin,1,1234567890abcdef,1,3,1,Complete,$b,3,18,0,0"
        "$Begin,1,1234567890abcdef,1,12,1,Complete,$c,4,40,0,0"
        "$($Begin+1000),32,1234567890abcdef,1,12,$Compact,Complete,$a,4,40,1,0"
        "$($Begin+1000),32,1234567890abcdef,1,3,1,Complete,$b,3,18,1,0"
        "$($Begin+1000),32,1234567890abcdef,1,12,1,Complete,$c,4,40,0,0"
        "$($Begin+1000),32,1234567890abcdef,1,12,0,Complete,$d,4,40,1,0")
    [IO.File]::WriteAllLines((Join-Path $dir 'topology.csv'),[string[]]$rows)
}

function Test-PlanFixture([string]$Id,[string]$Root,[bool]$Record=$true) {
    $dir = Join-Path $work $Id
    Export-PatrickSharedCache $dir $Root $Id -Publish:$Record -WarningAction SilentlyContinue
    [IO.File]::ReadAllText((Join-Path $dir 'sharedcache-summary.json')) | ConvertFrom-Json
}

try {
    New-PlanFixture first 100000
    $s = Test-PlanFixture first $cache
    if ($s.Status -ne 'Observed' -or $s.History -ne 'Recorded' -or $s.PriorDrives -ne 0 -or
        $s.RepeatedPlans -ne 2 -or $s.Shortlisted -ne 1 -or $s.IndexBytes -ne 48 -or $s.PackedBytes -ne 40 -or
        $s.ReplacedDraws -ne 0 -or $s.OmittedGroups -ne 0) { throw "Wrong plan accounting. $($s | ConvertTo-Json)" }
    New-PlanFixture second 200000
    foreach ($pass in 1,2) {
        $s = Test-PlanFixture second $cache
        if ($s.SeenBefore -ne 1 -or $s.PriorDrives -ne 1 -or $s.History -ne 'Recorded') {
            throw "Cross-drive history or re-export failed. $($s | ConvertTo-Json)"
        }
    }
    $s = Test-PlanFixture second $other $false
    if ($s.History -ne 'Skipped' -or (Test-Path -LiteralPath $other)) { throw 'Recovery mutated history' }
    New-PlanFixture third 300000 0
    $s = Test-PlanFixture third $cache
    if ($s.PriorDrives -ne 2 -or $s.SeenBefore -ne 0) { throw 'Distinct compact modes were mixed' }
    $before = [IO.File]::ReadAllText($index)
    New-PlanFixture duplicate 100000
    if ((Test-PlanFixture duplicate $cache).History -ne 'Unavailable') { throw 'Duplicate capture accepted' }
    $third = Join-Path $work 'third'
    '{"Status":"Partial"}' | Set-Content -LiteralPath (Join-Path $third 'topology-summary.json') -Encoding UTF8
    if ((Test-PlanFixture third $cache).Status -ne 'Incomplete' -or
        (Test-Path -LiteralPath (Join-Path $third 'sharedcache-candidates.csv')) -or
        [IO.File]::ReadAllText($index) -cne $before) { throw 'Partial capture advanced the index or retained stale leads' }
    [IO.File]::WriteAllText($index,'broken')
    if ((Test-PlanFixture first $cache).History -ne 'Unavailable' -or
        [IO.File]::ReadAllText($index) -cne 'broken') { throw 'Invalid cache was overwritten' }
} finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
}
