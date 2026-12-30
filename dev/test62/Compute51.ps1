# Sampled CPU binding order only. A view overlap does not prove execution order or coverage.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test62-compute-flow.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$feedbackFile=Join-Path $Output 'test62-compute-feedback.csv'
Assert-PlainPath $feedbackFile
[IO.File]::Delete($feedbackFile)
$raw=Join-Path $Output 'patrick-compute51.txt'
$profile=Join-Path $Output 'active-profile.txt'
$capture=Join-Path $Output 'test62-capture.csv'
foreach ($path in $raw,$profile,$capture) {
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '62' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
    $meta.CoarseGpu -ceq 'True' -or $meta.Rendering62 -cne 'Candidate') { return }
$windows=@{}
foreach ($row in (Import-Csv -LiteralPath $capture)) {
    if ($row.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    $id=$Matches[1]
    if ($windows.ContainsKey($id) -or $windows.Count -ge 16) { return }
    $windows[$id]=$null
    if ($row.Mode -ceq 'Diagnostic' -and $row.BenchmarkEligible -ceq 'True' -and $row.ManualComplete -ceq 'True' -and
        $row.ManualEnded -ceq 'True' -and $row.Status -ceq 'Complete') { $windows[$id]=$row.Segment }
}
$header='Segment,Epoch,Program,Ordinal,Role,Slot,Dword,Bytes,Access,Scope,Producer,FromEpoch,FromOrdinal,FromSlot,FromDword,FromBytes,Offset,FromAccess,Unknown,Special,Loss'
$pattern='\A[1-9][0-9]{0,19},[1-9][0-9]{0,17},(?:39f0e9aeb156a61c|cb6adcc6da2613ff|f22a76fcb967ee59|2809db6c31de483d|8cb27ccf2d50c606|df93b9fe80e2b9c2|a1bf269d5b19f025),'+
    '[1-9][0-9]{0,4},(?:Read|UAV|Args),[0-9]{1,3},[0-9]{1,10},[1-9][0-9]{0,17},[0-9]{1,2},(?:Absent|Mixed|Partial|Unknown|Adjacent|SameList|OtherList|OtherQueue|OtherEpoch),'+
    '[a-f0-9]{16},[0-9]{1,18},[0-9]{1,5},[0-9]{1,3},[0-9]{1,10},[0-9]{1,18},[0-9]{1,18},[0-9]{1,2},[01],[01],[0-9]{1,20}\z'
$sites=@{}
$dispatch=@{}
$loss=@{}
$events=New-Object 'System.Collections.Generic.List[object]'
$n=0
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if (++$n -gt 8192 -or $line.Length -gt 300 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        if (!$windows[$f[0]]) { continue }
        $epoch=[long]$f[1];$ordinal=[int]$f[3];$kind=$f[4];$bytes=[long]$f[7];$scope=$f[9]
        $earlier=[long]$f[11];$prior=[int]$f[12];$extent=[long]$f[15];$at=[long]$f[16]
        if ($epoch%64 -notin 11,12 -or $ordinal -gt 12288 -or $prior -ge $ordinal -or
            [int]$f[8] -gt 31 -or [int]$f[17] -gt 31 -or
            (($kind -ceq 'Args') -ne ($f[8] -ceq '0')) -or
            ($kind -ceq 'Args' -and ($f[5] -ne '0' -or $f[6] -ne '0' -or $bytes -ne 12))) { return }
        $resolved=$scope -cin 'Adjacent','SameList','OtherList','OtherEpoch','OtherQueue'
        if (($prior -gt 0) -ne ($earlier -gt 0) -or ($prior -and ($epoch - $epoch%64) -ne ($earlier - $earlier%64))) { return }
        if ($resolved) {
            if (!$prior -or ($at+$bytes) -gt $extent -or [int]$f[17] -eq 0 -or
                ($scope -ceq 'Adjacent' -and $earlier+1 -ne $epoch) -or
                ($scope -cin 'SameList','OtherList' -and $earlier -ne $epoch)) { return }
        } elseif ($extent -or $at -or $f[13] -ne '0' -or $f[14] -ne '0' -or $f[17] -ne '16' -or
            ($scope -cin 'Absent','Partial' -and $prior)) { return }

        $id=$f[0,1,3] -join '/'
        if ($dispatch.ContainsKey($id) -and $dispatch[$id] -cne $f[2]) { return }
        $dispatch[$id]=$f[2]
        if ($f[20] -ne '0') { $loss[$f[0]]=$true }
        $events.Add($f)
        if ($kind -cne 'UAV') { continue }
        $site=$f[0,1,2,3,5,6] -join '/'
        # Multiple descriptors for the same output site are ambiguous.
        if ($sites.ContainsKey($site)) { $sites[$site]=$null; continue }
        $sites[$site]=[pscustomobject][ordered]@{
            Segment=$windows[$f[0]];Epoch=$epoch;Program=$f[2];Ordinal=$ordinal;Slot=$f[5];Dword=$f[6]
            Bytes=$bytes;SourceMask=[int]$f[8];SourceWrite=(([int]$f[8] -band 6) -ne 0)
            SameList=0;OtherList=0;Adjacent=0;EntireRange=0;ArgumentRanges=0;ReadMasks=0;StoreOnly=0
            ToMiddle=0;ToIndirect=0;NextMainRead=0;UnknownOps=0;UnknownViews=[int]$f[18];Special=[int]$f[19]
            ContentsVerified=$false;RemovalProven=$false;SavedMs=$null
        }
    }
} finally { $reader.Dispose() }

