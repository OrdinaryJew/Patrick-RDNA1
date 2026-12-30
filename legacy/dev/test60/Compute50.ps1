# Sampled CPU binding order only. A view overlap does not prove execution order or coverage.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test60-compute-history.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$tileFile=Join-Path $Output 'test60-compute-tiles.csv'
Assert-PlainPath $tileFile
[IO.File]::Delete($tileFile)
$raw=Join-Path $Output 'patrick-compute50.txt'
$profile=Join-Path $Output 'active-profile.txt'
$capture=Join-Path $Output 'test60-capture.csv'
foreach ($path in $raw,$profile,$capture) {
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '60' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
    $meta.CoarseGpu -ceq 'True' -or $meta.Rendering60 -cne 'Candidate') { return }
$windows=@{}
foreach ($row in (Import-Csv -LiteralPath $capture)) {
    if ($row.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    $id=$Matches[1]
    if ($windows.ContainsKey($id) -or $windows.Count -ge 16) { return }
    $windows[$id]=$null
    if ($row.Mode -ceq 'Diagnostic' -and $row.BenchmarkEligible -ceq 'True' -and $row.ManualComplete -ceq 'True' -and
        $row.ManualEnded -ceq 'True' -and $row.Status -ceq 'Complete') { $windows[$id]=$row.Segment }
}
$header='Segment,Epoch,Program,Role,Slot,Dword,Bytes,Scope,Producer,Ordinal,OutputSlot,OutputDword,OutputBytes,Offset,Unknown,Special,Loss'
$pattern='\A[1-9][0-9]{0,19},[1-9][0-9]{0,17},(?:39f0e9aeb156a61c|8bbcbda6008eaa37|bc6ca78d5425c179|c7feccae4e01e454|f22a76fcb967ee59),'+
    '(?:Args|Read|UAV),[0-9]{1,3},[0-9]{1,10},[1-9][0-9]{0,17},(?:Absent|Mixed|Partial|Unknown|Adjacent|SameList|OtherList|OtherQueue|OtherEpoch),'+
    '[a-f0-9]{16},[0-9]{1,5},[0-9]{1,3},[0-9]{1,10},[0-9]{1,18},[0-9]{1,18},[01],[01],[0-9]{1,20}\z'
$zero='0000000000000000'
$passes='8bbcbda6008eaa37','bc6ca78d5425c179','c7feccae4e01e454'
$totals=@{}
$epochs=@{}
$sites=@{}
$n=0
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if (++$n -gt 8192 -or $line.Length -gt 270 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        if (!$windows[$f[0]]) { continue }
        $epoch=[long]$f[1]; $role=$f[3]; $bytes=[long]$f[6]
        $scope=$f[7]; $ordinal=[int]$f[9]; $size=[long]$f[12]; $at=[long]$f[13]
        if ($epoch%64 -notin 11,12 -or $ordinal -gt 12288 -or
            ($role -ceq 'Args' -and ($bytes -ne 12 -or $f[4] -ne '0' -or $f[5] -ne '0' -or $f[2] -ceq '39f0e9aeb156a61c')) -or
            ($scope -ceq 'Adjacent' -and $epoch%64 -ne 12)) { return }
        $resolved=$scope -cin 'SameList','OtherList','Adjacent','OtherQueue','OtherEpoch'
        if ($resolved) {
            if (!$ordinal -or ($at + $bytes) -gt $size) { return }
        } elseif ($size -or $at -or $f[10] -ne '0' -or $f[11] -ne '0' -or
            ($scope -cin 'Absent','Partial' -and ($ordinal -or $f[8] -cne $zero))) { return }
        $key=$f[0,2,3,4,5,6,7,8,10,11,12,13] -join '/'
        if (!$totals.ContainsKey($key)) {
            $totals[$key]=[pscustomobject][ordered]@{
                Segment=$windows[$f[0]];Program=$f[2];Binding=$role;Slot=$f[4];Dword=$f[5];Bytes=$bytes;Scope=$scope
                EarlierProgram=$(if ($ordinal) {$f[8]});OutputSlot=$(if ($resolved) {$f[10]})
                OutputDword=$(if ($resolved) {$f[11]});OutputBytes=$(if ($resolved) {$size})
                RelativeByte=$(if ($resolved) {$at});EntireDescriptor=($resolved -and $size -eq $bytes)
                Samples=0;UnknownViews=0;Special=0;LostEvents=0;AtLimit=$false;RemovalProven=$false;SavedMs=$null
            }
        }
        $t=$totals[$key]; $t.Samples++; $t.UnknownViews+=[int]$f[14]; $t.Special+=[int]$f[15]
        if ($f[16] -ne '0') { $t.LostEvents++ }
        if ($f[2] -cnotin $passes) { continue }
        $window=$f[0..1] -join '/'
        if (!$epochs.ContainsKey($window)) { $epochs[$window]=$false }
        if ($f[16] -ne '0') { $epochs[$window]=$true }
        # T49 identified slot 1, dword 8 as a shared 293760-byte buffer view.
        if ($role -ceq 'Read' -and $f[4] -eq '1' -and $f[5] -eq '8') { $tag='List' }
        elseif ($role -ceq 'Args') { $tag='Args' }
        else { continue }
        $site="$window/$($f[2])/$tag"
        if ($sites.ContainsKey($site)) { $sites[$site]=$null } else { $sites[$site]=$f }
    }
} finally { $reader.Dispose() }
foreach ($t in $totals.Values) { $t.AtLimit=($n -eq 8192) }
if ($totals.Count) {
    $totals.Values | Sort-Object Segment,Program,Binding,Slot,Dword,Scope,EarlierProgram,RelativeByte |
        Export-Csv -LiteralPath $dest -NoTypeInformation
}
$tiles=foreach ($window in $epochs.Keys) {
    if ($n -eq 8192 -or $epochs[$window]) { continue }
    $seg,$atEpoch=$window.Split('/')
    $pairs=@()
    foreach ($pass in $passes) {
        $a=$sites["$window/$pass/Args"]
        $b=$sites["$window/$pass/List"]
        if (!$a -or !$b -or $a[7] -cnotin 'SameList','OtherList' -or $b[7] -cnotin 'SameList','OtherList') { break }
        $pairs+=[pscustomobject]@{
            Argument=($a[8..12] -join '/');First=[long]$a[13];Producer=($a[8..9] -join '/')
            Payload=($b[6,8,9,10,11,12,13] -join '/');PayloadProducer=($b[8..9] -join '/')
            OtherList=($a[7] -ceq 'OtherList' -or $b[7] -ceq 'OtherList')
        }
    }
    if ($pairs.Count -ne 3) { continue }
    $one=@($pairs.Argument | Sort-Object -Unique).Count -eq 1
    $offsets=@($pairs.First | Sort-Object)
    $separate=$one -and ($offsets[1] - $offsets[0]) -ge 12 -and ($offsets[2] - $offsets[1]) -ge 12
    [pscustomobject][ordered]@{
        Segment=$windows[$seg];Epoch=[long]$atEpoch;OneArgumentOutput=$one;ThreeSeparateRecords=$separate
        SamePayloadRange=(@($pairs.Payload | Sort-Object -Unique).Count -eq 1)
        SameProducerForAll=(@((@($pairs.Producer)+@($pairs.PayloadProducer)) | Sort-Object -Unique).Count -eq 1)
        CrossList=($pairs.OtherList -contains $true);PixelCoverageProven=$false;RemovalProven=$false;SavedMs=$null
    }
}
if ($tiles) { $tiles | Sort-Object Segment,Epoch | Export-Csv -LiteralPath $tileFile -NoTypeInformation }
