[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache)
$ErrorActionPreference='Stop'
if (!(Get-Command Assert-PlainPath -CommandType Function -ErrorAction SilentlyContinue)) {
    . "$PSScriptRoot\..\test1\Storage.ps1"
}
if (![IO.Path]::IsPathRooted($Cache) -or (Split-Path $Cache -Leaf) -cnotmatch '\Alocal-[a-f0-9]{12}\z') {
    throw 'Expected an absolute Patrick cache generation.'
}
$dir=Join-Path $Cache 'PatrickGeometry24'
$report=Join-Path $Cache 'patrick-bake24.csv'
$active=Join-Path $dir 'active24.bin'
$metadata=Join-Path $dir 'private24.bin'
$stamp=Join-Path $dir 'receipt24.txt'
foreach ($path in $dir,$report,$active,$metadata,$stamp) { Assert-PlainPath $path }
if (![IO.Directory]::Exists($dir)) { throw 'Missing Patrick geometry directory.' }
$studies=[string[]]@(foreach ($item in (Get-ChildItem -LiteralPath $dir -Filter 'study-*.bin' -Force | Sort-Object Name)) {
    if ($item.Name -cnotmatch '\Astudy-[0-9]{1,10}-[0-9]{1,20}\.bin\z') { continue }
    Assert-PlainPath $item.FullName
    if ($item.PSIsContainer) { throw 'Unexpected geometry study directory.' }
    $item.Name
})
function Get-PatrickBakeStamp24 {
    # Only the public summary and file metadata are read on warm starts.
    # Native replay independently checks record bounds, key and checksum.
    if (![IO.File]::Exists($active) -or ![IO.File]::Exists($metadata) -or ![IO.File]::Exists($report)) { return }
    $a=[IO.FileInfo]::new($active)
    $m=[IO.FileInfo]::new($metadata)
    if ($a.Length -gt 64MB -or $m.Length -gt (16MB+80) -or [IO.FileInfo]::new($report).Length -gt 1024) { return }
    $lines=[IO.File]::ReadAllLines($report)
    if ($lines.Length -ne 2 -or $lines[0] -cne 'Schema,Spools,Observed,Interrupted,Rejected,Previous,Conflicts,StableKeys,TopologyOnly,Records,LiveFaces,ArchiveBytes,Evicted,ElapsedMs,PendingKeys,BlockedKeys,BlockAll,SkippedEmpty,DistinctPages,NewPages,NewPagesKept,MergedObservations,ReobservedPages,AgedPages,CompactPages,ConvertedRecords' -or
        $lines[1] -cnotmatch '\A2(,[0-9]{1,10}){25}\z') { return }
    return "2/$($a.Length)/$($a.LastWriteTimeUtc.Ticks)/$($m.Length)/$($m.LastWriteTimeUtc.Ticks)/$((Get-FileHash -LiteralPath $report -Algorithm SHA256).Hash)"
}
$warm=$false
if (!$studies.Length -and [IO.File]::Exists($stamp) -and [IO.FileInfo]::new($stamp).Length -le 256) {
    $actual=Get-PatrickBakeStamp24
    $warm=$actual -and [IO.File]::ReadAllText($stamp) -ceq $actual
}
if (!$warm) {
    if (!('Patrick.Test24.Bake' -as [type])) { Add-Type -Path "$PSScriptRoot\Bake.cs" -ErrorAction Stop }
    Write-Host "Patrick Assets    Compiling local geometry from $($studies.Length) new studies."
    [Patrick.Test24.Bake]::Run($Cache,$studies)
    $current=Get-PatrickBakeStamp24
    if (!$current) { throw 'Missing geometry publication.' }
    $tmp="$stamp.$([guid]::NewGuid().ToString('N'))"
    $backup="$tmp.old"
    try {
        [IO.File]::WriteAllText($tmp,$current,[Text.Encoding]::ASCII)
        if ([IO.File]::Exists($stamp)) { [IO.File]::Replace($tmp,$stamp,$backup) }
        else { [IO.File]::Move($tmp,$stamp) }
    } finally {
        [IO.File]::Delete($tmp)
        [IO.File]::Delete($backup)
    }
}
$summary=Import-Csv -LiteralPath $report
if ($summary.Schema -ne '2' -or $summary.Records -notmatch '^\d+$' -or
    [long]$summary.Records -ne ([long]$summary.StableKeys+[long]$summary.TopologyOnly)) { throw 'Invalid geometry receipt.' }
Write-Host "Patrick Assets    Stable keys $($summary.StableKeys)    Pending $($summary.PendingKeys)    Compact pages $($summary.CompactPages)"
if (!$warm) {
    Write-Host "  Distinct pages $($summary.DistinctPages)    New admitted $($summary.NewPagesKept) of $($summary.NewPages)    Seen again $($summary.ReobservedPages)"
    Write-Host "  Duplicates merged $($summary.MergedObservations)    Older records converted $($summary.ConvertedRecords)    Archive $($summary.ArchiveBytes) bytes"
}
if (!$warm -and ([long]$summary.Interrupted -or [long]$summary.Rejected)) {
    Write-Warning "Recovered valid geometry prefixes. Interrupted files $($summary.Interrupted), rejected records $($summary.Rejected)."
}
if ($summary.BlockAll -eq '1') { Write-Warning 'Geometry evidence unavailable or full. Direct reuse disabled.' }
if (!$summary.Records -or $summary.Records -eq '0') {
    Write-Host 'No captured geometry yet. Choose 2 for a diagnostic drive. New samples are applied when you exit the game.'
}