$totals=@{}
foreach ($f in $events) {
    $key=$f[0,2,4,5,6,7,8,9,10,13,14,15,16,17] -join '/'
    $scope=$f[9]
    $readOp=([int]$f[8] -band 5) -ne 0
    if (!$totals.ContainsKey($key)) {
        $totals[$key]=[pscustomobject][ordered]@{
            Segment=$windows[$f[0]];Program=$f[2];Role=$f[4];Slot=$f[5];Dword=$f[6];Bytes=$f[7]
            AccessMask=$f[8];LoadOrAtomic=$readOp;Scope=$scope;Producer=$(if ($f[12] -ne '0') {$f[10]})
            OutputSlot=$(if ($f[15] -ne '0') {$f[13]});OutputDword=$(if ($f[15] -ne '0') {$f[14]})
            OutputBytes=$f[15];RelativeByte=$f[16];SourceMask=$f[17];Samples=0;Linked=0
            UnknownViews=0;Special=0;LostEvents=0;AtLimit=($n -eq 8192);RemovalProven=$false;SavedMs=$null
        }
    }
    $r=$totals[$key];$r.Samples++;$r.UnknownViews+=[int]$f[18];$r.Special+=[int]$f[19]
    if ($f[20] -ne '0') { $r.LostEvents++ }
    if ($n -eq 8192 -or $loss[$f[0]] -or $scope -cnotin 'SameList','OtherList','Adjacent') { continue }
    $site=$f[0,11,10,12,13,14] -join '/'
    $src=$sites[$site]
    if (!$src -or $src.Bytes -ne [long]$f[15] -or $src.SourceMask -ne [int]$f[17]) { continue }
    $r.Linked++
    $src.$scope++
    if ($f[7] -eq $f[15]) { $src.EntireRange++ }
    if ($f[4] -ceq 'Args') { $src.ArgumentRanges++ }
    if ($readOp) { $src.ReadMasks++ }
    if ($f[8] -eq '2') { $src.StoreOnly++ }
    if ($f[2] -ceq 'cb6adcc6da2613ff') { $src.ToMiddle++ }
    if ($f[2] -ceq 'f22a76fcb967ee59') { $src.ToIndirect++ }
    if ($scope -ceq 'Adjacent' -and $f[2] -ceq '39f0e9aeb156a61c' -and $readOp) { $src.NextMainRead++ }
    if (([int]$f[8] -bor [int]$f[17]) -band 16) { $src.UnknownOps++ }
    $src.UnknownViews+=[int]$f[18];$src.Special+=[int]$f[19]
}
if ($totals.Count) {
    $totals.Values | Sort-Object Segment,Program,Role,Slot,Dword,Scope,Producer,RelativeByte |
        Export-Csv -LiteralPath $dest -NoTypeInformation
}
# Only linked contacts are represented. Missing rows never imply dead stores.
$feedback=@($sites.Values | Where-Object { $_ -and ($_.SameList -or $_.OtherList -or $_.Adjacent) })
if ($feedback.Count) {
    $feedback | Sort-Object Segment,Epoch,Ordinal,Slot,Dword | Export-Csv -LiteralPath $feedbackFile -NoTypeInformation
}
