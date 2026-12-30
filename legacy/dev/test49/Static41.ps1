# Match the retired command to the gate with the same time, pair, type and
# index count. Gates.ps1 independently matches the bank draw for stored cases.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$dest=Join-Path $Output 'test49-static-evidence.csv'
$detail=Join-Path $Output 'test49-static-pairs.csv'
foreach ($f in $dest,$detail) { [IO.File]::Delete($f) }
$gfile=Join-Path $Output 'test49-gates.csv'
if (![IO.File]::Exists($gfile)) { return }
$gates=@(Import-Csv -LiteralPath $gfile)
if (!$gates.Count -or $gates[0].Segment -cne 'Session' -or $gates.Count -gt 17) { return }
$windows=[ordered]@{Session=0L}
$inv=[Globalization.CultureInfo]::InvariantCulture
foreach ($g in $gates) {
    if ($g.Segment -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z') { continue }
    # Gates has already checked both the clock and the matching marker.
    $clock=Get-Content -LiteralPath "$Output\$($g.Segment)\capture-clock.txt" -Raw | ConvertFrom-StringData
    $windows[$g.Segment]=([DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)).ToUnixTimeMilliseconds()
}
$bank=Join-Path $Output 'patrick-static41.txt'
$templates=$null; $locators=$null; $conflicts=$null; $resident=$null; $families=$null
if ([IO.File]::Exists($bank) -and [IO.FileInfo]::new($bank).Length -le 256 -and
    [IO.File]::ReadAllText($bank) -cmatch '\ATemplates,Bytes,Locators,Conflicts,ResidentKeys,RecurringFamilies\r?\n(\d{1,4}),(\d{1,8}),(\d{1,7}),(\d{1,7}),(\d{1,7}),(\d{1,7})\r?\n\z') {
    if ([int]$Matches[1] -le 2048 -and [int]$Matches[2] -eq 1536*[int]$Matches[1] -and
        [int]$Matches[4]+[int]$Matches[5] -le [int]$Matches[3]) {
        $templates=[int]$Matches[1]; $locators=[int]$Matches[3]; $conflicts=[int]$Matches[4]
        $resident=[int]$Matches[5]; $families=[int]$Matches[6]
    }
}
$codes=@{Stored=0; Family=1; Locator=2; Extended=3}
$bins=@{}; $pairs=@{}; $indexedWindows=@{}
foreach ($id in $windows.Keys) { $bins[$id]=[int[]]::new(5); $pairs[$id]=@{}; $indexedWindows[$id]=[int[]]::new(18) }
$want=[Collections.Generic.Dictionary[string,int]]::new([StringComparer]::Ordinal)
$raw=Join-Path $Output 'patrick-witness41.txt'
$valid=$gates[0].ReceiptsPaired -ceq 'True' -and $gates[0].Evidence -cin 'Stored skip','Stored audit only','Direct vertex only','No confirmed skip'
if ([IO.File]::Exists($raw)) {
    $valid=$valid -and $gates[0].StaticArm -cin 'Candidate','Control' -and [IO.FileInfo]::new($raw).Length -le 10MB
    if ($valid) {
        $n=0
        $reader=[IO.File]::OpenText($raw)
        try { while ($null -ne ($line=$reader.ReadLine())) {
            $n++
            if ($n -eq 1 -and $line -ceq 'UtcMs,Mesh,Pixel,Kind,Indices') { continue }
            if ($n -eq 1 -or $n -gt 120001 -or $line -cnotmatch '\A([1-9][0-9]{12}),([a-f0-9]{16},[a-f0-9]{16}),(Stored|Locator|Family|Extended),([1-9][0-9]{0,2})\z') { $valid=$false; break }
            $t=[long]$Matches[1]; $key=$Matches[2]; $kind=$codes[$Matches[3]]; $v=[int]$Matches[4]
            if ((!$kind -and $gates[0].StaticArm -cne 'Candidate') -or $v -gt 384 -or ($v%3) -or ($kind -and ($v -ne 384 -or !$templates)) -or
                ($kind -eq 1 -and !$families) -or ($kind -eq 2 -and !$resident)) { $valid=$false; break }
            $label=if ($kind) { 'VertexSkip' } else { 'StoredSkip' }
            $event="$t,$key,$label,$v"
            if (!$want.ContainsKey($event)) { $want.Add($event,0) }
            $want[$event]++
            foreach ($id in $windows.Keys) {
                if ($id -cne 'Session' -and ($t -lt $windows[$id] -or $t -ge $windows[$id]+180000)) { continue }
                if (!$pairs[$id].ContainsKey($key)) { $pairs[$id][$key]=[int[]]::new(5) }
                if ($id -cne 'Session' -and $kind) {
                    $window=[int][math]::Floor(($t-$windows[$id])/10000.0)
                    $indexedWindows[$id][$window]++
                }
                $bins[$id][$kind]++
                $pairs[$id][$key][$kind]++
                if (!$kind) { $bins[$id][4]+=($v/3); $pairs[$id][$key][4]+=($v/3) }
            }
        } } finally { $reader.Dispose() }
        if ($n -le 1 -or $n -ge 120001) { $valid=$false }
        $stream=[IO.File]::OpenRead($raw)
        try { $valid=$valid -and $stream.Seek(-1,[IO.SeekOrigin]::End) -ge 0 -and $stream.ReadByte() -eq 10 }
        finally { $stream.Dispose() }
    }
}
if ($valid -and $want.Count) {
    $reader=[IO.File]::OpenText("$Output\patrick-gates38.txt")
    try { while ($null -ne ($line=$reader.ReadLine())) {
        if ($want.ContainsKey($line)) {
            $want[$line]--
            if (!$want[$line]) { [void]$want.Remove($line) }
            if (!$want.Count) { break }
        }
    } } finally { $reader.Dispose() }
}
$valid=$valid -and !$want.Count
if ($valid -and $bins['Session'][0]) {
    $path=Join-Path $Output 'test49-replay-details.csv'
    $checks=@(if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) {
        Import-Csv -LiteralPath $path | Where-Object Segment -ceq 'Session'
    })
    $valid=$checks.Count -eq 1 -and $checks[0].CompleteLog -ceq 'True' -and
        $checks[0].SessionInvalid -ceq '0' -and $checks[0].UnexpectedSessionRows -ceq '0' -and
        $checks[0].Status -ceq 'Local geometry observed' -and $checks[0].BankMode -ceq 'Active' -and
        $checks[0].BankRows -ceq $gates[0].ResidentRows -and $checks[0].Arm -ceq 'Candidate' -and
        [long]$checks[0].FullCommands -ge $bins['Session'][0]
}
foreach ($g in $gates) {
    $b=$bins[$g.Segment]
    if (!$b -or $b[0] -ne [long]$g.StoredCommandSkips -or $b[4] -ne [long]$g.SampledStoredTriangles -or
        ($b[0] -and $g.StoredSkipObserved -cne 'True') -or $b[1]+$b[2]+$b[3] -gt [long]$g.DirectVertexCommandSkips) { $valid=$false }
}
if ($valid) {
    $data=foreach ($id in $windows.Keys) {
        foreach ($key in $pairs[$id].Keys) {
            $a=$pairs[$id][$key]
            [pscustomobject]@{Segment=$id;Mesh=$key.Split(',')[0];Pixel=$key.Split(',')[1];FullStored=$a[0];StoredTriangleSlots=$a[4]
                Family=$a[1];Locator=$a[2];Extended=$a[3];RoadIdentityVerified=$false}
        }
    }
    if ($data) { $data | Export-Csv -LiteralPath $detail -NoTypeInformation }
}
$results=foreach ($g in $gates) {
    $id=$g.Segment
    $a=$bins[$id]
    if (!$valid) { $a=[int[]]::new(5) }
    $indexed=$a[1]+$a[2]+$a[3]
    $status=if (!$valid) { 'Inconclusive' } elseif ($g.StaticArm -eq 'Control') { 'Control' }
        elseif ($a[0]) { 'Stored mesh bypass confirmed' } elseif ($indexed) { 'Indexed only' } else { 'No sampled replacement' }
    $r=[ordered]@{Segment=$id;StaticArm=$g.StaticArm;Evidence=$status;ReceiptsValid=$valid
        FullStored=$a[0];StoredTriangleSlots=$a[4];IndexedWithLiveAttributes=$indexed;Family=$a[1];Locator=$a[2];Extended=$a[3]
        IndexedByWindow=if ($valid -and $id -cne 'Session') { $indexedWindows[$id] -join ':' } else { $null }
        OtherDirectSamples=if ($valid) { [long]$g.DirectVertexCommandSkips-$indexed } else { $null }
        Templates=$templates;Locators=$locators;Conflicts=$conflicts;ResidentLocators=$resident;RecurringFamilies=$families
        QualifiedKeys=$g.QualifiedKeys;RoadIdentityVerified=$false}
    $bfile=Join-Path $Output "$id\bottleneck-windows.csv"
    $chunks=@(if ($id -ne 'Session' -and [IO.File]::Exists($bfile) -and [IO.FileInfo]::new($bfile).Length -lt 4MB) { Import-Csv -LiteralPath $bfile })
    foreach ($field in 'source41_attempts','source41_risk','source41_table','source41_root','source41_guarded','source41_limit','source41_keys','source41_bytes',
        'object41_locators','object41_learned','object41_conflicts','object41_candidates','object41_admitted','object41_local_ia','object41_sealed_offer','object41_source_matches') {
        $name=$field+'_delta'
        $r[$field]=$null
        if ($chunks.Count -ne 18) { continue }
        $sum=0L; $seen=@{}
        foreach ($c in $chunks) {
            if ($c.Complete -ne 'True' -or $c.StartSecond -notmatch '^(0|[1-9]0|1[0-7]0)$' -or $seen[$c.StartSecond] -or $c.$name -notmatch '^[0-9]{1,15}$') { break }
            $seen[$c.StartSecond]=$true; $sum+=[long]$c.$name
        }
        if ($seen.Count -eq 18) { $r[$field]=$sum }
    }
    if ($id -cne 'Session') {
        Write-Host "Patrick Render    $id    $status"
        if ($valid) {
            Write-Host "  Full stored mesh bypasses (sampled)    $($a[0])    Submitted triangle slots    $($a[4])"
            Write-Host "  Indexed selections with live attributes    $indexed    Other live vertex draws    $($r.OtherDirectSamples)"
        }
        if ($g.Capture -eq 'Diagnostic' -and !$a[0]) {
            Write-Host '  Run 2 twice in total, then 3. New geometry can enter the resident bank on the next launch.' -ForegroundColor Yellow
        }
    }
    [pscustomobject]$r
}
$results | Export-Csv -LiteralPath $dest -NoTypeInformation
