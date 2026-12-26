param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test27 *') {
    throw 'Expected an isolated Test 27 fixture.'
}
$cache=Join-Path $Root 'bake\local-abcdef123456'
$dir=Join-Path $cache 'PatrickGeometry24'
[void][IO.Directory]::CreateDirectory($dir)
$archive=Join-Path $dir 'active24.bin'
$study=Join-Path $dir 'study-101-1798310800000.bin'
$report=Join-Path $cache 'patrick-bake24.csv'
$run=Join-Path $PSScriptRoot 'Bake.ps1'

# Independent little-endian golden vectors. The six nonzero indices should
# be 1 2 3 3 2 1. Remaining faces reference a NaN, vertex #4, or a drop bit.
function New-Study24([long]$Epoch,[string]$Digest,[int]$Tag=1,[int]$Direct=1,[int]$Groups=1,[switch]$Changed,[switch]$Empty) {
    $record=[byte[]]::new(664)
    [Text.Encoding]::ASCII.GetBytes('P24G').CopyTo($record,0)
    $offset=4
    foreach ($n in 576,4,16,512,24,71,0,72,0,$Direct,$Groups) {
        [BitConverter]::GetBytes([int]$n).CopyTo($record,$offset)
        $offset+=4
    }
    [BitConverter]::GetBytes($Epoch).CopyTo($record,48)
    [BitConverter]::GetBytes([Convert]::ToUInt64($Digest,16)).CopyTo($record,56)
    [Array]::Copy($record,4,$record,64,16)
    [BitConverter]::GetBytes($Tag).CopyTo($record,80)
    for ($i=88; $i -lt 600; $i+=4) { $record[$i]=128 }
    if (!$Empty) {
        $i=88
        foreach ($word in 0x200400,0x402,0x300400,0x400400) {
            [BitConverter]::GetBytes([int]$word).CopyTo($record,$i)
            $i+=4
        }
    }
    [BitConverter]::GetBytes([int]0x7fc00000).CopyTo($record,648)
    if ($Changed) { $record[615]=63 }
    return ,$record
}
$one=New-Study24 1 'ae1dc602b7ff24ce'
$two=New-Study24 2 '0432a29b56b31c51'
$change=New-Study24 3 '97255adeb647539d' -Changed
$indirect=New-Study24 4 '739cc4fef6df7b9d' -Tag 2 -Direct 0
$multi=New-Study24 5 '867527a45e9c0f74' -Tag 3 -Direct 2 -Groups 2
$empty=New-Study24 6 'f1a00ffceeab23d6' -Tag 4 -Empty

& $run -Cache $cache
if ((Import-Csv -LiteralPath $report).Records -ne '0') { throw 'Unobserved geometry was reported.' }
$other=Join-Path $dir 'study-keep.bin'
'untouched' | Set-Content -LiteralPath $other -Encoding Ascii
[IO.File]::WriteAllBytes($study,[byte[]]($one+$one+@(80,50,52)))
& $run -Cache $cache
$stats=Import-Csv -LiteralPath $report
$page=[IO.File]::ReadAllBytes($archive)
if ($stats.Observed -ne '2' -or $stats.Interrupted -ne '1' -or $stats.StableKeys -ne '0' -or
    $stats.PendingKeys -ne '1' -or $stats.Records -ne '1' -or $stats.LiveFaces -ne '2' -or
    $page.Length -ne 1408 -or [BitConverter]::ToUInt32($page,20) -ne 0 -or
    ($page[640..651] -join ',') -ne '1,0,2,0,3,0,3,0,2,0,1,0' -or
    ($page[652..1407] -ne 0) -or [IO.File]::Exists($study)) { throw 'Invalid topology, interrupted prefix or same-epoch promotion.' }
[IO.File]::WriteAllBytes($study,$two)
& $run -Cache $cache
$stats=Import-Csv -LiteralPath $report
if ($stats.StableKeys -ne '1' -or $stats.Records -ne '1' -or $stats.Previous -ne '1' -or
    (Get-FileHash -LiteralPath $archive).Hash -ne '87596d9978ae4c07c95e4ee1c309709ef5f2557d6390e6da277597a4fbec95e6') {
    throw 'Cross-run exact match, R16 output, checksum or aggregate weight differed from the golden archive.'
}
$when=[IO.File]::GetLastWriteTimeUtc($archive)
& $run -Cache $cache
if ([IO.File]::GetLastWriteTimeUtc($archive) -ne $when -or (Import-Csv -LiteralPath $report).Observed -ne '1') {
    throw 'Unchanged geometry was rebuilt.'
}

