# Offline integration checks for both Windows PowerShell 5.1 and pwsh.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$measure = Join-Path $PSScriptRoot '..\launcher\Measure-Geometry.ps1'
$work = Join-Path ([IO.Path]::GetTempPath()) ('Patrick geometry ' + [guid]::NewGuid().ToString('N'))
$cache = Join-Path $work 'Navi cache'
$catalogue = Join-Path $cache 'geometry-catalogue-v1.json'
$engine = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\engine\geometry.rs'))
$header = [regex]::Match($engine,'const HEADER: &str = "([^"]+)";').Groups[1].Value
if (!$header) { throw 'Missing Rust CSV header' }

function Invoke-GeometryFixture([string]$Name, [string]$Rows) {
    $dir = [IO.Directory]::CreateDirectory((Join-Path $work $Name))
    [IO.File]::WriteAllText((Join-Path $dir.FullName 'geometry.csv'),"$header`n$Rows")
    & $measure -Session $dir.FullName -Cache $cache -WarningAction SilentlyContinue
    Get-Content -LiteralPath (Join-Path $dir.FullName 'geometry-summary.json') -Raw | ConvertFrom-Json
}

try {
    $first = "1000,1,arena,multi,1,0,512,128,10,0,300,0,0,3,1,2,5`n"
    $second = "3000,32,arena,multi,1,0,512,128,9,0,200,5,4,1,2,1,9`n"
    $third = "3000,32,expanded,direct,2,1,768,64,2,24,0,1,1,0,0,0,9`n"
    $spill = "3000,32,overflow,mixed,0,0,0,0,2,3,20,0,0,0,0,0,9`n"
    $drive = $first + $second + $third + $spill
    $s = Invoke-GeometryFixture 'drive one' $drive
    if ($s.Status -ne 'Valid' -or $s.Catalogue -ne 'Recorded' -or $s.SampledFrames -ne 2 -or
        $s.Draws -ne 23 -or $s.ComputeAcross -ne 6 -or $s.FullAcross -ne 5 -or $s.FullSameFrame -ne 4 -or
        $s.DirectGroups -ne 27 -or $s.IndirectCapSum -ne 520 -or $s.DroppedDrawsTotal -ne 9 -or
        $s.LayoutClasses -ne 2 -or $s.OverflowDraws -ne 2 -or $s.ClassesSeenBefore -ne 0) {
        throw "Geometry aggregate mismatch. $($s | ConvertTo-Json)"
    }
    $s = Invoke-GeometryFixture 'drive two' ($first.Replace('1000,','4000,'))
    $row = Import-Csv -LiteralPath "$work\drive two\geometry-layouts.csv"
    if ($s.PriorDrives -ne 1 -or $s.ClassesSeenBefore -ne 1 -or $row.PriorDrives -ne '1' -or
        $row.SampledFrames -ne '1' -or $row.Draws -ne '10') { throw 'Cross-drive layout accounting failed' }
    $s = Invoke-GeometryFixture 'drive one' $drive
    $old = [IO.File]::ReadAllText($catalogue)
    if (($old | ConvertFrom-Json).Drives.Count -ne 2 -or $s.PriorDrives -ne 0 -or $s.Catalogue -ne 'Recorded') {
        throw 'Re-export double-counted the session or included a future drive'
    }
    $s = Invoke-GeometryFixture 'interrupted' ($first + $second.TrimEnd())
    if ($s.Status -ne 'Partial' -or $s.Draws -ne 10 -or !$s.PartialTail -or $s.Catalogue -ne 'Skipped') {
        throw 'Accepted a torn final record'
    }
    foreach ($bad in @(($first+$first), ($first+'broken'+"`n"), $first.Replace(',10,0,300,',',1,0,300,'), ($first+$second+$first))) {
        $s = Invoke-GeometryFixture 'damaged' $bad
        if ($s.Status -ne 'Invalid') { throw "Accepted invalid geometry data. $bad" }
    }
    $s = Invoke-GeometryFixture 'empty' ''
    if ($s.Status -ne 'Empty' -or [IO.File]::ReadAllText($catalogue) -cne $old) { throw 'Invalid capture altered catalogue' }
    foreach ($i in 1..32) {
        $s = Invoke-GeometryFixture "rolling $i" ($first.Replace('1000,',"$($i+5000),"))
    }
    $drives = ([IO.File]::ReadAllText($catalogue) | ConvertFrom-Json).Drives
    if ($drives.Count -ne 32 -or $drives.Session -contains 'drive one' -or $s.PriorDrives -ne 31) {
        throw 'Catalogue did not keep the 32 newest sessions'
    }
    [IO.File]::WriteAllText($catalogue,'{"Version":1,"Drives":[{}]}')
    $s = Invoke-GeometryFixture 'safe export' $drive
    if ($s.Catalogue -ne 'Unavailable' -or $s.Draws -ne 23 -or
        [IO.File]::ReadAllText($catalogue) -cne '{"Version":1,"Drives":[{}]}') { throw 'Damaged cache not preserved' }
    Write-Host 'Passed geometry aggregation, recovery, retention and corrupt data checks.'
} finally {
    if ([IO.Directory]::Exists($work)) { Remove-Item -LiteralPath $work -Recurse -Force }
}
