[CmdletBinding()]
param(
    [string]$RuntimeRoot='',
    [string]$PresentMonCsv=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick-Test11-PresentMon.csv'),
    [string]$GameplayVideo=''
)
$ErrorActionPreference='Stop'
if(-not $RuntimeRoot){
 $RuntimeRoot=(Get-Content -Raw -LiteralPath (Join-Path $env:LOCALAPPDATA 'Patrick\Test11\current-runtime.txt')).Trim()
}
if(-not (Test-Path -LiteralPath (Join-Path $RuntimeRoot 'test11-runtime-build.txt'))){throw 'No Test 11 build report in the selected runtime.'}
$desktop=[Environment]::GetFolderPath('Desktop')
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$folder=Join-Path $desktop "Patrick-Test11-Results-$stamp"
New-Item -ItemType Directory -Force $folder | Out-Null
$logs=Join-Path $RuntimeRoot 'logs'
if(Test-Path $logs){Get-ChildItem -LiteralPath $logs -Force | Copy-Item -Destination $folder -Recurse -Force}
Get-ChildItem -LiteralPath $RuntimeRoot -Filter '*.log' -File | ForEach-Object {
 Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $folder ('runtime-' + $_.Name))
}
foreach($name in @('test11-runtime-build.txt','SOURCE-LEDGER.json','BUILD-ID.txt','VERSION.txt','mesh-mode.txt','capture-clock.txt','active-profile.txt')){
 $p=Join-Path $RuntimeRoot $name
 if(Test-Path $p){Copy-Item $p $folder -Force}
}
$captureReport = Join-Path $folder 'capture-validation.txt'
if(-not (Test-Path -LiteralPath $PresentMonCsv -PathType Leaf)) {
 @('PresentMonCsv=missing', 'CaptureDurationValidated=false', 'Result=INCOMPLETE - no CSV supplied') | Set-Content -LiteralPath $captureReport -Encoding UTF8
} else {
 $csvItem = Get-Item -LiteralPath $PresentMonCsv
 $reader = [System.IO.StreamReader]::new($PresentMonCsv)
 try {
  $header = $reader.ReadLine()
  $rows = 0L
  while($null -ne $reader.ReadLine()) { $rows++ }
 } finally { $reader.Dispose() }
 Copy-Item -LiteralPath $PresentMonCsv -Destination $folder -Force
 @(
  "PresentMonCsv=$($csvItem.FullName)"
  "CsvBytes=$($csvItem.Length)"
  "DataRows=$rows"
  "Header=$header"
 ) | Set-Content -LiteralPath $captureReport -Encoding UTF8
 try {
    & (Join-Path $PSScriptRoot 'Measure-Patrick-Test11.ps1') -Csv $PresentMonCsv -Output $folder
 } catch {
    Add-Content -LiteralPath $captureReport -Value "Result=INCOMPLETE: $($_.Exception.Message)"
 }
}
if($GameplayVideo) {
 if(Test-Path -LiteralPath $GameplayVideo -PathType Leaf) { Copy-Item -LiteralPath $GameplayVideo -Destination $folder -Force }
 else { Add-Content -LiteralPath $captureReport -Value "GameplayVideo=missing: $GameplayVideo" }
} else { Add-Content -LiteralPath $captureReport -Value 'GameplayVideo=not supplied; upload matching video separately.' }
$settings=Get-ChildItem (Join-Path $RuntimeRoot 'data') -Filter settings.ini -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
if($settings){Copy-Item $settings.FullName (Join-Path $folder 'settings.ini') -Force}
# Decode the versioned runtime line. Match by pool name, never by size order.
$fields = ('Frame,LocalMiB,SystemBudgetMiB,BudgetMiB,TargetMiB,ExtraReserveMiB,PoolMiB,PoolBudgetMiB,Pressure,PoolRefusals,HeapMiB,TakenMiB,KeptMiB,FreeMiB,GeometryFreeMiB,SlabLiveMiB,SlabReservedMiB,GrowthRejectedMiB,CopyRejectedMiB,Paged,PagingFailed,ViewsWaited,QueueWaits,CompactMoves,CompactMovedMiB,CompactDropped,CompactNoRoom,KeptDroppedMiB,PastTarget,OwnHeap,SharedPressure' -split ',')
$probes = [System.Collections.Generic.List[object]]::new()
$bad = 0
$clockFile = Join-Path $folder 'capture-clock.txt'
$begin = $null
$end = $null
if (Test-Path $clockFile) {
    foreach ($entry in (Get-Content $clockFile)) {
        if ($entry -match '^CaptureStartUTC=(.+)$') { $begin = [datetimeoffset]::Parse($Matches[1]) }
        if ($entry -match '^CaptureEndUTC=(.+)$') { $end = [datetimeoffset]::Parse($Matches[1]) }
    }
}
# Windows PowerShell wraps the UTF-16 runtime output across lines.
# Join only continuations and keep UTC timestamps and run IDs for attribution.
try {
 $timings = @(foreach($log in (Get-ChildItem -LiteralPath $folder -Filter 'larp-*.log' -File)) {
    $raw = (Get-Content -LiteralPath $log.FullName -Raw) -replace '\x1b\[[0-9;]*m',''
    $lines = ($raw -replace '\r?\n(?!\d{4}-\d\d-\d\dT)','') -split '\r?\n'
    $memory = @{}
    $names = 'NonLocalMiB,NonLocalBudgetMiB,CardWindowKiB,OwnedKiB,UploadedKiB,RetiredTotalKiB,FreshTotalKiB,RecycledTotalKiB,MissedTotalKiB,BumpPlaced,BumpHeaps,BumpRefused,PackSavedTotalKiB,FastTrim' -split ','
    $geometry = @{}
    foreach($line in $lines) {
        if ($line.Contains('P11V1|')) {
            $packet = ($line -replace '\s','') -split 'P11V1\|',2
            $cells = $packet[1] -split '\|'
            if ($cells.Count -ne ($names.Count+2) -or $cells[-1] -notlike 'END*' -or
                @($cells[0..$names.Count] | Where-Object { $_ -notmatch '^\d+$' }).Count) { $bad++; continue }
            $memory[$cells[0]] = $cells
            continue
        }
        if ($line.Contains('P10G1|')) {
            if (($line -replace '\s','') -match 'P10G1\|(\d+)\|(\d+)\|(\d+)\|(\d+)\|(\d+)\|(\d+)\|END') {
                $geometry[$Matches[1]] = @([long]$Matches[2],[long]$Matches[3],[long]$Matches[4],[long]$Matches[5],[long]$Matches[6])
            } else { $bad++ }
            continue
        }
        if ($line.Contains('P10V1|')) {
            $record = ($line -replace '\s','') -split 'P10V1\|',2
            $parts = $record[1] -split '\|'
            if ($parts.Count -lt ($fields.Count + 2) -or $parts[$fields.Count+1] -notlike 'END*') { $bad++; continue }
            $stamp = ($line.Trim() -split '\s+')[0]
            $row = [ordered]@{Log=$log.Name;TimeUTC=$stamp;CaptureSecond=$null}
            $valid = $true
            for ($i=0; $i -lt $fields.Count; $i++) {
                if (!$parts[$i] -and $fields[$i] -in @('HeapMiB','TakenMiB','GeometryFreeMiB')) {
                    $row[$fields[$i]] = $null
                    continue
                }
                if ($parts[$i] -notmatch '^[0-9]+$') { $valid=$false; break }
                $row[$fields[$i]] = [uint64]$parts[$i]
            }
            if (!$valid) { $bad++; continue }
            $row['HeadroomMiB'] = [long]$row['BudgetMiB'] - [long]$row['LocalMiB']
            foreach ($pool in @('Streamed','Geometry','Copies','Textures','AliasPool','FedHeap','Bind')) {
                $row[$pool+'MiB'] = 0
            }
            $row['OtherMiB'] = 0L
            foreach ($pair in ($parts[$fields.Count] -split ',')) {
                if (!$pair) { continue }
                if ($pair -notmatch '^([a-zA-Z0-9_]+):(\d+)$') { $valid=$false; break }
                $key = $Matches[1]+'MiB'
                if ($key -in @('StreamedMiB','GeometryMiB','CopiesMiB','TexturesMiB','AliasPoolMiB','FedHeapMiB','BindMiB')) {
                    $row[$key]=[long]$Matches[2]
                } else { $row['OtherMiB'] += [long]$Matches[2] }
            }
            if (!$valid) { $bad++; continue }
            if ($begin) {
                try {
                    $instant = [datetimeoffset]::Parse($stamp)
                    if ($instant -ge $begin -and (!$end -or $instant -le $end)) {
                        $row['CaptureSecond'] = [math]::Round(($instant-$begin).TotalSeconds,2)
                    }
                } catch { $bad++; continue }
            }
            $values11 = $memory[$parts[0]]
            for ($j=0; $j -lt $names.Count; $j++) {
                $row[$names[$j]] = if ($null -ne $values11) { [long]$values11[$j+1] } else { $null }
            }
            $occupancy = $geometry[$parts[0]]
            foreach ($metric in @('OccupiedKiB','CoveredKiB','SparseHeldKiB','SparseBuffers','Resting','ChunkSlackKiB')) {
                $row[$metric] = $null
            }
            if ($null -ne $occupancy) {
                $row.OccupiedKiB = $occupancy[0]
                $row.CoveredKiB = $occupancy[1]
                $row.SparseHeldKiB = $occupancy[2]
                $row.SparseBuffers = $occupancy[3]
                $row.Resting = $occupancy[4]
                $row.ChunkSlackKiB = $occupancy[1] - $occupancy[0]
            }
            $probes.Add([pscustomobject]$row)
            continue
        }
        if ($line -notmatch 'card memory summary|the card.s time by what ran') { continue }
        $values = [ordered]@{Log=$log.Name; TimeUTC=($line -split ' ')[0]}
        $patterns = [ordered]@{
            LocalMiB='card_mb=(\d+)'
            BudgetMiB='budget_mb=(\d+)'
            SamplesAtBudget='at_budget_samples=(\d+)'
            Samples='\bbudget_samples=(\d+)'
            MinHeadroomMiB='min_headroom_mb=(-?\d+)'
            MeshCompactMs='mesh emulation compact ([0-9.]+)'
            GraphicsMs='graphics queue ([0-9.]+)'
            ProbeMs='39f0e9aeb156a61c direct dispatch ([0-9.]+)'
            MeshRasterMs='mesh emulation raster ([0-9.]+)'
            MeshComputeMs='mesh emulation compute ([0-9.]+)'
        }
        foreach($entry in $patterns.GetEnumerator()){
            $values[$entry.Key]=[regex]::Match($line,$entry.Value).Groups[1].Value
        }
        [pscustomobject]$values
    }
 })
 if($timings.Count){ $timings | Export-Csv -LiteralPath (Join-Path $folder 'gpu-samples.csv') -NoTypeInformation -Encoding UTF8 }
} catch { Write-Warning "GPU summary unavailable. Keeping raw logs. $_" }
if ($probes.Count) {
    $probes | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $folder 'vram-probes.csv')
    $groups = $probes | Group-Object Log
    $summaries = foreach ($g in $groups) {
        $window = @($g.Group | Where-Object { $null -ne $_.CaptureSecond })
        $scope = 'capture'
        if (!$window.Count) { $window = @($g.Group); $scope = 'whole log' }
        $peak = $window | Sort-Object HeadroomMiB | Select-Object -First 1
        $high = @($window | Where-Object { $_.HeadroomMiB -le 0 })
        [pscustomobject]@{
            Log=$g.Name;Scope=$scope;Samples=$window.Count
            AtBudgetPct=[math]::Round(100*$high.Count/$window.Count,1)
            MinHeadroomMiB=$peak.HeadroomMiB;WorstUTC=$peak.TimeUTC
            LocalAtWorstMiB=$peak.LocalMiB;BudgetAtWorstMiB=$peak.BudgetMiB
            StreamedAtWorstMiB=$peak.StreamedMiB;GeometryAtWorstMiB=$peak.GeometryMiB
            CopiesAtWorstMiB=$peak.CopiesMiB;FreeAtWorstMiB=$peak.FreeMiB
            NonLocalAtWorstMiB=$peak.NonLocalMiB
            CardWindowAtWorstKiB=$peak.CardWindowKiB
            AliasPlanSavingsKiB=$peak.PackSavedTotalKiB
            SlabSlackAtWorstMiB=($peak.SlabReservedMiB-$peak.SlabLiveMiB)
            ChunkSlackAtWorstKiB=$peak.ChunkSlackKiB
            MaxExtraReserveMiB=($window | Measure-Object -Property ExtraReserveMiB -Maximum).Maximum
        }
    }
    $summaries | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $folder 'vram-summary.csv')
    $summaries | Format-Table -AutoSize | Out-Host
}
Add-Content -LiteralPath $captureReport -Value @("ProbeRows=$($probes.Count)","MalformedProbes=$bad")
if (!$probes.Count -or $bad) { Write-Warning 'Missing or incomplete VRAM data. Raw runtime logs are included.' }
$zip="$folder.zip"
Compress-Archive -Path (Join-Path $folder '*') -DestinationPath $zip -Force
Write-Host "Patrick Test 11 results: $zip" -ForegroundColor Green
Get-ChildItem $folder -File | Select-Object Name,Length
