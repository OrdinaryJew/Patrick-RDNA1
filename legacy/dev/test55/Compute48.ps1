# Compare descriptor spans for up to two subsequent sampled calls on the same recording list.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test55-compute-ranges.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$raw=Join-Path $Output 'patrick-compute48.txt'
$profile=Join-Path $Output 'active-profile.txt'
$capture=Join-Path $Output 'test55-capture.csv'
foreach ($path in $raw,$profile,$capture) {
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '55' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
    $meta.CoarseGpu -ceq 'True' -or $meta.Rendering55 -cne 'Candidate') { return }
$windows=@{}
foreach ($row in (Import-Csv -LiteralPath $capture)) {
    if ($row.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    $id=$Matches[1]
    if ($windows.ContainsKey($id) -or $windows.Count -ge 16) { return }
    $windows[$id]=$null
    if ($row.Mode -ceq 'Diagnostic' -and $row.BenchmarkEligible -ceq 'True' -and $row.ManualComplete -ceq 'True' -and
        $row.ManualEnded -ceq 'True' -and $row.Status -ceq 'Complete') { $windows[$id]=$row.Segment }
}
function Get-PatrickAccess48([int]$Mask) {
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
$starts=@{}
$count=0
try {
    $stream=$reader.BaseStream
    if (!$stream.Length) { return }
    [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
    if ($stream.ReadByte() -ne 10) { return }
    [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne 'Segment,Epoch,Program,Slot,Dword,Sample,Hop,Next,NextKind,Role,Span,OverlapBytes,NextOps,IndirectRange,RootWords,Unknown,Special,Loss') { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if (++$count -gt 16384 -or $line.Length -gt 240 -or
            $line -cnotmatch '\A[1-9][0-9]{0,19},[1-9][0-9]{0,19},(?:39f0e9aeb156a61c|8bbcbda6008eaa37),[0-9]{1,3},[0-9]{1,10},[1-9][0-9]{0,3},[12],[0-9a-f]{16},(?:Direct|Indirect|Mesh|MeshArgs|Pixel|Unknown),(?:Read|UAV|Both),(?:SameBufferRange|ContainsBuffer|PartialBuffer|Multiple|SameMipSlices|IntersectMipSlices|Disjoint|UnresolvedImage),[0-9]{1,20},[1-9][0-9]?,(?:Same|Partial|Separate|Unknown),(?:Same|Changed|Unknown),[01],[01],[0-9]{1,20}\z') { return }
        $f=$line.Split(',')
        $mask=[int]$f[12]
        $span=$f[10]
        $buffer=$span -cin 'SameBufferRange','ContainsBuffer','PartialBuffer'
        if ([int]$f[3] -gt 255 -or [uint64]$f[4] -gt [uint32]::MaxValue -or [int]$f[5] -gt 8192 -or $mask -gt 31 -or
            $buffer -ne ([uint64]$f[11] -gt 0) -or ($f[9] -ceq 'Both' -and $span -cne 'Multiple') -or
            (($f[9] -cne 'UAV' -or $span -ceq 'Multiple') -and $mask -ne 16)) { return }
        $segment=$windows[$f[0]]
        if (!$segment) { continue }
        $chain=$f[5]
        $source=$f[0..4] -join '/'
        $previous=''
        if ($f[6] -ceq '1') {
            if ($starts.ContainsKey($chain)) { return }
            $starts[$chain]=@{Source=$source;Contact=($f[7..10] -join '/');Complete=$false}
        } else {
            $link=$starts[$chain]
            if (!$link -or $link.Complete -or $link.Source -cne $source) { return }
            $link.Complete=$true
            $previous=$link.Contact
        }
        $key="$segment/$previous/"+($f[2..4] -join '/')+'/'+($f[6..14] -join '/')
        if (!$rows.ContainsKey($key)) {
            $rows[$key]=[pscustomobject][ordered]@{
                Segment=$segment;Program=$f[2];Slot=$f[3];Dword=$f[4];Contact=$f[6]
                PriorContact=$previous;NextProgram=$f[7];NextKind=$f[8];Role=$f[9]
                DescriptorSpan=$span;IntersectionBytes=$f[11];NextUavInstructions=$(if ($f[9] -ceq 'UAV') {Get-PatrickAccess48 $mask})
                IndirectRange=$f[13];RootWords=$f[14]
                Samples=0;WithUnknownViews=0;WithSpecialAccess=0;WithEventLoss=0;AtRowLimit=$false
                RemovalProven=$false;SavedMs=$null
                Scope='Up to two contacts with the original resource on one sampled CPU list. Equal ranges or words do not establish equal execution or overwritten pixels.'
            }
        }
        $r=$rows[$key]
        $r.Samples++
        if ($f[15] -ceq '1') { $r.WithUnknownViews++ }
        if ($f[16] -ceq '1') { $r.WithSpecialAccess++ }
        if ($f[17] -cne '0') { $r.WithEventLoss++ }
    }
} catch { return }
finally { $reader.Dispose() }
if ($rows.Count) {
    if ($count -eq 16384 -or $starts.ContainsKey('8192')) { foreach ($r in $rows.Values) { $r.AtRowLimit=$true } }
    $rows.Values | Sort-Object Segment,Program,Dword,Contact,NextProgram,DescriptorSpan | Export-Csv -LiteralPath $dest -NoTypeInformation
}
