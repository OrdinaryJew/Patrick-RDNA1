# The native side samples original mesh root streams BEFORE mesh output is
# produced. These are session observations of views, never counts of objects.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test24-objects.csv'
$sourceDest=Join-Path $Output 'test24-sources.csv'
foreach ($file in $dest,$sourceDest) {
    if ([IO.File]::Exists($file)) { Remove-Item -LiteralPath $file -Force }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '24' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -eq 'Clean') { return }
$layout=@{}
$catalog="$Output\patrick-catalog24.csv"
if ([IO.File]::Exists($catalog) -and [IO.FileInfo]::new($catalog).Length -le 8MB) {
    foreach ($line in [IO.File]::ReadLines($catalog)) {
        if ($line -cmatch '^([a-f0-9]{16}),([a-f0-9]{16}),(?:\d+,){6}(Ready|Partial|Blocked),') {
            $key=$Matches[1]+'-'+$Matches[2]
            $layout[$key]=if ($layout.ContainsKey($key)) { 'Ambiguous' } else { $Matches[3] }
        }
    }
}
$timing=@{}
$ranked="$Output\test24-static.csv"
if ([IO.File]::Exists($ranked) -and [IO.FileInfo]::new($ranked).Length -le 1MB) {
    foreach ($r in (Import-Csv -LiteralPath $ranked)) {
        if ($r.TimingSegment -notmatch '^Manual\d+-\d+$' -or $r.ManualPairComputeMs -notmatch '^\d{1,6}(\.\d{1,12})?$') { continue }
        $key=$r.Mesh+'-'+$r.Pixel
        $timing[$key]=if (!$timing.ContainsKey($key)) { [double]$r.ManualPairComputeMs }
    }
}
# Process the original report independently. A command with only table
# inputs can generate the new evidence file with no root observations.
function Export-RootObservations24 {
$path="$Output\patrick-objects23.txt"
if (![IO.File]::Exists($path)) { return }
if ([IO.FileInfo]::new($path).Length -gt 12MB) { return }
$fields='Seen','Sized','Full','Sampled','Blocked','Piece','Arguments','ZeroGroups','Descriptors','Compared',
    'SameFull','SameSample','Changed','ChangedArguments','ChangedDescriptors','ChangedConstants','ObservedTogether'
$header='Mesh,Pixel,Slot,Indirect,First,Last,'+($fields -join ',')+',Token,Bytes,Dropped'
$groups=@{}
$bad=0; $total=0; $lost=0L
foreach ($line in [IO.File]::ReadLines($path)) {
    $total++
    if ($total -eq 1) { if ($line -cne $header) { return }; continue }
    if ($total -gt 32769) { $bad++; break }
    if ($line.Length -gt 384 -or $line -cnotmatch '^[a-f0-9]{16},[a-f0-9]{16},\d{1,3},[01],\d{1,15},\d{1,15},(?:\d{1,9},){17}[a-f0-9]{16},\d{1,15},\d{1,15}$') {
        $bad++; continue
    }
    $f=$line.Split(',')
    $n=[long[]]$f[6..22]
    if ([int]$f[2] -gt 255 -or [long]$f[4] -gt [long]$f[5] -or !$n[0] -or
        $n[1] -gt $n[0] -or $n[2] -gt $n[1] -or $n[2]+$n[3]+$n[4] -gt $n[0] -or
        $n[5] -gt ($n[2]+$n[3]) -or $n[6] -gt $n[0] -or $n[7] -gt $n[6] -or $n[8] -gt $n[0] -or
        $n[9] -gt ($n[2]+$n[3]) -or $n[10]+$n[11]+$n[12] -ne $n[9] -or
        $n[10] -gt $n[2] -or $n[11] -gt $n[3] -or $n[13] -gt $n[9] -or $n[14] -gt $n[9] -or
        $n[15] -gt $n[9] -or $n[16] -gt $n[10] -or $n[16] -gt $n[6] -or $n[16] -gt $n[8]) {
        $bad++; continue
    }
    $lost=[math]::Max($lost,[long]$f[25])
    $key=$f[0]+'-'+$f[1]+'-'+$f[2]+'-'+$f[3]
    if (!$groups.ContainsKey($key)) {
        $groups[$key]=@{Mesh=$f[0];Pixel=$f[1];Slot=$f[2];Indirect=$f[3];N=[long[]]::new(17)
            First=[long]$f[4];Last=[long]$f[5];Best=0;Token='';Size=$null}
    }
    $g=$groups[$key]
    $g.First=[math]::Min($g.First,[long]$f[4]); $g.Last=[math]::Max($g.Last,[long]$f[5])
    for ($i=0; $i -lt 17; $i++) { $g.N[$i]+=$n[$i] }
    # Native supplies one representative token per interval. Never join
    # these run-specific tokens across sessions, even at the same address.
    $strength=if ($n[16]) { 3 } elseif ($n[10]) { 2 } elseif ($n[11]) { 1 } else { 0 }
    if ($strength -gt $g.Best -and $f[23] -ne '0000000000000000') {
        $g.Best=$strength; $g.Token=$f[23]; $g.Size=if ([long]$f[24]) { [long]$f[24] }
    }
}
if (!$groups.Count) { return }

$result=foreach ($g in $groups.Values) {
    $n=$g.N
    $key=$g.Mesh+'-'+$g.Pixel
    $row=[ordered]@{
        Scope='Session root samples'; Mesh=$g.Mesh; Pixel=$g.Pixel; Slot=$g.Slot; Indirect=($g.Indirect -eq '1')
        Layout=$layout[$key]; ManualPairComputeMs=$timing[$key]
        FirstEpoch=$g.First; LastEpoch=$g.Last
        Status=if ($n[12]) { 'Observed content changes' }
            elseif ($n[16]) { 'Full view and sampled bindings repeated' }
            elseif ($n[10]) { 'Full view repeated' }
            elseif ($n[11]) { 'Partial match only' }
            elseif (!$n[2] -and !$n[3]) { 'CPU content unavailable' }
            else { 'No comparable return' }
        AuthorizesReplay=$false
        RepresentativeToken=$g.Token; DeclaredBytes=$g.Size
        RejectedRows=$bad; DroppedSamples=$lost; AtRowLimit=($total -ge 32769)
    }
    for ($i=0; $i -lt 17; $i++) { $row[$fields[$i]]=$n[$i] }
    [pscustomobject]$row
}
$result | Sort-Object ObservedTogether,SameFull,ManualPairComputeMs,SameSample,Seen -Descending |
    Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
}

