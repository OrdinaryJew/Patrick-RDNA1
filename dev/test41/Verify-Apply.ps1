param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test41 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\..\test1\Storage.ps1"
$base=$env:LOCALAPPDATA
$guard=[Threading.Mutex]::new($false,'Local\Patrick102Test1')
$owned=$false
try {
    $env:LOCALAPPDATA="$Root\apply"
    $profileRoot=New-TestCache '3edca40b7952-PatrickUnified' -Generation 30
    $active=Join-Path $profileRoot 'local-001122334455'
    $dir="$active\PatrickGeometry24"
    $logs="$Root\apply\logs"
    [void][IO.Directory]::CreateDirectory($dir)
    [void][IO.Directory]::CreateDirectory($logs)
    $apply=Join-Path $PSScriptRoot 'Apply.ps1'
    [IO.File]::WriteAllText("$profileRoot\active.txt",'local-001122334455')
    [IO.File]::WriteAllText("$active\patrick-preload.txt",'original')
    [IO.File]::WriteAllText("$logs\patrick-bake24.csv",'launch')
    $sample=[byte[]]::new(448)
    [Text.Encoding]::ASCII.GetBytes('P24T').CopyTo($sample,0)
    $offset=4
    foreach ($v in 384,4,16,512,0,71,0,72,0,0,1,41,0) {
        [BitConverter]::GetBytes([int]$v).CopyTo($sample,$offset)
        $offset+=4
    }
    [BitConverter]::GetBytes([Convert]::ToUInt64('c873ae275ab23319',16)).CopyTo($sample,56)
    ([byte[]]@(1,2,3,3,2,1)).CopyTo($sample,64)
    $study="$dir\study-112-345.bin"
    [IO.File]::WriteAllBytes($study,$sample)
    $rejected=$false
    try { & $apply -Cache "$profileRoot\local-111111111111" -RunLogs $logs } catch { $rejected=$true }
    if (!$rejected -or ![IO.File]::Exists($study)) { throw 'Cache mismatch consumed a discovery.' }
    $owned=$guard.WaitOne(0)
    if (!$owned) { throw 'Launch mutex busy' }
    & $apply -Cache $active -RunLogs $logs
    $receipt=Import-Csv -LiteralPath "$logs\patrick-discoveries24.csv"
    if ($receipt.NewPagesKept -ne '1' -or $receipt.StableKeys -ne '0' -or
        [IO.File]::Exists($study) -or [IO.File]::ReadAllText("$logs\patrick-bake24.csv") -ne 'launch') {
        throw 'Drive failed to isolate launch and discovery receipts.'
    }
    $bin="$dir\active24.bin"
    # Compare an actual private study with the one-row launch archive
    # before Bake folds another observation into its weight.
    $compare="$logs\compare"
    [void][IO.Directory]::CreateDirectory($compare)
    $tiles="$compare\patrick-tiles23.txt"
    $ranks="$compare\patrick-ranks25.csv"
    $tile='1767225600000,41,0000000000000047,0000000000000048,0,1,1024,4,1,2,aaaaaaaaaaaaaaaa,bbbbbbbbbbbbbbbb,0,0,1,0,0'
    @('UtcMs,Epoch,Mesh,Pixel,Direct,Groups,GroupBytes,Vertices,Short,LiveFaces,Shape,Body,HitMask,Mismatch,Local,FullPage,Source',
        $tile) | Set-Content -LiteralPath $tiles -Encoding Ascii
    $driveStudy="$dir\study-112-1767225600000.bin"
    [IO.File]::WriteAllBytes($driveStudy,$sample)
    & $apply -Cache $active -RunLogs $compare
    $rank=Import-Csv -LiteralPath $ranks
    if ($rank.Line -ne '1' -or $rank.Rank -ne '1' -or $rank.Weight -ne '1' -or $rank.LayoutStride -ne '16' -or
        $rank.Lookup -ne '1' -or $rank.PositionOffset -ne '512' -or [IO.File]::Exists($driveStudy)) { throw "Bad pre-merge rank $rank" }
    [IO.File]::WriteAllBytes($driveStudy,$sample)
    $unexpected="$compare\unexpected.csv"
    try {
        $tile | Add-Content -LiteralPath $tiles -Encoding Ascii
        $rejected=$false
        try { [Patrick.Test41.Archive]::Run($bin,$driveStudy,$tiles,$unexpected) } catch { $rejected=$true }
        if (!$rejected -or [IO.File]::Exists($unexpected)) { throw 'Misaligned private study was scored.' }
    } finally { [IO.File]::Delete($driveStudy) }
    # Thirteen synthetic pages start at slot 63 of 64. Twelve must
    # wrap into distinct slots and the thirteenth must use live indices.
    $vectors=@('4,2,ca04749888d1d12b','5,1,331621533e515a97','6,2,874a8627782be5d1','7,1,1a16c2af24f56ba1',
        '11,8,0a3441d9c5d715d4','12,5,f0759dfb6134946c','12,9,7345ee947b569f40','13,8,981f226989a3186e',
        '13,12,6e64929c92591c0a','14,3,98de67a3d4e9aae0','14,7,c298f770cc33a744','15,6,6a427bdef4a22b46',
        '15,10,93fd0babebec27aa')
    $data=[byte[]]::new($vectors.Count*448)
    $records=@((Get-Content -LiteralPath $tiles -TotalCount 1))
    for ($i=0; $i -lt $vectors.Count; $i++) {
        $parts=$vectors[$i].Split(',')
        $entry=[byte[]]$sample.Clone()
        $entry[8]=128
        [BitConverter]::GetBytes([Convert]::ToUInt64($parts[2],16)).CopyTo($entry,56)
        ([byte[]]@(128,$parts[0],$parts[1],0,0,0)).CopyTo($entry,64)
        $entry.CopyTo($data,$i*448)
        $records+=$tile.Replace(',1024,4,1,2,',',4096,128,1,1,').Replace('aaaaaaaaaaaaaaaa',$i.ToString('x16'))
    }
    $collision="$compare\study-888-1767225600000.bin"
    [IO.File]::WriteAllBytes($collision,$data)
    $records | Set-Content -LiteralPath $tiles -Encoding Ascii
    [Patrick.Test41.Archive]::Run($collision,$collision,$tiles,$unexpected)
    $depths=@(Import-Csv $unexpected | Sort-Object { [int]$_.Rank } | ForEach-Object { $_.Lookup })
    if (($depths -join ',') -ne '1,2,3,4,5,6,7,8,9,10,11,12,-2') { throw "Lookup bounds failed $depths" }
    $stamp=[IO.File]::GetLastWriteTimeUtc($bin)
    & $apply -Cache $active
    if ([IO.File]::GetLastWriteTimeUtc($bin) -ne $stamp) { throw 'Warm apply rewrote active geometry.' }
    [IO.File]::WriteAllBytes($study,$sample)
    & $apply -Cache $active
    if ([IO.File]::Exists($study) -or (Import-Csv "$active\patrick-bake24.csv").ReobservedPages -ne '1' -or
        [IO.File]::ReadAllText("$active\patrick-preload.txt") -ne 'original') {
        throw 'Compiler did not fold new evidence into the existing cache.'
    }
    $sub="$logs\empty"
    [void][IO.Directory]::CreateDirectory($sub)
    $votes="$dir\pc-hits40.local"
    $back="$dir\pc-hits40.rejected"
    [IO.File]::WriteAllText($votes,'torn')
    $hintHead='HistoryRows,ExactHints,AttributeHints,HotRows,HotResident,AllResident,HotBytes,HistoryValid'
    @($hintHead,'0,0,0,0,0,2048,0,1') | Set-Content "$sub\patrick-residency40.txt" -Encoding ASCII
    & $apply -Cache $active -RunLogs $sub
    if (![IO.File]::Exists($votes) -or [IO.File]::Exists($back)) { throw 'Retired hints despite a valid receipt' }
    @($hintHead,'0,0,0,0,0,2048,0,0') | Set-Content "$sub\patrick-residency40.txt" -Encoding ASCII
    & $apply -Cache $active -RunLogs $sub
    if ([IO.File]::Exists($votes) -or [IO.File]::ReadAllText($back) -ne 'torn') { throw 'Torn hints left in place' }
    [IO.File]::WriteAllText($votes,'newer')
    & $apply -Cache $active -RunLogs $sub
    if ([IO.File]::Exists("$sub\patrick-discoveries24.csv")) { throw 'Empty drive inherited stale statistics.' }
    # Never update old per-test inventories, even with a valid selector.
    $prior=(Get-FileHash -LiteralPath $bin).Hash
    $legacy=New-TestCache '3edca40b7952-PatrickUnified' -Generation 29
    if ([IO.File]::ReadAllText($votes) -ne 'newer' -or [IO.File]::ReadAllText($back) -ne 'torn') { throw 'Replaced an older backup' }
    $old=Join-Path $legacy 'local-778899aabbcc'
    [void][IO.Directory]::CreateDirectory("$old\PatrickGeometry24")
    [IO.File]::WriteAllText("$legacy\active.txt",'local-778899aabbcc')
    [IO.File]::WriteAllText("$old\patrick-preload.txt",'other')
    [IO.File]::WriteAllBytes("$old\PatrickGeometry24\study-111-234.bin",$sample)
    $refused=$false
    try { & $apply -Cache $old -RunLogs $sub } catch { $refused=$true }
    if (!$refused -or (Get-FileHash -LiteralPath $bin).Hash -ne $prior -or
        [IO.File]::Exists("$old\PatrickGeometry24\active24.bin")) { throw 'Legacy cache isolation failed.' }
    Write-Host 'Test 41 verified active generation, end-of-drive publication, warm apply and receipt isolation.'
} finally {
    if ($owned) { $guard.ReleaseMutex() }
    $guard.Dispose()
    $env:LOCALAPPDATA=$base
}
