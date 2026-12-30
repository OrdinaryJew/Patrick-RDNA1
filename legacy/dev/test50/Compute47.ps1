# First later overlap in the sampled CPU list. A UAV can consume
# its prior contents. Do not fold these samples into replay or timing.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test50-compute-uses.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$raw=Join-Path $Output 'patrick-uses47.txt'
$profile=Join-Path $Output 'active-profile.txt'
$capture=Join-Path $Output 'test50-capture.csv'
foreach ($path in $raw,$profile,$capture) {
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '50' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
    $meta.CoarseGpu -ceq 'True' -or $meta.Rendering50 -cne 'Candidate') { return }
$windows=@{}
foreach ($row in (Import-Csv -LiteralPath $capture)) {
    if ($row.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    $id=$Matches[1]
    if ($windows.ContainsKey($id) -or $windows.Count -ge 16) { return }
    $windows[$id]=$null
    if ($row.Mode -ceq 'Diagnostic' -and $row.BenchmarkEligible -ceq 'True' -and $row.ManualComplete -ceq 'True' -and
        $row.ManualEnded -ceq 'True' -and $row.Status -ceq 'Complete') { $windows[$id]=$row.Segment }
}
function Get-PatrickAccess47([int]$Mask) {
    $ops=@()
    if ($Mask -band 1) { $ops+='Load' }
    if ($Mask -band 2) { $ops+='Store' }
    if ($Mask -band 4) { $ops+='Atomic' }
    if ($Mask -band 8) { $ops+='Metadata' }
    if ($Mask -band 16) { $ops+='Unknown' }
    $ops -join '+'
}
$reader=[IO.File]::OpenText($raw)
$rows=@{}
$count=0
try {
    $stream=$reader.BaseStream
    if (!$stream.Length) { return }
    [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
    if ($stream.ReadByte() -ne 10) { return }
    [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne 'Segment,Epoch,Program,Slot,Dword,Resource,Bytes,SourceOps,Next,NextKind,ReadOverlap,UavOverlap,NextSlot,NextDword,NextOps,UnknownViews,Special,LostEvents') { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if (++$count -gt 16384 -or $line.Length -gt 240 -or
            $line -cnotmatch '\A[1-9][0-9]{0,19},[1-9][0-9]{0,19},(?:39f0e9aeb156a61c|8bbcbda6008eaa37),[0-9]{1,3},[0-9]{1,10},(?:Buffer|Image),[0-9]{1,20},[1-9][0-9]?,[0-9a-f]{16},(?:Direct|Indirect|Mesh|MeshArgs|Pixel|Unknown|None),[01],[01],[0-9]{1,10},[0-9]{1,10},[1-9][0-9]?,[0-9]{1,10},[01],[0-9]{1,20}\z') { return }
        $f=$line.Split(',')
        $none=$f[9] -ceq 'None'
        $unmapped=$f[12] -eq '4294967295'
        $next=[int]$f[14]
        $read=$f[10] -eq '1'
        $uav=$f[11] -eq '1'
        if ([int]$f[3] -gt 255 -or [uint64]$f[4] -gt [uint32]::MaxValue -or [int]$f[7] -gt 31 -or $next -gt 31 -or
            ($f[5] -ceq 'Image') -ne ([uint64]$f[6] -eq 0) -or $none -ne (!$read -and !$uav) -or
            $none -ne ($f[8] -ceq '0000000000000000') -or $unmapped -ne ($f[13] -eq '4294967295') -or
            ($unmapped -and $next -ne 16) -or (!$unmapped -and (!$uav -or [long]$f[12] -gt 255))) { return }
        $segment=$windows[$f[0]]
        if (!$segment) { continue }
        $key=$segment+'/'+($f[2..14] -join '/')
        if (!$rows.ContainsKey($key)) {
            $rows[$key]=[pscustomobject][ordered]@{
                Segment=$segment;Program=$f[2];Slot=$f[3];Dword=$f[4];Resource=$f[5];Bytes=$f[6]
                SourceInstructions=(Get-PatrickAccess47 ([int]$f[7]))
                NextProgram=$(if (!$none) {$f[8]});NextKind=$f[9];ReadOverlap=$read;UavOverlap=$uav
                NextSlot=$(if (!$unmapped) {$f[12]});NextDword=$(if (!$unmapped) {$f[13]})
                NextUavInstructions=$(if ($uav) {Get-PatrickAccess47 $next})
                ReadOrAtomicEvidence=$($read -or ($uav -and ($next -band 5) -ne 0))
                Samples=0;FirstEpoch=$f[1];LastEpoch=$f[1];WithUnknownViews=0;WithSpecialAccess=0
                WithEventLoss=0;AtRowLimit=$false;RemovalProven=$false;SavedMs=$null
                Scope='First sampled overlap on the same recording list and epoch. Static opcodes, coarse image aliases and buffer intersections cannot prove execution, replacement or dead stores.'
            }
        }
        $r=$rows[$key]
        $r.Samples++
        if ([uint64]$f[1] -lt [uint64]$r.FirstEpoch) { $r.FirstEpoch=$f[1] }
        if ([uint64]$f[1] -gt [uint64]$r.LastEpoch) { $r.LastEpoch=$f[1] }
        if ($f[15] -ne '0') { $r.WithUnknownViews++ }
        if ($f[16] -eq '1') { $r.WithSpecialAccess++ }
        if ($f[17] -ne '0') { $r.WithEventLoss++ }
    }
} catch { return }
finally { $reader.Dispose() }
if ($rows.Count) {
    if ($count -eq 16384) { foreach ($r in $rows.Values) { $r.AtRowLimit=$true } }
    $rows.Values | Sort-Object Segment,Program,Dword,NextProgram,NextDword | Export-Csv -LiteralPath $dest -NoTypeInformation
}