Export-RootObservations24

$sourcePath=Join-Path $Output 'patrick-sources24.txt'
if (![IO.File]::Exists($sourcePath) -or [IO.FileInfo]::new($sourcePath).Length -gt 32MB) { return }

# Keep only one-second buckets wholly inside a marker's +/-1 second
# window. Events that overlap do not get attributed to either scene.
$markers=@{}
$events=Join-Path $Output 'events.csv'
if ([IO.File]::Exists($events) -and [IO.FileInfo]::new($events).Length -le 512KB) {
    foreach ($evt in (Import-Csv -LiteralPath $events)) {
        if ($evt.Event -cnotin 'Road','Guardrail','Reference' -or $evt.UTC -notmatch '(Z|[+-]\d\d:\d\d)$') { continue }
        $at=[DateTimeOffset]::MinValue
        if (![DateTimeOffset]::TryParse($evt.UTC,[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$at)) { continue }
        $ms=$at.ToUnixTimeMilliseconds()
        $sec=$at.ToUnixTimeSeconds()
        foreach ($bucket in ($sec-1),$sec) {
            if ($bucket*1000 -lt $ms-1000 -or ($bucket+1)*1000 -gt $ms+1000) { continue }
            $name=$evt.Event
            if ($markers.ContainsKey($bucket) -and $markers[$bucket] -ne $name) { $name='Conflict' }
            $markers[$bucket]=$name
        }
    }
}

$metrics='Seen','Full','Partial','Unavailable','Compared','SameFull','SamePartial','Changed','RelocatedFull',
    'StableWithBindingChange','SameArguments','ChangedArguments','UnknownArguments','DynamicOrWindowed'
$header='Mesh,Pixel,Source,Slot,TableDword,Indirect,Second,Segment,'+($metrics -join ',')+',Version,BestOwner,BestBytes,Dropped,Resets'
$pattern='\A[a-f0-9]{16},[a-f0-9]{16},(Root|Table|Dispatch),\d{1,3},\d{1,10},[01],\d{1,12},\d{1,20},(?:\d{1,10},){15}[a-f0-9]{16},\d{1,20},\d{1,15},\d{1,15}\z'
$bad=0; $total=0; $lost=0L; $resets=0L
$sites=@{}
foreach ($line in [IO.File]::ReadLines($sourcePath)) {
    $total++
    if ($total -eq 1) { if ($line -cne $header) { return }; continue }
    if ($total -gt 65537) { $bad++; break }
    if ($line.Length -gt 450 -or $line -cnotmatch $pattern) { $bad++; continue }
    $f=$line.Split(',')
    $n=[long[]]$f[8..21]
    $size=[uint64]0
    if (![uint64]::TryParse($f[24],[ref]$size) -or [int]$f[3] -gt 255 -or [long]$f[4] -gt [uint32]::MaxValue -or
        ($f[2] -ne 'Table' -and [long]$f[4]) -or ($f[2] -eq 'Dispatch' -and ($f[5] -ne '1' -or [int]$f[3])) -or
        !$n[0] -or $n[1]+$n[2]+$n[3] -ne $n[0] -or $n[4] -gt $n[1]+$n[2] -or $n[5]+$n[6]+$n[7] -ne $n[4] -or
        $n[5] -gt $n[1] -or $n[6] -gt $n[2] -or $n[8] -gt $n[1] -or $n[9] -gt $n[5] -or
        $n[10]+$n[11] -gt $n[4] -or $n[12] -gt $n[0] -or $n[13] -gt $n[0]) { $bad++; continue }
    $key=$f[0..5] -join ','
    if (!$sites.ContainsKey($key)) {
        if ($sites.Count -ge 8192) { $bad++; continue }
        $sites[$key]=@{Mesh=$f[0];Pixel=$f[1];Source=$f[2];Slot=$f[3];Offset=$f[4];Indirect=($f[5] -eq '1')
            N=[long[]]::new(14); Road=0L;Guardrail=0L;Reference=0L;Conflict=0L
            RoadFull=0L;GuardrailFull=0L;ReferenceFull=0L;ConflictFull=0L;Strength=0;Owner='';Size=$null;Version=$null}
    }
    $g=$sites[$key]
    $lost=[Math]::Max($lost,[long]$f[25]); $resets=[Math]::Max($resets,[long]$f[26])
    for ($i=0; $i -lt 14; $i++) { $g.N[$i]+=$n[$i] }
    $marker=$markers[[long]$f[6]]
    if ($marker) {
        $g[$marker]+=$n[0]
        $g[$marker+'Full']+=$n[5]
    }
    $strength=if ($n[9]) { 3 } elseif ($n[5]) { 2 } elseif ($n[6]) { 1 } else { 0 }
    if ($strength -gt $g.Strength -and $f[23] -ne '0000000000000000') {
        $g.Strength=$strength; $g.Owner=$f[23]; $g.Version=$f[22]; $g.Size=if ($size) { $size }
    }
}
if (!$sites.Count) { return }

$result=foreach ($g in $sites.Values) {
    $key=$g.Mesh+'-'+$g.Pixel
    $a=$g.N
    $row=[ordered]@{
        Scope='Session input samples'; Mesh=$g.Mesh; Pixel=$g.Pixel; Source=$g.Source
        Slot=$g.Slot; TableDword=$g.Offset; Indirect=$g.Indirect; Layout=$layout[$key]
        ManualPairComputeMs=$timing[$key]
        Status=if ($g.Source -eq 'Dispatch') { 'Dispatch X only' }
            elseif ($a[7]) { 'Changed ranges observed' }
            elseif ($a[9]) { 'Full range repeated across binding changes' }
            elseif ($a[5]) { 'Full range repeated' }
            elseif ($a[8]) { 'Full contents observed at another range' }
            elseif ($a[6]) { 'Partial match only' }
            elseif (!$a[1] -and !$a[2]) { 'Unresolved or unreadable' }
            else { 'No comparable return' }
        RoadSeen=$g.Road; GuardrailSeen=$g.Guardrail; ReferenceSeen=$g.Reference; ConflictingViews=$g.Conflict
        RoadSameFull=$g.RoadFull; GuardrailSameFull=$g.GuardrailFull; ReferenceSameFull=$g.ReferenceFull
        RepresentativeToken=$g.Owner; ObservedVersion=$g.Version; DeclaredBytes=$g.Size
        AuthorizesReplay=$false; RejectedRows=$bad; DroppedSamples=$lost; HistoryResets=$resets; AtRowLimit=($total -ge 65537)
    }
    for ($i=0; $i -lt 14; $i++) { $row[$metrics[$i]]=$a[$i] }
    [pscustomobject]$row
}
$result | Sort-Object @{Expression={ $_.Source -eq 'Dispatch' };Descending=$false},
    @{Expression='StableWithBindingChange';Descending=$true},@{Expression='SameFull';Descending=$true},
    @{Expression='ManualPairComputeMs';Descending=$true},Mesh,Pixel,Slot,TableDword |
    Export-Csv -LiteralPath $sourceDest -NoTypeInformation -Encoding UTF8
