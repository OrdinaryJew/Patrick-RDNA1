param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test25 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\..\test1\Storage.ps1"
$base=$env:LOCALAPPDATA
$guard=[Threading.Mutex]::new($false,'Local\Patrick102Test1')
$owned=$false
try {
    $env:LOCALAPPDATA="$Root\apply"
    $profileRoot=New-TestCache '3edca40b7952-PatrickUnified' -Generation 24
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
    & $apply -Cache $active -RunLogs $sub
    if ([IO.File]::Exists("$sub\patrick-discoveries24.csv")) { throw 'Empty drive inherited stale statistics.' }
    # A private cache uses the Test 25 owner. Its activation must not
    # overwrite the Test 24 selector, discoveries or replay archive.
    $prior=(Get-FileHash -LiteralPath $bin).Hash
    $independent=New-TestCache '3edca40b7952-PatrickUnified' -Generation 25
    $second=Join-Path $independent 'local-778899aabbcc'
    [void][IO.Directory]::CreateDirectory("$second\PatrickGeometry24")
    [IO.File]::WriteAllText("$independent\active.txt",'local-778899aabbcc')
    [IO.File]::WriteAllText("$second\patrick-preload.txt",'other')
    [IO.File]::WriteAllBytes("$second\PatrickGeometry24\study-111-234.bin",$sample)
    & $apply -Cache $second -RunLogs $sub
    if ((Import-Csv "$sub\patrick-discoveries24.csv").Records -ne '1' -or
        (Get-FileHash -LiteralPath $bin).Hash -ne $prior -or
        [IO.File]::ReadAllText("$profileRoot\active.txt") -cne 'local-001122334455') {
        throw 'Private Test 25 publication damaged the shared Test 24 generation.'
    }
    Write-Host 'Test 25 verified active generation, end-of-drive publication, warm apply and receipt isolation.'
} finally {
    if ($owned) { $guard.ReleaseMutex() }
    $guard.Dispose()
    $env:LOCALAPPDATA=$base
}