# A single changed byte must veto the old direct key even though its R16
# topology still matches. Indirect and multi-group captures stay unkeyed.
[IO.File]::WriteAllBytes($study,[byte[]]($change+$indirect+$multi+$empty))
& $run -Cache $cache
$stats=Import-Csv -LiteralPath $report
if ($stats.StableKeys -ne '0' -or $stats.Records -ne '4' -or $stats.TopologyOnly -ne '4' -or
    $stats.Conflicts -ne '1' -or $stats.SkippedEmpty -ne '1' -or !$stats.BlockedKeys -or [long]$stats.BlockedKeys -lt 1) {
    throw 'Conflicting, empty or non-single groups were misclassified.'
}
$bad=[byte[]]$two.Clone()
$bad[56]=$bad[56] -bxor 1
[IO.File]::WriteAllBytes($study,[byte[]]($one+$two+$bad+$one))
& $run -Cache $cache
$stats=Import-Csv -LiteralPath $report
if ($stats.StableKeys -ne '0' -or $stats.Observed -ne '2' -or $stats.Rejected -ne '1' -or
    $stats.Interrupted -ne '1' -or !(Test-Path -LiteralPath $other)) {
    throw 'Contradicted key was restored, damaged tail was accepted or an unrelated file was removed.'
}

# A denied publication must leave the source for the next preparation.
[IO.File]::WriteAllBytes($study,$one)
$blocked=$false
$handle=[IO.File]::Open($archive,'Open','Read','None')
try {
    try { & $run -Cache $cache } catch { $blocked=$true }
} finally { $handle.Dispose() }
if (!$blocked -or !(Test-Path -LiteralPath $study)) { throw 'Input retired after a read failure.' }
& $run -Cache $cache
if (Test-Path -LiteralPath $study) { throw 'Retry failed to retire a committed input.' }

# An existing P24G archive can describe the same local triangle pattern
# with different positions and shader pairs. Only keyless rows can fold.
function New-LegacyPage24([long]$Weight,[string]$Digest,[int]$Mesh,[switch]$Changed) {
    $source=New-Study24 1 '0' -Direct 0 -Changed:$Changed
    $legacy=[byte[]]::new(1408)
    [Array]::Copy($source,0,$legacy,0,64)
    [Array]::Copy($source,88,$legacy,64,576)
    [BitConverter]::GetBytes([int]0).CopyTo($legacy,20)
    [BitConverter]::GetBytes($Mesh).CopyTo($legacy,24)
    [BitConverter]::GetBytes($Weight).CopyTo($legacy,48)
    [BitConverter]::GetBytes([Convert]::ToUInt64($Digest,16)).CopyTo($legacy,56)
    ([byte[]]@(1,0,2,0,3,0,3,0,2,0,1,0)).CopyTo($legacy,640)
    return ,$legacy
}
function New-Page24([long]$Epoch,[string]$Digest,[int]$Mesh=71,[int]$Stride=16,[int]$First=1) {
    $bytes=[byte[]]::new(448)
    [Text.Encoding]::ASCII.GetBytes('P24T').CopyTo($bytes,0)
    $offset=4
    foreach ($n in 384,4,$Stride,512,0,$Mesh,0,72,0,0,1) {
        [BitConverter]::GetBytes([int]$n).CopyTo($bytes,$offset)
        $offset+=4
    }
    [BitConverter]::GetBytes($Epoch).CopyTo($bytes,48)
    [BitConverter]::GetBytes([Convert]::ToUInt64($Digest,16)).CopyTo($bytes,56)
    ([byte[]]@($First,2,3,3,2,1)).CopyTo($bytes,64)
    return ,$bytes
}
$cache=Join-Path $Root 'bake\local-feddcba98765'
$dir=Join-Path $cache 'PatrickGeometry24'
[void][IO.Directory]::CreateDirectory($dir)
$archive=Join-Path $dir 'active24.bin'
$study=Join-Path $dir 'study-101-1798310800000.bin'
$report=Join-Path $cache 'patrick-bake24.csv'
$old1=New-LegacyPage24 3 '2f60523a69306dc4' 71
$old2=New-LegacyPage24 2 'eb297fffe84c2fc4' 99 -Changed
[IO.File]::WriteAllBytes($archive,[byte[]]($old1+$old2))
& $run -Cache $cache
$stats=Import-Csv -LiteralPath $report
if ($stats.Schema -ne '2' -or $stats.ConvertedRecords -ne '2' -or $stats.Previous -ne '2' -or
    $stats.CompactPages -ne '1' -or $stats.MergedObservations -ne '1' -or $stats.ArchiveBytes -ne '448' -or
    (Get-FileHash -LiteralPath $archive).Hash -ne '7c945acbaa27358e2d584cea8b98d4ce7dbba00a5c83e18b414a4bc8cb2437bf') {
    throw 'Legacy archive did not fold into the canonical one-byte page.'
}
& $run -Cache $cache
if ((Import-Csv -LiteralPath $report).ConvertedRecords -ne '2') { throw 'Legacy archive was upgraded twice.' }

