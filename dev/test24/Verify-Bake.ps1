param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test24 *') {
    throw 'Expected an isolated Test 24 fixture.'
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
Write-Host 'Test 24 geometry compiler verified CPU indices, warm skip, cross-run evidence, vetoes, bounded prefix recovery and retry.'
