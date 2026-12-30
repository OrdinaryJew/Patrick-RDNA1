# Windows-only disposable inventories. Use a short temporary path so the
# real 64-hex warm bucket fits the PowerShell 5.1 filesystem path limit.
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test49 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test17\Cache.ps1"
. "$PSScriptRoot\Replay.ps1"
Initialize-PatrickIndex17
$temp=Join-Path $env:TEMP ('PC43-'+[guid]::NewGuid().ToString('N').Substring(0,10))
if (Test-Path -LiteralPath $temp) { throw 'Unexpected fixture collision.' }
$pin=[pscustomobject]@{generation=49;cachePrefix='3edca40b7952'}
$key=('a'*30)
function New-Inventory42([string]$Leaf,[byte]$Machine,[byte]$Driver) {
    $p=Join-Path $parent $Leaf
    foreach ($sub in 'PatrickGeometry24','shaders\01','PatrickLayouts16\fe','pipelines\blobs\ab') {
        [void][IO.Directory]::CreateDirectory("$p\$sub")
    }
    $finger=[Convert]::ToBase64String([byte[]](@($Machine)*32))
    $info=[pscustomobject]@{Inputs=$finger;DriverKnown=$true}
    [IO.File]::WriteAllLines("$p\patrick-preload.txt",[string[]]@('Trial=PatrickUnified','ExitCode=0'))
    [IO.File]::WriteAllText("$p\patrick-assets16.csv",'audit')
    [IO.File]::WriteAllBytes("$p\shaders\01\$('1'*62)",[byte[]]::new(48))
    [IO.File]::WriteAllBytes("$p\PatrickLayouts16\fe\$('2'*62)",[byte[]]::new(64))
    $bucket=$Driver.ToString('x2')*32
    [IO.File]::WriteAllBytes("$p\shaders\warmed-pipelines-v1-$bucket.bin",[byte[]](@($Driver)*96))
    foreach ($tag in 'pipelines','shaders') {
        $magic=if ($tag -eq 'pipelines') { 'VICPSOS1' } else { 'VICPSHD1' }
        $record=[Text.Encoding]::ASCII.GetBytes($magic)+[BitConverter]::GetBytes([int]1)+[byte]45
        [IO.File]::WriteAllBytes("$p\pipelines\created-$tag.bin",$record)
    }
    $blob=[Text.Encoding]::ASCII.GetBytes('VICBLOB1')+[BitConverter]::GetBytes([long]16)+[byte[]]::new(32)
    [IO.File]::WriteAllBytes("$p\pipelines\blobs\ab\$key",$blob)
    [IO.File]::WriteAllText("$p\PatrickGeometry24\pc-proof37.local",'archive')
    [IO.File]::WriteAllBytes("$p\patrick-replay29.bin",[byte[]]::new(141))
    $proof=Get-PatrickProof29 $p $pin $info
    [IO.File]::WriteAllText("$p\patrick-replay29.txt","$($proof.Identity) $((Get-FileHash -LiteralPath "$p\patrick-replay29.bin").Hash)")
    $inventory=[Patrick.Test17.CacheIndex]::Scan($p,$false)
    $inventory.Save("$p\patrick-index17.txt",(Get-PatrickStamp17 $p $info))
    [pscustomobject]@{Path=$p;Info=$info}
}
try {
    $env:LOCALAPPDATA=$temp
    $parent=New-TestCache '3edca40b7952-PatrickUnified' 30
    $current=New-Inventory42 'local-111111111111' 1 10
    $older=New-Inventory42 'local-222222222222' 2 11
    $shared=New-Inventory42 'local-333333333333' 3 10
    $unknown=New-Inventory42 'local-444444444444' 4 12
    [IO.File]::WriteAllText("$($unknown.Path)\patrick-replay29.txt",'broken')
    $cache=$current.Path
    $geo="$cache\PatrickGeometry24"
    # Repeating preparation must preserve the three cross-launch learning files.
    $keep49='pc-templates46.local','pc-root47.local','pc-pose48.local','pc-matrix49.local'
    foreach ($name in $keep49) { [IO.File]::WriteAllText("$geo\$name","keep-$name") }
    $id=[guid]::NewGuid().ToString('N')
    $indexTemp="$cache\patrick-index17.txt.$id.tmp"
    $locked="$geo\pc-proof37.rotate41.partial"
    $broken="$cache\pipelines\blobs\ab\$('b'*30)"
    $oldReceipt="$cache\patrick-replay28.txt"
    $missed="$cache\patrick-catalog24.csv.$id.old"
    $unknownFile="$geo\my-own.tmp"
    foreach ($f in $indexTemp,$locked,$broken,$missed,$unknownFile,"$geo\study-42-1.bin","$geo\pc-source41.local") {
        [IO.File]::WriteAllText($f,'test')
    }
    [IO.File]::WriteAllText($oldReceipt,'PatrickReplay28/1 test')
    $body="P24D1,$('a'*40)"+"$([char]10)"+"1234567890123,Manual01-1,1"
    $sha=[Security.Cryptography.SHA256]::Create()
    try { $digest=[Convert]::ToBase64String($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($body))) }
    finally { $sha.Dispose() }
    foreach ($n in 39,47,48,49) {
        [IO.File]::WriteAllText("$geo\patrick-discovery$n.index","$digest$([char]10)$body")
    }
    [IO.File]::WriteAllText("$geo\patrick-discovery39.index",'unknown')
    [IO.File]::WriteAllText("$parent\active.txt",'local-111111111111')
    $run=@{Cache=$cache;Inputs=$current.Info;Pin=$pin}
    $visual="$geo\patrick-highlight42.png"
    $probe="$geo\pc-probes42.local"
    $orphan="$geo\patrick-highlight42.png.$id.partial.old"
    $discard="$geo\pc-probes42.local.$id.partial"
    foreach ($f in $visual,$probe,$orphan,$discard) { [IO.File]::WriteAllText($f,'test') }
    $journal="$parent.migrate"
    [IO.File]::WriteAllText($journal,'pending')
    & "$PSScriptRoot\Cleanup.ps1" @run -WarningAction SilentlyContinue
    if (![IO.File]::Exists($indexTemp)) { throw 'Cleaned during migration.' }
    [IO.File]::Delete($journal)
    & "$PSScriptRoot\Cleanup.ps1" -Cache $cache -Inputs $older.Info -Pin $pin -WarningAction SilentlyContinue
    if (![IO.File]::Exists($broken)) { throw 'Cleaned with mismatched input stamp.' }
    $hold=[IO.File]::Open($locked,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
    try {
        & "$PSScriptRoot\Cleanup.ps1" @run
        if (![IO.File]::Exists($locked)) { throw 'Locked file deleted.' }
    } finally { $hold.Dispose() }
    foreach ($f in $orphan,$discard,$indexTemp,$broken,$oldReceipt,"$geo\patrick-discovery47.index","$($older.Path)\pipelines\blobs\ab\$key") {
        if ([IO.File]::Exists($f)) { throw "Obsolete fixture artifact retained $f" }
    }
    & "$PSScriptRoot\Cleanup.ps1" @run
    if ([IO.File]::Exists($locked)) { throw 'Deferred cleanup was not retried.' }
    foreach ($name in $keep49) {
        if ([IO.File]::ReadAllText("$geo\$name") -cne "keep-$name") { throw "Changed geometry history $name" }
    }
    foreach ($f in $visual,$probe,$unknownFile,$missed,"$geo\study-42-1.bin","$geo\pc-source41.local","$geo\patrick-discovery39.index",
        "$geo\patrick-discovery48.index","$geo\patrick-discovery49.index","$cache\pipelines\blobs\ab\$key",
        "$($shared.Path)\pipelines\blobs\ab\$key","$($unknown.Path)\pipelines\blobs\ab\$key") {
        if (![IO.File]::Exists($f)) { throw "Unexpected cleanup $f" }
    }
    foreach ($item in $current,$older,$shared,$unknown) {
        $p=$item.Path
        $inventory=[Patrick.Test17.CacheIndex]::Scan($p,$false)
        if (!$inventory.Covers("$p\patrick-index17.txt",(Get-PatrickStamp17 $p $item.Info)) -or
            !(Get-PatrickReplay28 $p).Complete -or ![IO.File]::Exists("$p\PatrickGeometry24\pc-proof37.local")) {
            throw 'Shader inventory, history or geometry lost.'
        }
    }
    Write-Host 'Test 49 verified scoped cleanup, driver receipts, interrupted migration, locks and repeat preparation.'
} finally {
    $env:LOCALAPPDATA=$Root
    if ([IO.Directory]::Exists($temp)) {
        Get-PlainFiles $temp | Out-Null
        [IO.Directory]::Delete($temp,$true)
    }
}
