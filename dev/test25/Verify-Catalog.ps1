[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test25 *') {
    throw 'Expected an isolated Test 25 fixture.'
}
$cache=Join-Path $Root 'catalog\local-abcdef123456'
[void][IO.Directory]::CreateDirectory($cache)
$reader="$PSScriptRoot\Catalog.ps1"
$source="$cache\patrick-assets16.csv"
$dest="$cache\patrick-catalog24.csv"
$list="$cache\patrick-pairs16.csv"
$receipt="$cache\patrick-catalog24.txt"
$header='mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard'
$normal='1111223344556677,8899aabbccddeeff'
$single='1111223344556677,9999aabbccddeeff'
$missing='2222223344556677,9999aabbccddeeff'
$unmatched='3333223344556677,8899aabbccddeeff'
$conflict='4444223344556677,8899aabbccddeeff'
$failed='5555223344556677,8899aabbccddeeff'
$invalid='6666223344556677,8899aabbccddeeff'
$dupe="$conflict,0,compact,reused,128,96,5,3,5,3,2,1,reused,12,reused"
@($missing,$single) | Set-Content -LiteralPath $list -Encoding Ascii
@($header,
    "$single,0,compact,no_removable_tail,128,,5,3,5,3,2,1,indexed_ineligible,12,reused",
    "$normal,1,stores,created,128,128,5,3,5,3,2,1,created,12,created",
    "$normal,0,compact,reused,128,96,5,3,5,3,2,1,reused,12,reused",
    "$unmatched,,unmatched,pixel_unavailable,,,,,,,,,,,",
    $dupe,$dupe,
    "$failed,0,compact,reused,128,96,5,3,5,3,2,1,reused,12,roundtrip_failed",
    "$invalid,1,compact,reused,128,129,5,3,5,3,2,1,reused,12,reused",
    'C:\private\data,untrusted'
) | Set-Content -LiteralPath $source -Encoding Ascii
& $reader -Cache $cache
$rows=@(Import-Csv -LiteralPath $dest)
$record=Get-Content -LiteralPath $receipt -Raw | ConvertFrom-StringData
if ($rows.Count -ne 7 -or $record.Ready -ne '1' -or $record.Partial -ne '1' -or
    $record.Blocked -ne '5' -or $record.Rejected -ne '3' -or
    $record.CatalogSHA256 -ne (Get-FileHash -LiteralPath $dest).Hash) { throw 'Invalid catalogue counts' }
if ($rows[0].Status -ne 'Ready' -or $rows[0].ReadyMask -ne '3' -or $rows[0].IndexedMask -ne '3' -or
    $rows[0].CompactMask -ne '1' -or $rows[0].StoresMask -ne '2' -or
    $rows[0].PackedBytes -ne '224' -or $rows[0].OriginalBytes -ne '256' -or
    $rows[0].Packed0 -ne '96' -or $rows[0].Packed1 -ne '128' -or $rows[1].Original1 -or
    $rows[1].Status -ne 'Partial' -or $rows[1].PackedBytes -ne '128' -or $rows[1].Compact -ne '0' -or
    $rows[2].Reason -ne 'NoAudit' -or $rows[3].Reason -ne 'Unmatched' -or
    $rows[4].Reason -ne 'Invalid' -or $rows[5].Reason -ne 'ReaderGap' -or $rows[6].Reason -ne 'Invalid' -or
    (Select-String -LiteralPath $dest,$receipt -Pattern 'private|untrusted')) {
    throw 'A shader pair was miscounted, misidentified or unsanitized'
}
$stamp=[DateTime]::UtcNow.AddMinutes(-1)
[IO.File]::SetLastWriteTimeUtc($dest,$stamp)
$stamp=[IO.File]::GetLastWriteTimeUtc($dest)
& $reader -Cache $cache
if ([IO.File]::GetLastWriteTimeUtc($dest) -ne $stamp) { throw 'Warm index rewritten' }
'truncated' | Set-Content -LiteralPath $dest
& $reader -Cache $cache
if ((Get-FileHash -LiteralPath $dest).Hash -ne $record.CatalogSHA256) { throw 'Damaged index survived' }
"$missing,0,compact,reused,128,96,5,3,5,3,2,1,reused,12,reused" | Add-Content -LiteralPath $source -Encoding Ascii
& $reader -Cache $cache
if (@(Import-Csv -LiteralPath $dest)[2].Status -ne 'Partial') { throw 'New layout not included' }
'7777223344556677,8899aabbccddeeff' | Add-Content -LiteralPath $list -Encoding Ascii
& $reader -Cache $cache
if (@(Import-Csv -LiteralPath $dest).Count -ne 8) { throw 'Additional request not indexed' }
Remove-Item -LiteralPath $source
& $reader -Cache $cache
$remaining=@(Import-Csv -LiteralPath $dest)
if ($remaining.Count -ne 3 -or @($remaining | Where-Object Status -ne 'Blocked').Count) {
    throw 'Missing audit retained stale coverage'
}
Write-Host 'Test 25 local shader pair index, partial variants, malformed inputs, warm skip and refresh passed.'
