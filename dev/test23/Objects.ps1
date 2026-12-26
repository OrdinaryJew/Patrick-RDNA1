# The native side samples original mesh root streams BEFORE mesh output is
# produced. These are session observations of views, never counts of objects.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test23-objects.csv'
if ([IO.File]::Exists($dest)) { Remove-Item -LiteralPath $dest -Force }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '23' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -eq 'Clean') { return }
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

$layout=@{}
$catalog="$Output\patrick-catalog23.csv"
if ([IO.File]::Exists($catalog) -and [IO.FileInfo]::new($catalog).Length -le 8MB) {
    foreach ($line in [IO.File]::ReadLines($catalog)) {
        if ($line -cmatch '^([a-f0-9]{16}),([a-f0-9]{16}),(?:\d+,){6}(Ready|Partial|Blocked),') {
            $key=$Matches[1]+'-'+$Matches[2]
            $layout[$key]=if ($layout.ContainsKey($key)) { 'Ambiguous' } else { $Matches[3] }
        }
    }
}
$timing=@{}
$ranked="$Output\test23-static.csv"
if ([IO.File]::Exists($ranked) -and [IO.FileInfo]::new($ranked).Length -le 1MB) {
    foreach ($r in (Import-Csv -LiteralPath $ranked)) {
        if ($r.TimingSegment -notmatch '^Manual\d+-\d+$' -or $r.ManualPairComputeMs -notmatch '^\d{1,6}(\.\d{1,12})?$') { continue }
        $key=$r.Mesh+'-'+$r.Pixel
        $timing[$key]=if (!$timing.ContainsKey($key)) { [double]$r.ManualPairComputeMs }
    }
}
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
