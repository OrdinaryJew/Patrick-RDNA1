[CmdletBinding()]
param(
    [string]$RuntimeRoot='',
    [string]$PresentMonCsv=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick-Test16-PresentMon.csv'),
    [string]$SceneOutput='',
    [string]$GameplayVideo='',
    [string]$ReleaseUserDataRoot,
    [hashtable]$ReportCache
)
$ErrorActionPreference='Stop'
if(-not $RuntimeRoot){
 $RuntimeRoot=(Get-Content -Raw -LiteralPath (Join-Path $env:LOCALAPPDATA 'Patrick\Test16\current-runtime.txt')).Trim()
}
if(-not (Test-Path -LiteralPath (Join-Path $RuntimeRoot 'test16-runtime-build.txt'))){throw 'No Test 16 build report in the selected runtime.'}
$folder = if ($SceneOutput) { $SceneOutput } else {
    & (Join-Path $PSScriptRoot 'Get-Patrick-Test16LogPath.ps1') -RuntimeRoot $RuntimeRoot -ReleaseUserDataRoot $ReleaseUserDataRoot
}
New-Item -ItemType Directory -Force $folder | Out-Null
$logs=Join-Path $RuntimeRoot 'logs'
$logRoot=$folder
if ($SceneOutput -and $ReportCache) {
    # Report.ps1 already took one snapshot of the entire run. Only the
    # derived per-segment summaries will be collected from this folder.
    $logRoot=$ReportCache.Output
} else {
    $ReportCache=$null
    if(Test-Path $logs){Get-ChildItem -LiteralPath $logs -Force | Copy-Item -Destination $folder -Recurse -Force}
    Get-ChildItem -LiteralPath $RuntimeRoot -Filter '*.log' -File | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $folder ('runtime-' + $_.Name))
    }
}
# Keep compatibility warnings visible and separately count potential fatal errors.
# Count timestamped diagnostic lines, not incidental mentions in info messages.
$warningCounts = [ordered]@{DescriptorCapacity=0;InvalidBufferView=0;RayTracingCapability=0;AmbientViewValidation=0;IndirectExecution=0;FrameHitch=0;HostPolicyRefusal=0;OtherWarning=0;Error=0;PanicOrDeviceLoss=0}
if ($ReportCache -and $ReportCache.WarningCounts) {
    $warningCounts = $ReportCache.WarningCounts
} else {
    foreach ($log in (Get-ChildItem -LiteralPath $logRoot -Filter 'larp-*.log' -File)) {
        $plain = (Get-Content -LiteralPath $log.FullName -Raw) -replace '\x1b\[[0-9;]*m',''
        if ($ReportCache) {
            # Probe packets can be split mid-value. Warnings instead need a
            # space at each line break, so keep the two fold rules separate.
            $joined = ($plain -replace '\r?\n(?!\d{4}-\d\d-\d\dT)','') -split '\r?\n'
            # All versioned packets, legacy fallback records and hitch lines
            # consumed below. The full raw log is already in the ZIP source.
            $ReportCache.LogLines[$log.Name] = @($joined) -match 'P\d+[A-Z]\d+\||hitch: frame interval exceeded|card memory summary|the card.s time by what ran|session watch'
            $joined = $null
        }
        $lines = ($plain -replace '\r?\n(?!\d{4}-\d\d-\d\dT)',' ') -split '\r?\n'
        foreach ($line in $lines) {
            if ($line -match '\b(?:panicked at|DXGI_ERROR_DEVICE_(?:REMOVED|HUNG|RESET)|device lost)\b') { $warningCounts.PanicOrDeviceLoss++ }
            if ($line -match '^\d{4}-\d\d-\d\dT\S+\s+ERROR\s') { $warningCounts.Error++; continue }
            if ($line -notmatch '^\d{4}-\d\d-\d\dT\S+\s+WARN\s') { continue }
            # Windows PowerShell wraps native stderr. A folded line can have two spaces.
            $key = switch -Regex ($line -replace '\s+', ' ') {
                'descriptor capacity|host view heap: title slots' { 'DescriptorCapacity'; break }
                'unordered buffer view:|buffer view: not on' { 'InvalidBufferView'; break }
                'host ray tracing:' { 'RayTracingCapability'; break }
                'ambient: required render views' { 'AmbientViewValidation'; break }
                'indirect execution: dropped' { 'IndirectExecution'; break }
                'hitch: frame interval exceeded' { 'FrameHitch'; break }
                'outside the host policy' { 'HostPolicyRefusal'; break }
                default { 'OtherWarning' }
            }
            $warningCounts[$key]++
        }
    }
    if ($ReportCache) { $ReportCache.WarningCounts=$warningCounts }
}
[pscustomobject]$warningCounts | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $folder 'runtime-warning-summary.csv')
foreach($name in @('test16-runtime-build.txt','SOURCE-LEDGER.json','BUILD-ID.txt','VERSION.txt','mesh-mode.txt','capture-clock.txt','active-profile.txt')){
 $p=Join-Path $RuntimeRoot $name
 if(Test-Path $p){Copy-Item $p $folder -Force}
}
if ($SceneOutput) {
    Copy-Item -LiteralPath (Join-Path (Split-Path -Parent $PresentMonCsv) 'capture-clock.txt') -Destination $folder -Force
}
if (!$SceneOutput -and (Test-Path "$folder\capture-clock.txt") -and
    (Select-String -Quiet -Path "$folder\capture-clock.txt" -Pattern '^Automatic=True$')) {
    Copy-Item -LiteralPath (Join-Path $RuntimeRoot 'presentmon-stderr.txt') -Destination $folder -ErrorAction SilentlyContinue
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
 if (!$ReportCache) { Copy-Item -LiteralPath $PresentMonCsv -Destination $folder -Force }
 @(
  "PresentMonCsv=$($csvItem.FullName)"
  "CsvBytes=$($csvItem.Length)"
  "DataRows=$rows"
  "Header=$header"
 ) | Set-Content -LiteralPath $captureReport -Encoding UTF8
 try {
    & (Join-Path $PSScriptRoot 'Measure-Patrick-Test16.ps1') -Csv $PresentMonCsv -Output $folder
 } catch {
    Add-Content -LiteralPath $captureReport -Value "Result=INCOMPLETE: $($_.Exception.Message)"
 }
}
if (!(Test-Path (Join-Path $folder 'frame-summary.csv'))) {
    Write-Warning 'No usable frame summary. Saving available logs and raw data.'
}
if($GameplayVideo) {
 if(Test-Path -LiteralPath $GameplayVideo -PathType Leaf) { Copy-Item -LiteralPath $GameplayVideo -Destination $folder -Force }
 else { Add-Content -LiteralPath $captureReport -Value "GameplayVideo=missing: $GameplayVideo" }
} else { Add-Content -LiteralPath $captureReport -Value 'GameplayVideo=not supplied; upload matching video separately.' }
if (!$ReportCache) {
    $settingsRoot = if ($ReleaseUserDataRoot) { Join-Path $ReleaseUserDataRoot 'data' } else { Join-Path $RuntimeRoot 'data' }
    $settings=Get-ChildItem $settingsRoot -Filter settings.ini -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if($settings){Copy-Item $settings.FullName (Join-Path $folder 'settings.ini') -Force}
}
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
 $passes = [System.Collections.Generic.List[object]]::new()
 $hitches = [System.Collections.Generic.List[object]]::new()
 $timings = @(foreach($log in (Get-ChildItem -LiteralPath $logRoot -Filter 'larp-*.log' -File)) {
    if ($ReportCache) {
        $lines = $ReportCache.LogLines[$log.Name]
    } else {
        $raw = (Get-Content -LiteralPath $log.FullName -Raw) -replace '\x1b\[[0-9;]*m',''
        $lines = ($raw -replace '\r?\n(?!\d{4}-\d\d-\d\dT)','') -split '\r?\n'
    }
    $packets14 = @{'P14V1'=@{};'P14M1'=@{}}
    $layout14 = @{
        'P14V1'=('Ticks,Below512Ticks,AtBudgetTicks,LowMiB,PeakMiB,ProtectTicks,BurstMiB,ChunkOpens,ChunkCloses,DenseRedirects,SharedAdmittedKiB,SharedFailures,Batches1to8,Batches9to12,Batches13Plus,CategoryMiB' -split ',')
        'P14M1'=('SystemCopiesKiB,SystemUploadsKiB,AvailableRamMiB,CommitRoomMiB' -split ',')
    }
    $pager = @{}
    $last13 = $null
    $newFields = 'BudgetBackoffs,CpuSlotBackoffs,GpuSlotBackoffs,RepeatBackoffs,MaxStreak,WaitCalls,WaitUs,ChangedDuringWait,SmallPageDenied,BlockDenied,BlockDeniedKiB,LargestBlockKiB,ChunksUndone,ReclaimRetries,MaxDeficitKiB,DirectSampled,IndirectSampled,MaxDirectBytes,MaxIndirectBoundBytes,Above4MiB,Above6MiB,PlacementChanges,ColdLookupKiB,ObservedLookupKiB,MeshAccountKiB,GrowthQueriesSkipped,SpaceRefusals' -split ','
    $detail = @{}
    $cols = 'TrackedLocalKiB,LocalGapKiB,TrackedExcessKiB,TrackedPcKiB,StreamFreeKiB,TextureValid,MediumFreeMiB,TargetFreeMiB,SmallFreeMiB,LargeFreeMiB,HugeFreeMiB,TrimmedTotalKiB,GeometryValid,LowFillSlackKiB,LongOccupiedKiB,RestingUnitsKiB,OutstandingUploadKiB,SettledTotalKiB,ScratchKiB,MeshSlots,BatchesTotal,DrawsBatchedTotal,ScopedTotal,GlobalTotal,RootSkippedTotal,HostMs' -split ','
    $memory = @{}
    $names = 'NonLocalMiB,NonLocalBudgetMiB,CardWindowKiB,OwnedKiB,UploadedKiB,RetiredTotalKiB,FreshTotalKiB,RecycledTotalKiB,MissedTotalKiB,BumpPlaced,BumpHeaps,BumpRefused,PackSavedTotalKiB,FastTrim' -split ','
    $geometry = @{}
    foreach($line in $lines) {
        if ($line.Contains('hitch: frame interval exceeded')) {
            $utc = ($line.Trim() -split '\s+')[0]
            $offset = $null
            if ($begin) {
                try {
                    $ts = [datetimeoffset]::Parse($utc)
                    if ($ts -ge $begin -and (!$end -or $ts -le $end)) { $offset=[math]::Round(($ts-$begin).TotalSeconds,3) }
                } catch { continue }
            }
            $eventRow = [ordered]@{Log=$log.Name;TimeUTC=$utc;CaptureSecond=$offset}
            foreach ($key in 'dt_ms','present_ms','gpu_wait_ms','prep_ms','thin_wait_ms','frame_wait_ms','pso_wait_ms','residency_ms','copies_ms','copyback_ms','draws') {
                $eventRow[$key] = [regex]::Match($line,('\b'+$key+'=([0-9.]+)')).Groups[1].Value
            }
            $hitches.Add([pscustomobject]$eventRow)
            continue
        }
        if ($line -match '(P14[VM]1)\|') {
            $tag = $Matches[1]
            $cells = (($line -replace '\s','') -split ($tag+'\|'),2)[1] -split '\|'
            $count = $layout14[$tag].Count
            if ($cells.Count -ne ($count+2) -or $cells[-1] -notlike 'END*' -or
                @($cells[0..$count] | Where-Object { $_ -notmatch '^-?\d{1,18}$' }).Count) { $bad++; continue }
            $packets14[$tag][$cells[0]] = $cells
            continue
        }
        if ($line.Contains('P13V1|')) {
            $packet = ($line -replace '\s','') -split 'P13V1\|',2
            $cells = $packet[1] -split '\|'
            if ($cells.Count -ne ($newFields.Count+2) -or $cells[-1] -notlike 'END*' -or
                @($cells[0..$newFields.Count] | Where-Object { $_ -notmatch '^\d+$' }).Count) { $bad++; continue }
            $pager[$cells[0]] = $cells
            continue
        }
        if ($line.Contains('P12V1|')) {
            $packet = ($line -replace '\s','') -split 'P12V1\|',2
            $cells = $packet[1] -split '\|'
            if ($cells.Count -ne ($cols.Count+2) -or $cells[-1] -notlike 'END*' -or
                @($cells[0..$cols.Count] | Where-Object { $_ -notmatch '^\d+$' }).Count) { $bad++; continue }
            $detail[$cells[0]] = $cells
            continue
        }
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
            foreach ($tag in 'P14V1','P14M1') {
                $sample = $packets14[$tag][$parts[0]]
                $k = 1
                foreach ($col in $layout14[$tag]) {
                    $row[$col] = if ($null -ne $sample) { [long]$sample[$k] } else { $null }
                    $k++
                }
            }
            $p13 = $pager[$parts[0]]
            for ($j=0; $j -lt $newFields.Count; $j++) {
                $row[$newFields[$j]] = if ($null -ne $p13) { [long]$p13[$j+1] } else { $null }
            }
            $extra = $detail[$parts[0]]
            for ($j=0; $j -lt $cols.Count; $j++) {
                $row[$cols[$j]] = if ($null -ne $extra) { [long]$extra[$j+1] } else { $null }
            }
            if (!$row.GeometryValid) { foreach ($j in 13..16) { $row[$cols[$j]] = $null } }
            if (!$row.TextureValid) { foreach ($j in 6..10) { $row[$cols[$j]] = $null } }
            $values11 = $memory[$parts[0]]
            for ($j=0; $j -lt $names.Count; $j++) {
                $row[$names[$j]] = if ($null -ne $values11) { [long]$values11[$j+1] } else { $null }
            }
            if (!$row.GeometryValid) { $row.ColdLookupKiB=$null; $row.ObservedLookupKiB=$null }
            $deltaKeys = 'ChunkOpens','ChunkCloses','DenseRedirects','Batches1to8','Batches9to12','Batches13Plus','SharedAdmittedKiB','BudgetBackoffs','CpuSlotBackoffs','GpuSlotBackoffs','RepeatBackoffs','WaitCalls','WaitUs','ChangedDuringWait','SmallPageDenied','BlockDenied','BlockDeniedKiB','ChunksUndone','ReclaimRetries','PlacementChanges','GrowthQueriesSkipped','SpaceRefusals','PoolRefusals','BatchesTotal','DrawsBatchedTotal'
            foreach ($metric in $deltaKeys) {
                $row['Delta'+$metric] = if ($null -ne $last13 -and $null -ne $row[$metric] -and $null -ne $last13[$metric] -and $row[$metric] -ge $last13[$metric]) {
                    [long]$row[$metric] - [long]$last13[$metric]
                } else { $null }
            }
            $row['BatchMean'] = if ($row.DeltaBatchesTotal -gt 0) { [math]::Round($row.DeltaDrawsBatchedTotal/$row.DeltaBatchesTotal,2) } else { $null }
            $row['IntervalMs'] = if ($null -ne $last13 -and $null -ne $last13.HostMs -and $row.HostMs -gt $last13.HostMs) { $row.HostMs-$last13.HostMs } else { $null }
            $last13 = $row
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
        if ($line -notmatch 'card memory summary|the card.s time by what ran|session watch.*retirement queue objects') { continue }
        $values = [ordered]@{Log=$log.Name; TimeUTC=($line -split ' ')[0]}
        $values['CaptureSecond'] = $null
        if ($begin -and $values.TimeUTC -match '^\d{4}-') {
            $at = [datetimeoffset]::Parse($values.TimeUTC)
            if ($at -ge $begin -and (!$end -or $at -le $end)) {
                $values.CaptureSecond = [math]::Round(($at-$begin).TotalSeconds,3)
            }
        }
        # Card timings list the heaviest passes in each report. A missing
        # row is unknown. Between-list subtotals overlap their parent.
        if ($line -match 'per frame over (\d+) frames?.*?longest stretch in ms\): (.+)$') {
            $frameCount = [long]$Matches[1]
            $list = $Matches[2] -split '; '
            foreach ($pass in $list) {
                if ($pass -match '^(.+?) ([\d.]+) \(([\d.]+), ([\d.]+)\)') {
                    $passes.Add([pscustomobject]@{
                        Log=$log.Name;TimeUTC=$values.TimeUTC;CaptureSecond=$values.CaptureSecond
                        Frames=$frameCount;Pass=$Matches[1];MsPerFrame=$Matches[2]
                        StretchesPerFrame=$Matches[3];LongestMs=$Matches[4]
                    })
                }
            }
        }
        $patterns = [ordered]@{
            LocalMiB='card_mb=(\d+)'
            BudgetMiB='budget_mb=(\d+)'
            SamplesAtBudget='at_budget_samples=(\d+)'
            Samples='\bbudget_samples=(\d+)'
            MinHeadroomMiB='min_headroom_mb=(-?\d+)'
            MeshCompactMs='mesh emulation compact ([0-9.]+)'
            BetweenListsMs='between lists ([0-9.]+)'
            WaitCopyMs='behind a wait for the copy queue ([0-9.]+)'
            RetirementObjects='retirement queue objects (\d+)'
            GraphicsFenceBacklog='graphics queue fence backlog (\d+)'
            UnretiredTags='unretired submission tags (\d+)'
            UnpooledMiB='on the card in no pool (\d+)'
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
 if ($passes.Count) { $passes | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $folder 'gpu-passes.csv') }
 if ($hitches.Count) { $hitches | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $folder 'hitches.csv') }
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
            TrackedMeshAtWorstKiB=$peak.MeshAccountKiB
            GapAtWorstKiB=$peak.LocalGapKiB
            LongOccupiedAtWorstKiB=$peak.LongOccupiedKiB
            MeshScratchKiB=$peak.ScratchKiB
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
$windows = Join-Path $folder 'frame-windows.csv'
if (Test-Path $windows) {
    $combined = foreach ($w in (Import-Csv $windows)) {
        $startSec = [int]$w.StartSecond
        if ($w.PSObject.Properties['TraceOffsetMs']) { $startSec += [double]$w.TraceOffsetMs / 1000.0 }
        $hits = @($probes | Where-Object { $null -ne $_.CaptureSecond -and $_.CaptureSecond -ge $startSec -and $_.CaptureSecond -lt ($startSec+10) })
        $worst = $hits | Sort-Object HeadroomMiB | Select-Object -First 1
        $stalls = @($hitches | Where-Object { $null -ne $_.CaptureSecond -and $_.CaptureSecond -ge $startSec -and $_.CaptureSecond -lt ($startSec+10) })
        $w | Add-Member NoteProperty LoggedHitches $stalls.Count
        $w | Add-Member NoteProperty ProbeCount $hits.Count
        $peakLocal = $null
        if ($hits.Count) {
            $peakLocal = ($hits | Measure-Object -Property LocalMiB -Maximum).Maximum
        } else {
            $worst = [pscustomobject]@{HeadroomMiB=$null;GeometryMiB=$null;StreamedMiB=$null}
        }
        $valid13 = @($hits | Where-Object { $null -ne $_.DeltaWaitUs -and $null -ne $_.IntervalMs -and ($_.CaptureSecond*1000) -ge $_.IntervalMs })
        $w | Add-Member NoteProperty RetryIntervals $valid13.Count
        foreach ($key in 'DeltaPoolRefusals','DeltaSpaceRefusals','DeltaSmallPageDenied','DeltaBlockDenied','DeltaWaitCalls','DeltaWaitUs','DeltaChangedDuringWait','DeltaChunksUndone','DeltaGrowthQueriesSkipped','DeltaPlacementChanges') {
            $sum = if ($valid13.Count) { ($valid13 | Measure-Object -Property $key -Sum).Sum } else { $null }
            $w | Add-Member NoteProperty $key $sum
        }
        $w | Add-Member NoteProperty MinHeadroomMiB $worst.HeadroomMiB
        $w | Add-Member NoteProperty MaxLocalMiB $peakLocal
        $w | Add-Member NoteProperty GeometryAtWorstMiB $worst.GeometryMiB
        $w | Add-Member NoteProperty StreamedAtWorstMiB $worst.StreamedMiB
        $w
    }
    $sections = foreach ($section in 'Indoor','FreeRoam','Demanding') {
        $rows = @($combined | Where-Object { $_.Interval -eq $section -and $_.Complete -eq 'True' })
        if (!$rows.Count) { continue }
        $goal = 20
        $fps = @($rows | ForEach-Object { [double]::Parse($_.FPS, [Globalization.CultureInfo]::InvariantCulture) })
        $withVram = @($rows | Where-Object { $_.ProbeCount -gt 0 })
        $low = if ($withVram.Count) { ($withVram | Measure-Object MinHeadroomMiB -Minimum).Minimum } else { $null }
        [pscustomobject]@{
            LabelSource=$rows[0].LabelSource
            PlannedSection=$section
            FloorFPS=$goal
            FullWindows=$rows.Count
            WindowsAtFloor=@($fps | Where-Object { $_ -ge $goal }).Count
            WorstWindowFPS=($fps | Measure-Object -Minimum).Minimum
            WindowsWithMemory=$withVram.Count
            WindowsAtBudget=@($withVram | Where-Object { $_.MinHeadroomMiB -le 0 }).Count
            MinHeadroomMiB=$low
        }
    }
    if ($sections) { $sections | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $folder 'route-summary.csv') }
    $combined | Export-Csv -NoTypeInformation -Encoding UTF8 -LiteralPath (Join-Path $folder 'performance-windows.csv')
}
if ($SceneOutput) {
    $summaryFile = Join-Path $folder 'scene-summary.csv'
    if (Test-Path $summaryFile) {
        $score = Import-Csv $summaryFile
        # Count complete telemetry intervals only, excluding the first
        # report if it includes time before this capture.
        $inside = @($probes | Where-Object {
            $null -ne $_.CaptureSecond -and $_.Ticks -gt 0 -and $_.IntervalMs -gt 0 -and
            $_.CaptureSecond*1000 -ge $_.IntervalMs
        })
        $ticks = if ($inside.Count) { ($inside | Measure-Object Ticks -Sum).Sum } else { 0 }
        $score | Add-Member NoteProperty Profile ((Get-Content (Join-Path $folder 'active-profile.txt') | Where-Object { $_ -match '^Tuning=' }) -replace '^Tuning=','')
        $score | Add-Member NoteProperty MemorySamples $ticks
        $score | Add-Member NoteProperty MinHeadroomMiB $(if ($ticks) { ($inside | Measure-Object LowMiB -Minimum).Minimum })
        $score | Add-Member NoteProperty PeakLocalMiB $(if ($ticks) { ($inside | Measure-Object PeakMiB -Maximum).Maximum })
        $score | Add-Member NoteProperty AtBudgetPct $(if ($ticks) { [math]::Round(100*($inside | Measure-Object AtBudgetTicks -Sum).Sum/$ticks,2) })
        $score | Add-Member NoteProperty Below512Pct $(if ($ticks) { [math]::Round(100*($inside | Measure-Object Below512Ticks -Sum).Sum/$ticks,2) })
        $score | Add-Member NoteProperty SampledSeconds $(if ($ticks) { [math]::Round(($inside | Measure-Object IntervalMs -Sum).Sum/1000,2) })
        $score | Add-Member NoteProperty PressureCoverage $(if (!$ticks) { 'No intervals' } elseif ($score.SampledSeconds -lt 0.9*[double]$score.ObservedSec) { 'Partial' } else { 'At least 90%' })
        $score | Export-Csv -NoTypeInformation -Encoding UTF8 $summaryFile
    }
    return
}
# Scope to valid telemetry from this invocation. Include short runs and crashes.
try {
    $sampled = @($probes | Where-Object {
        $null -ne $_.CaptureSecond -and $_.Ticks -gt 0 -and $_.IntervalMs -gt 0 -and
        $_.CaptureSecond*1000 -ge $_.IntervalMs
    })
    if ($sampled.Count) {
        $count = ($sampled | Measure-Object Ticks -Sum).Sum
        $under = ($sampled | Measure-Object Below512Ticks -Sum).Sum
        $over = ($sampled | Measure-Object AtBudgetTicks -Sum).Sum
        $seconds = [math]::Round(($sampled | Measure-Object IntervalMs -Sum).Sum / 1000,1)
        $low = ($sampled | Measure-Object LowMiB -Minimum).Minimum
        $report = [pscustomobject]@{
            SampledSeconds=$seconds
            SampledFrames=$count
            WorstHeadroomMiB=$low
            PeakLocalMiB=($sampled | Measure-Object PeakMiB -Maximum).Maximum
            Below512Pct=[math]::Round(100*$under/$count,2)
            AtBudgetPct=[math]::Round(100*$over/$count,2)
            SharedAdmittedMiB=[math]::Round(($sampled | Measure-Object SharedAdmittedKiB -Maximum).Maximum / 1024,1)
            MinPoolBudgetMiB=($sampled | Measure-Object PoolBudgetMiB -Minimum).Minimum
            MaxGeometryMiB=($sampled | Measure-Object GeometryMiB -Maximum).Maximum
            MaxStreamedMiB=($sampled | Measure-Object StreamedMiB -Maximum).Maximum
            MaxAliasPoolMiB=($sampled | Measure-Object AliasPoolMiB -Maximum).Maximum
            Scope='Sampled intervals only, including menus and loading'
        }
        $report | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $folder 'session-memory.csv')
        Write-Host "VRAM over $seconds sampled seconds. Worst headroom $low MiB. At or over budget on $($report.AtBudgetPct)% of sampled frames."
    } else { Write-Warning 'No complete sampled memory intervals for this run.' }
} catch { Write-Warning "Could not summarize memory. Keeping raw logs. $_" }
$zip="$folder.zip"
Compress-Archive -Path (Join-Path $folder '*') -DestinationPath $zip
Write-Host "Patrick log saved to $zip" -ForegroundColor Green
Get-ChildItem $folder -File | Select-Object Name,Length
