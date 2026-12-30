# Independent populations. Only Static41 reconciles retired stored commands
# against the gate and bank. Depth, elapsed time and input matches are samples.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$summary=Join-Path $Output 'test62-outcomes.csv'
$drawFile=Join-Path $Output 'test62-visibility.csv'
$historyFile=Join-Path $Output 'test62-lineage.csv'
foreach ($path in $summary,$drawFile,$historyFile) { [IO.File]::Delete($path) }
function Read-Summary42([string]$Name) {
    $path=Join-Path $Output $Name
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 1MB) { Import-Csv -LiteralPath $path }
}
$gates=@(Read-Summary42 'test62-gates.csv')
if (!$gates.Count -or $gates.Count -gt 17 -or $gates[0].Segment -cne 'Session') { return }
$verified=@(Read-Summary42 'test62-static-evidence.csv')
$windows=[ordered]@{Session=0L}
$inv=[Globalization.CultureInfo]::InvariantCulture
foreach ($g in $gates) {
    # Gates.ps1 admitted this segment after verifying the exact start marker,
    # 180-second clock and completed manual capture. Never use folder mtime.
    $id=$g.Segment
    if ($id -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or $windows.Contains($id)) { continue }
    try {
        $clock=Get-Content -LiteralPath "$Output\$id\capture-clock.txt" -Raw | ConvertFrom-StringData
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        if (([DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)-$start).Ticks -eq [TimeSpan]::FromSeconds(180).Ticks) {
            $windows[$id]=$start.ToUnixTimeMilliseconds()
        }
    } catch { continue }
}

