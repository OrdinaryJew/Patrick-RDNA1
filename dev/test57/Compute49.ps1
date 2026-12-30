# Relate per-epoch argument group counts to sampled descriptors. Do not infer skipped or redundant work.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test57-compute-partitions.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$raw=Join-Path $Output 'patrick-compute49.txt'
$profile=Join-Path $Output 'active-profile.txt'
$capture=Join-Path $Output 'test57-capture.csv'
foreach ($path in $raw,$profile,$capture) {
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '57' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
    $meta.CoarseGpu -ceq 'True' -or $meta.Rendering57 -cne 'Candidate') { return }
$windows=@{}
foreach ($row in (Import-Csv -LiteralPath $capture)) {
    if ($row.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    $id=$Matches[1]
    if ($windows.ContainsKey($id) -or $windows.Count -ge 16) { return }
    $windows[$id]=$null
    if ($row.Mode -ceq 'Diagnostic' -and $row.BenchmarkEligible -ceq 'True' -and $row.ManualComplete -ceq 'True' -and
        $row.ManualEnded -ceq 'True' -and $row.Status -ceq 'Complete') { $windows[$id]=$row.Segment }
}
$gpu=Join-Path $Output 'patrick-compute32.txt'
Assert-PlainPath $gpu
if (![IO.File]::Exists($gpu) -or [IO.FileInfo]::new($gpu).Length -gt 1MB) { return }
$counts=@{}
$zero='0000000000000000'
$primary='39f0e9aeb156a61c'
$tiles='8bbcbda6008eaa37'
$passes=@($tiles,'bc6ca78d5425c179','c7feccae4e01e454')
$linked=@{f22a76fcb967ee59=$primary;bc6ca78d5425c179=$tiles;c7feccae4e01e454=$tiles}
$headers=@(
    'Segment,Epoch,Program,Kind,Slot,Dword,ViewBytes,Offset,SampleBytes,Adjacent,BindingChanged,BytesChanged,X,Y,Z',
    'Segment,Epoch,Program,Anchor,Inputs,SameBuffers,OtherBuffers,SharedOutputs,Args,PriorUav,Unknown,Special,Loss'
)
$records=@{}
$index=0
foreach ($file in $gpu,$raw) {
    $reader=[IO.File]::OpenText($file)
    $n=0
    try {
        if (!$reader.BaseStream.Length) { return }
        [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
        if ($reader.BaseStream.ReadByte() -ne 10) { return }
        [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $headers[$index]) { return }
        while ($null -ne ($line=$reader.ReadLine())) {
            if (++$n -gt 4096 -or $line.Length -gt 220) { return }
            if (!$index) {
                if ($line -cnotmatch '\A[1-9][0-9]{0,19},[1-9][0-9]{0,17},[0-9a-f]{16},(?:Argument|SRV),0,[0-9]{1,3},[0-9]{1,18},[0-9]{1,18},[0-9]{1,3},[01],[01],[01],[0-9]{1,10},[0-9]{1,10},[0-9]{1,10}\z') { return }
            } elseif ($line -cnotmatch '\A[1-9][0-9]{0,19},[1-9][0-9]{0,17},(?:39f0e9aeb156a61c|8bbcbda6008eaa37|bc6ca78d5425c179|c7feccae4e01e454|f22a76fcb967ee59),[0-9a-f]{16},[0-9]{1,4},[0-9]{1,4},[0-9]{1,4},[0-9]{1,4},(?:Direct|Unknown|Unseen|Split|OtherEpoch|OtherList|Bound),[0-9a-f]{16},[01],[01],[0-9]{1,20}\z') { return }
            $f=$line.Split(',')
            if (!$windows[$f[0]]) { continue }
            $epoch=[long]$f[1]
            if ($epoch%64 -notin 11,12) { return }
            $id=$f[2]
            $key=$f[0..2] -join '/'
            if (!$index) {
                if ($f[3] -cne 'Argument' -or ($id -cne $tiles -and !$linked.ContainsKey($id))) { continue }
                if ($counts.ContainsKey($key) -or ($f[5..8] -join '/') -cne '0/12/0/12') { return }
                if ($id -cne $tiles -and $epoch%128 -notin 75,76) { return }
                $groups=[long]1
                foreach ($item in $f[12..14]) {
                    if ([long]$item -gt 65535) { $groups=$null; break }
                    $groups*=[long]$item
                }
                $counts[$key]=$groups
                continue
            }
            if (($f[8] -ceq 'Direct') -ne ($id -ceq $primary) -or
                ($f[8] -cin 'Bound','OtherList') -ne ($f[9] -cne $zero) -or
                ([int]$f[5]+[int]$f[6]) -gt [int]$f[4] -or
                ($f[3] -cne $zero -and $f[3] -cne $linked[$id]) -or
                ($f[3] -ceq $zero -and ([int]$f[5]+[int]$f[6]+[int]$f[7]))) { return }
            # T32 retains only one GPU argument readback per program and epoch.
            # A repeated host record makes that association ambiguous.
            if ($records.ContainsKey($key)) { $records[$key]=$null } else { $records[$key]=$f }
        }
    } finally { $reader.Dispose() }
    $index++
}
$rows=foreach ($key in $records.Keys) {
    $f=$records[$key]
    if (!$f) { continue }
    $scope=($f[0..1] -join '/')+'/'
    $anchor=$f[3]
    $groups=$counts[$key]
    $status='Unobserved'
    if ($f[8] -ceq 'Direct') { $status='Direct' }
    elseif ($null -ne $groups) { $status=if ($groups -eq 0) {'Zero'} else {'Nonzero'} }
    $total=$null
    if ($f[2] -ceq $tiles -and $n -lt 4096) {
        # Report the sum only for a unique, linked, no-loss triplet. This
        # is dispatch size, not a pixel count or evidence of tile coverage.
        $total=[long]0
        foreach ($pass in $passes) {
            $peer=$records[$scope+$pass]
            if (!$peer -or $peer[12] -cne '0' -or $null -eq $counts[$scope+$pass] -or
                ($pass -cne $tiles -and ($peer[3] -cne $tiles -or [int]$peer[7] -eq 0))) {
                $total=$null; break
            }
            $total+=$counts[$scope+$pass]
        }
    }
    [pscustomobject][ordered]@{
        Segment=$windows[$f[0]];Epoch=[long]$f[1];Program=$f[2];ComparedWith=$(if ($anchor -cne $zero) {$anchor})
        BufferSrvs=$f[4];SameRanges=$f[5];DisjointRanges=$f[6];OverlappingOutputs=$f[7]
        ArgumentScope=$f[8];PriorSampledUav=$(if ($f[9] -cne $zero) {$f[9]})
        GroupObservation=$status;EpochArgumentGroups=$groups;ThreeDispatchGroups=$total
        UnknownViews=$f[10];Special=$f[11];LostEvents=$f[12];AtRecordLimit=($n -eq 4096)
        RemovalProven=$false;SavedMs=$null
    }
}
if ($rows) { $rows | Sort-Object Segment,Epoch,Program | Export-Csv -LiteralPath $dest -NoTypeInformation }