# Mix full groups and captured pages. Indices alone must neither promote
# a direct key nor merge layouts with a different stride. Page checksums
# are valid even for the out-of-range and partially dropped triangles.
$first=New-Page24 41 'c873ae275ab23319'
$similar=New-Page24 42 '0bb89572bd2a76d3' -Mesh 78
$wide=New-Page24 43 '84e46d98e6558a93' -Stride 24
$invalid=New-Page24 44 '4183ee99fdab5cd8' -First 5
$partial=New-Page24 45 '013ee68bb9357efc' -First 0
[IO.File]::WriteAllBytes($study,[byte[]]($one+$first+$similar+$wide+$two+$invalid+$partial))
& $run -Cache $cache
$stats=Import-Csv -LiteralPath $report
$bytes=[IO.File]::ReadAllBytes($archive)
if ($stats.Observed -ne '5' -or $stats.Rejected -ne '2' -or $stats.Interrupted -ne '0' -or
    $stats.ReobservedPages -ne '1' -or $stats.MergedObservations -ne '2' -or
    $stats.NewPages -ne '1' -or $stats.NewPagesKept -ne '1' -or $stats.AgedPages -ne '1' -or
    $stats.DistinctPages -ne '2' -or $stats.CompactPages -ne '2' -or $stats.StableKeys -ne '1' -or
    $bytes.Length -ne 2328 -or [Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'P24G' -or
    [Text.Encoding]::ASCII.GetString($bytes,1432,4) -ne 'P24T' -or [BitConverter]::ToUInt32($bytes,1444) -ne 24 -or
    [BitConverter]::ToUInt64($bytes,1928) -ne 5) {
    throw 'Mixed archive failed topology validation, aging, new-page admission or key isolation.'
}
$pc="$dir\pc-index25.bin"
$payload=[IO.File]::ReadAllBytes($pc)
if ($payload.Length -ne 2304) { throw 'PC rows missing' }
for ($i=0; $i -lt 768; $i++) {
    if ($payload[$i] -ne $bytes[664+$i]) { throw 'Direct row changed' }
}
for ($row=1; $row -lt 3; $row++) {
    for ($i=0; $i -lt 384; $i++) {
        if ([BitConverter]::ToUInt16($payload,768*$row+2*$i) -ne $bytes[1432+448*($row-1)+64+$i]) { throw 'Wrong PC index' }
    }
}
$good=(Get-FileHash -LiteralPath $pc).Hash
$time=[IO.File]::GetLastWriteTimeUtc($pc)
& $run -Cache $cache
if ([IO.File]::GetLastWriteTimeUtc($pc) -ne $time) { throw 'Unchanged PC index rewritten' }
$payload[0]=$payload[0] -bxor 1
[IO.File]::WriteAllBytes($pc,$payload)
& $run -Cache $cache
if ((Get-FileHash -LiteralPath $pc).Hash -ne $good) { throw 'Corruption not repaired' }
[IO.File]::Delete($pc)
& $run -Cache $cache
if ((Get-FileHash -LiteralPath $pc).Hash -ne $good) { throw 'Missing PC index not regenerated' }
$forged=[byte[]]$first.Clone()
$forged[20]=24
[IO.File]::WriteAllBytes($study,[byte[]]($change+$forged))
& $run -Cache $cache
$stats=Import-Csv -LiteralPath $report
if ($stats.Interrupted -ne '1' -or $stats.Previous -ne '3' -or $stats.StableKeys -ne '0' -or
    $stats.Conflicts -ne '1' -or $stats.CompactPages -ne '2') {
    throw 'Compact pages changed direct-key safety or accepted an illegal key length.'
}
Write-Host 'Test 27 verified P24G migration, compact discovery, warm skip, cross-run evidence, vetoes, prefix recovery and retry.'