# The atlas is an inventory at launch, not a quantity transferred per capture.
$atlas=Join-Path $Output 'patrick-pages42.txt'
$views=$null; $allocated=$null
if ([IO.File]::Exists($atlas) -and [IO.FileInfo]::new($atlas).Length -le 128 -and
    [IO.File]::ReadAllText($atlas) -cmatch '\AViews,AllocatedBytes\r?\n([0-9]{1,5}),([0-9]{1,8})\r?\n\z') {
    $v=[int]$Matches[1]; $b=[int]$Matches[2]
    if ($v -le 32768 -and $b -le 12MB -and !($b%256) -and $b -ge $v*256 -and $b -le $v*16384) {
        $views=$v; $allocated=$b
    }
}
$draws=@{}; $history=@{}; $totals=@{}
foreach ($id in $windows.Keys) {
    $draws[$id]=@{}; $history[$id]=@{}; $totals[$id]=[long[]]::new(7)
}
$offers='Survey','PriorLaunch','SameSession','ControlOpportunity'
$headers=@{
    visibility='UtcMs,Epoch,Pass,Mesh,Pixel,Offer,Result,Stamp,Indices,PassedSamples,DrawTicks,Frequency'
    lineage='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Mode,CpuViews,GpuViews,RootViews,OtherTables,MissingViews,OtherRisk,PriorLaunch,EarlierEpoch,SameShape,SameAttributes,SamePositions,Conflicted,Stored'
}
$status=@{}
$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($kind in 'visibility','lineage') {
    $path=Join-Path $Output "patrick-${kind}42.txt"
    $status[$kind]='Missing'
    if (![IO.File]::Exists($path)) { continue }
    $status[$kind]='Invalid'
    $size=[IO.FileInfo]::new($path).Length
    if (!$size -or $size -gt 16MB) { continue }
    $reader=[IO.File]::OpenText($path)
    try {
        if ($reader.ReadLine() -cne $headers[$kind]) { continue }
        $valid=$true; $rows=0
        while ($null -ne ($line=$reader.ReadLine())) {
            ++$rows
            if ($line.Length -gt 320 -or $line -cnotmatch '\A[1-9][0-9]{12},[0-9]{1,20},(?:[0-9a-f]{16},){3}') { $valid=$false; break }
            $fields=$line.Split(',')
            $utc=[long]$fields[0]
            if ($kind -ceq 'visibility') {
                if ($rows -gt 16384 -or $fields.Count -ne 12 -or $fields[5] -cnotmatch '\A[0-3]\z' -or
                    $fields[6] -cnotin 'Live','Empty','Stored','Late','Attributes','Invalid' -or
                    $fields[7] -cnotmatch '\A[0-9a-f]{16}\z' -or $line -cnotmatch ',[0-9]{1,10},[0-9]{1,13},[0-9]{1,18},[0-9]{1,18}\z') { $valid=$false; break }
                $offer=$offers[[int]$fields[5]]; $route=$fields[6]
                $n=[long]$fields[8]; $passed=[long]$fields[9]; $ticks=[long]$fields[10]; $hz=[long]$fields[11]
                if ($n -gt [uint32]::MaxValue -or ($route -eq 'Empty' -and $n) -or
                    ($route -notin 'Empty','Invalid' -and (!$n -or $n%3)) -or
                    ($route -in 'Stored','Late','Attributes' -and $n -gt 384)) { $valid=$false; break }
                $key="$offer/$route"
                foreach ($id in $windows.Keys) {
                    if ($id -cne 'Session' -and ($utc -lt $windows[$id] -or $utc -ge $windows[$id]+180000)) { continue }
                    if (!$draws[$id].ContainsKey($key)) {
                        $draws[$id][$key]=@{Offer=$offer;Result=$route;Rows=0;Indices=0L;Passed=0L;Depth=0;Timed=0;Both=0;Ms=0.0}
                    }
                    $d=$draws[$id][$key]; $s=$totals[$id]
                    $d.Rows++; $s[0]++
                    $d.Indices+=$n; $d.Passed+=$passed
                    if ($passed) { $d.Depth++; $s[1]++ }
                    if ($ticks -and $hz) {
                        $d.Timed++; $s[2]++; $d.Ms+=1000.0*$ticks/$hz
                        if ($passed) { $d.Both++; $s[3]++ }
                    }
                    if ($route -ceq 'Stored') {
                        $s[4]++
                        if ($passed) { $s[5]++ }
                        if ($passed -and $ticks -and $hz) { $s[6]++ }
                    }
                }
            } else {
                if ($rows -gt 65536 -or $fields.Count -ne 20 -or $line -cnotmatch ',[0-9]{1,4},(?:All|Slot|Cpu|Root),(?:[0-9]{1,4},){5}(?:[01],){7}[01]\z') {
                    $valid=$false; break
                }
                $mode=$fields[6]; $cpu=[int]$fields[7]; $gpu=[int]$fields[8]; $missing=[int]$fields[11]
                $prior=[int]$fields[13]; $same=[int]$fields[14]; $shape=[int]$fields[15]
                $attr=[int]$fields[16]; $pos=[int]$fields[17]; $conflict=[int]$fields[18]
                if (!$seen.Add($fields[2]+'/'+$mode) -or $prior+$same -gt 1 -or $shape -gt $prior+$same -or
                    $attr -gt $shape -or $pos -gt $shape -or $cpu+$gpu+$missing -gt 32 -or
                    ($mode -in 'All','Slot' -and ($missing -or !($cpu+$gpu))) -or
                    ($mode -eq 'All' -and [int]$fields[10]) -or ($mode -eq 'Root' -and ![int]$fields[9]) -or
                    ($mode -eq 'Cpu' -and !$cpu)) { $valid=$false; break }
                # A single input may emit four modes. Keep each denominator independent.
                foreach ($id in $windows.Keys) {
                    if ($id -cne 'Session' -and ($utc -lt $windows[$id] -or $utc -ge $windows[$id]+180000)) { continue }
                    if (!$history[$id].ContainsKey($mode)) { $history[$id][$mode]=[long[]]::new(14) }
                    $a=$history[$id][$mode]
                    $a[0]++; $a[1]+=$prior; $a[2]+=$same; $a[3]+=$shape; $a[4]+=$attr; $a[5]+=$pos
                    $a[6]+=$conflict; $a[7]+=[int]$fields[19]; $a[8]+=[int]$fields[12]
                    if ($missing) { $a[9]++ }
                    if ($attr -and $pos -and !$conflict) { $a[10]+=$prior; $a[11]+=$same }
                    if ($attr -and !$pos -and !$conflict) { $a[12]++ }
                    if ($gpu) { $a[13]++ }
                }
            }
        }
        if ($valid) {
            $stream=$reader.BaseStream
            [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
            if ($stream.ReadByte() -eq 10) { $status[$kind]=if ($rows) { 'Sampled' } else { 'Empty' } }
        }
    } finally { $reader.Dispose() }
}
if ($status.visibility -eq 'Sampled') {
    $rows=foreach ($id in $windows.Keys) {
        foreach ($key in ($draws[$id].Keys | Sort-Object)) {
            $d=$draws[$id][$key]
            [pscustomobject]@{Segment=$id;Offer=$d.Offer;Result=$d.Result;Observations=$d.Rows;IndexSlots=$d.Indices
                WithPassedSamples=$d.Depth;PassedSamples=$d.Passed;Timed=$d.Timed;TimedWithPassedSamples=$d.Both
                MeanDrawMs=if ($d.Timed) { ($d.Ms/$d.Timed).ToString('0.######',$inv) } else { $null }
                Scope='Sampled indirect draw only. Late retains expansion. Passed samples are not unique pixels. No saved time inferred.'}
        }
    }
    $rows | Export-Csv -LiteralPath $drawFile -NoTypeInformation
}
if ($status.lineage -eq 'Sampled') {
    $rows=foreach ($id in $windows.Keys) {
        foreach ($mode in ($history[$id].Keys | Sort-Object)) {
            $a=$history[$id][$mode]
            [pscustomobject]@{Segment=$id;Mode=$mode;Observations=$a[0];PriorLaunch=$a[1];EarlierEpochThisLaunch=$a[2]
                NoEarlierComparison=$a[0]-$a[1]-$a[2];SameShape=$a[3];SameAttributes=$a[4];SamePositions=$a[5]
                Conflicted=$a[6];DigestPersisted=$a[7];OtherRisk=$a[8];MissingViews=$a[9];WithGpuViews=$a[13]
                PriorAllOutputsMatched=$a[10];SessionAllOutputsMatched=$a[11];AttributesMatchPositionsChanged=$a[12]
                Scope='Overlapping predictions per mode. A digest match is not a rendered command.'}
        }
    }
    $rows | Export-Csv -LiteralPath $historyFile -NoTypeInformation
}
# Counters are CPU decisions. A would-offer includes real offers. An indexed
# page belongs to the indirect population. Count bytes, not unique disk space.
$counters='page42_attempt','page42_bound','page42_bytes','replay42_promoted','replay42_next_launch',
    'replay42_conflict','replay42_would_offer','replay42_session_offer','replay42_prior_offer',
    'replay42_focus','replay42_page_indexed','replay42_page_indirect'
$rows=foreach ($id in $windows.Keys) {
    $g=@($gates | Where-Object Segment -ceq $id)
    if ($g.Count -ne 1) { continue }
    $g=$g[0]
    $proof=@($verified | Where-Object Segment -ceq $id)
    $recorded=$proof.Count -eq 1 -and $proof[0].ReceiptsValid -ceq 'True' -and
        $proof[0].StaticArm -ceq $g.StaticArm -and $proof[0].FullStored -cmatch '\A[0-9]{1,6}\z'
    $available=$status.visibility -in 'Sampled','Empty'
    $t=$totals[$id]
    $r=[ordered]@{Segment=$id;Capture=$g.Capture;StoredArm=$g.StaticArm
        CommandEvidence=if ($recorded) { $proof[0].Evidence } else { 'Inconclusive' }
        SampledFullStoredCommands=if ($recorded) { $proof[0].FullStored } else { $null }
        SessionPageViews=$views;SessionPageAllocatedBytes=$allocated;VisibilityFile=$status.visibility;LineageFile=$status.lineage
        Queries=if ($available) { $t[0] };QueriesWithPassedSamples=if ($available) { $t[1] } else { $null }
        TimedQueries=if ($available) { $t[2] };TimedWithPassedSamples=if ($available) { $t[3] } else { $null }
        StoredQueries=if ($available) { $t[4] };StoredWithPassedSamples=if ($available) { $t[5] } else { $null }
        StoredTimedWithPassedSamples=if ($available) { $t[6] } else { $null } }
    $file=Join-Path $Output "$id\bottleneck-windows.csv"
    $chunks=@(if ($id -cne 'Session' -and [IO.File]::Exists($file) -and [IO.FileInfo]::new($file).Length -le 4MB) {
        Import-Csv -LiteralPath $file
    })
    foreach ($field in $counters) {
        $r[$field]=$null
        if ($chunks.Count -ne 18) { continue }
        $name=$field+'_delta'; $sum=0L; $used=@{}
        foreach ($chunk in $chunks) {
            if ($chunk.Complete -cne 'True' -or $chunk.StartSecond -cnotmatch '\A(0|[1-9]0|1[0-7]0)\z' -or
                $used[$chunk.StartSecond] -or $chunk.$name -cnotmatch '\A[0-9]{1,15}\z') { break }
            $used[$chunk.StartSecond]=$true
            $sum+=[long]$chunk.$name
        }
        if ($used.Count -eq 18) { $r[$field]=$sum }
    }
    if ($id -cne 'Session' -and $null -ne $r.replay42_prior_offer -and $null -ne $r.replay42_session_offer -and
        $null -ne $r.replay42_would_offer) {
        Write-Host "  Stored opportunities    $($r.replay42_would_offer)    Offered from earlier launches    $($r.replay42_prior_offer)    Offered from this drive    $($r.replay42_session_offer)"
        if ($available) { Write-Host "  Stored draw queries    $($t[4])    Passed depth/stencil    $($t[5])    Passed and timed    $($t[6])" }
    }
    [pscustomobject]$r
}
$rows | Export-Csv -LiteralPath $summary -NoTypeInformation
