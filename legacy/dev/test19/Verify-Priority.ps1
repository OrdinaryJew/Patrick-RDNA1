# Synthetic offline run. All cache ownership and inventory checks are real.
param([ValidateSet(19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=19)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
. "$PSScriptRoot\..\test17\Cache.ps1"
$base=Join-Path $env:TEMP ('T19-keys-'+[guid]::NewGuid().ToString('N').Substring(0,10))
$old=$env:LOCALAPPDATA
try {
    $env:LOCALAPPDATA="$base\local"
    $parent=New-TestCache 'aaaabbbbcccc-PatrickUnified' -Generation $Generation
    $cache=New-PatrickGeneration $parent
    'Trial=PatrickUnified','ExitCode=0','Patrick local containers=2 mesh_variants=1','prepared 2/2 shaders' |
        Set-Content -LiteralPath "$cache\patrick-preload.txt" -Encoding Ascii
    Set-PatrickGeneration $parent $cache
    $inputs=[pscustomobject]@{Inputs='fixture'}
    $before=Get-PatrickStamp17 $cache $inputs
    $out="$base\report"
    $header='Pipeline,BeginUs,CompleteUs,FailedUs,BuildMs'
    $first='1'*32
    $second='2'*32
    $third='3'*32
    $bad='4'*32
    $prior='a'*32
    $file="$cache\patrick-priority19.txt"
    foreach ($part in 'Manual01-11','Manual02-22','Opening-10') {
        [void][IO.Directory]::CreateDirectory("$out\$part")
    }
    $header,"$bad,1000,800000,,799" | Set-Content "$out\Opening-10\pipeline-lifecycle.csv"
    & "$PSScriptRoot\Priority.ps1" -Generation $Generation -CacheRoot $cache -Output $out
    if (Test-Path $file) { throw 'Opening triggered route learning.' }
    $prior,$prior,$first,'ignored' | Set-Content $file -Encoding Ascii
    $header,"$first,1000,2000,,1","$second,1000,3100,,2.1","$bad,1000,9000,9011,8",
        "$bad,1000,,,300","$bad,1000,2000,,999","$('A'*32),1000,9000,,8",'bad,1000,9000,,8' |
        Set-Content "$out\Manual01-11\pipeline-lifecycle.csv"
    $header,"$first,1000,15001,,14.001","$third,2000,4001,,2.001" |
        Set-Content "$out\Manual02-22\pipeline-lifecycle.csv"
    & "$PSScriptRoot\Priority.ps1" -Generation $Generation -CacheRoot $cache -Output $out
    if (([IO.File]::ReadAllLines($file) -join ',') -cne "$first,$second,$third,$prior") {
        throw 'Incorrect ID validation, build cost ordering or local priority merge.'
    }
    if ([IO.File]::ReadAllBytes($file)[0] -ne 49) { throw 'Native priority list must be ASCII without a BOM.' }
    $new=@($header)
    foreach ($n in 1..140) {
        $new+=("{0:x32},1000,{1},,{0}" -f $n,(1000+$n*1000))
    }
    $new | Set-Content "$out\Manual01-11\pipeline-lifecycle.csv"
    & "$PSScriptRoot\Priority.ps1" -Generation $Generation -CacheRoot $cache -Output $out
    $ids=[IO.File]::ReadAllLines($file)
    if ($ids.Length -ne 128 -or $ids[0] -cne ('{0:x32}' -f 140) -or $ids[-1] -cne ('{0:x32}' -f 14) -or
        (Get-PatrickStamp17 $cache $inputs) -cne $before) { throw 'Priority bounds or cache stamp changed.' }
    $other=New-PatrickGeneration $parent
    $blocked=$false
    try { & "$PSScriptRoot\Priority.ps1" -Generation $Generation -CacheRoot $other -Output $out } catch { $blocked=$true }
    if (!$blocked -or (Test-Path "$other\patrick-priority19.txt")) { throw 'Inactive cache modified.' }
    Write-Host 'Patrick priority order, exact IDs, active cache ownership, deduplication, cap and preload stamp verified.'
} finally {
    $env:LOCALAPPDATA=$old
    if (Test-Path -LiteralPath $base) { Remove-Item -LiteralPath $base -Force -Recurse }
}
