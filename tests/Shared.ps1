$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Shared.ps1"
$navi = Get-Content "$PSScriptRoot\..\engine\navi.json" -Raw | ConvertFrom-Json
$build = @{commit=('a'*40);navi=$navi.commit}
$work = Join-Path ([IO.Path]::GetTempPath()) ('Patrick Cache ' + [guid]::NewGuid().ToString('N'))
$parent = "$work\Prerelease-1.0.2"
$open = $null
try {
    $old = New-PatrickFolder "$parent\SharedCache\Assets"
    [IO.File]::WriteAllText("$old\old.txt",'legacy')
    $open = Open-PatrickSharedCache "$parent\Test64" $navi
    if ($open.Runtime -ne "$parent\SharedCache\Navi\eefd504ae699\v1\Runtime") { throw 'Wrong cache namespace.' }
    $runtime = $open.Runtime
    [IO.File]::WriteAllText("$runtime\sample",'shared')
    if (Get-PatrickWarmReceipt $open $build Native) { throw 'New cache claims a preload.' }
    Save-PatrickWarmReceipt $open $build Native @{Status='Running'}
    Save-PatrickWarmReceipt $open $build Native @{Status='Observed';Made=4}
    if (Get-PatrickWarmReceipt $open $build Quality) { throw 'Preload leaked to another scale.' }
    try { Open-PatrickSharedCache "$parent\Test65" $navi; throw 'Duplicate session accepted.' }
    catch { if ($_.Exception.Message -notlike '*Another Patrick*') { throw } }
    $open.Lease.Dispose()
    $open = Open-PatrickSharedCache "$parent\Test65" $navi
    if ($open.Runtime -ne $runtime -or [IO.File]::ReadAllText("$runtime\sample") -cne 'shared' -or
        [IO.File]::ReadAllText("$old\old.txt") -cne 'legacy' -or
        (Get-PatrickWarmReceipt $open $build Native).Result.Made -ne 4) { throw 'Shared cache continuity failed.' }
    $build.commit = 'b'*40
    if (Get-PatrickWarmReceipt $open $build Native) { throw 'Old preload leaked to another build.' }
    $open.Lease.Dispose()
    $navi.commit = $navi.commit.Substring(0,12) + ('0'*28)
    try { Open-PatrickSharedCache "$parent\Test64" $navi; throw 'Prefix collision accepted.' }
    catch { if ($_.Exception.Message -notlike '*Incompatible Navi*') { throw } }
    if ([IO.File]::ReadAllText("$runtime\sample") -cne 'shared') { throw 'Damaged cache overwritten.' }
    Write-Host 'Passed cache continuity, preload receipts, lease, stale identity and legacy isolation.'
} finally {
    if ($open) { $open.Lease.Dispose() }
    if ([IO.Directory]::Exists($work)) { Remove-Item -LiteralPath $work -Recurse -Force }
}
