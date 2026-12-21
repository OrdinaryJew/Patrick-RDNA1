# Compare manually captured scene CSVs. Match the save, path, weather,
# camera and settings before interpreting any warning as a regression.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Baseline,
    [Parameter(Mandatory=$true)][string]$Candidate
)
$ErrorActionPreference = 'Stop'
function Read-PatrickSceneFile([string]$Path) {
    if (Test-Path $Path -PathType Container) { $Path = Join-Path $Path 'all-scenes.csv' }
    if ($Path -like '*.zip') {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Path).Path)
        try {
            $entry = $archive.GetEntry('all-scenes.csv')
            if (!$entry) { throw 'Only Test 16 segmented capture packages contain all-scenes.csv.' }
            $reader = [IO.StreamReader]::new($entry.Open())
            try { $reader.ReadToEnd() | ConvertFrom-Csv } finally { $reader.Dispose() }
        } finally { $archive.Dispose() }
    } else { Import-Csv -LiteralPath $Path }
}
$control = @(Read-PatrickSceneFile $Baseline)
$test = @(Read-PatrickSceneFile $Candidate)
foreach ($name in (@('Opening','Indoor','FreeRoam','Demanding') + @(@($control.Scene) + @($test.Scene) | Where-Object { $_ -match '^Manual[0-9]+$' } | Sort-Object -Unique))) {
    $a = @($control | Where-Object Scene -eq $name)
    $b = @($test | Where-Object Scene -eq $name)
    if (!$a.Count -and !$b.Count) { continue }
    if ($a.Count -ne 1 -or $b.Count -ne 1 -or $a[0].Complete -ne 'True' -or $b[0].Complete -ne 'True' -or
        [math]::Abs([double]$a[0].ObservedSec - [double]$b[0].ObservedSec) -gt 2 -or
        [double]$a[0].AverageFPS -le 0 -or [double]$a[0].P95ms -le 0) {
        Write-Warning "Need one complete, equal-duration $name sample in each run."
        continue
    }
    $baseRow = $a[0]
    $row = $b[0]
    $speed = 100 * ([double]$row.AverageFPS / [double]$baseRow.AverageFPS - 1)
    $tail = 100 * ([double]$row.P95ms / [double]$baseRow.P95ms - 1)
    $known = $baseRow.PressureCoverage -eq 'At least 90%' -and $row.PressureCoverage -eq 'At least 90%'
    [pscustomobject]@{
        Scene=$name
        Compared="$($row.Profile) vs $($baseRow.Profile)"
        FPSChangePct=[math]::Round($speed,2)
        P95msChangePct=[math]::Round($tail,2)
        WorstHeadroomChangeMiB=$(if ($known) { [int]$row.MinHeadroomMiB - [int]$baseRow.MinHeadroomMiB })
        MeetsMemoryGoal=$(if ($known) { [double]$row.Below512Pct -eq 0 -and [int]$row.MinHeadroomMiB -ge 512 })
        PerformanceWarning=($speed -lt -5 -or $tail -gt 10)
    }
}
