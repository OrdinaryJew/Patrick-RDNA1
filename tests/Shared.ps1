$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Shared.ps1"
$navi = Get-Content "$PSScriptRoot\..\engine\navi.json" -Raw | ConvertFrom-Json
$build = @{commit=('a'*40);navi=$navi.commit}
$work = Join-Path ([IO.Path]::GetTempPath()) ('Patrick Cache ' + [guid]::NewGuid().ToString('N'))
$parent = "$work\1.0.3"
$previous = "$work\Patrick\Prerelease-1.0.3"
$open = $null
$prior = $null
try {
    $old = New-PatrickFolder "$previous\SharedCache\Assets"
    [IO.File]::WriteAllText("$old\old.txt",'legacy')
    $prior = Open-PatrickSharedCache "$previous\Test1" $navi
    $before = $prior.Runtime
    $nested = New-PatrickFolder "$before\pipelines\ab"
    [IO.File]::WriteAllText("$nested\sample",'preserved')
    [IO.File]::WriteAllText("$($prior.Static)\history",'old static')
    Save-PatrickWarmReceipt $prior $build Native @{Status='Observed';Made=5}
    try { Open-PatrickSharedCache "$parent\Release-rdna1" $navi; throw 'Busy previous cache imported.' }
    catch { if ($_.Exception.Message -notlike '*could not be locked*') { throw } }
    if (![IO.File]::Exists("$nested\sample")) { throw 'Locked cache changed.' }
    $prior.Lease.Dispose()
    $junction = "$nested\redirected"
    [void](New-Item -ItemType Junction -Path $junction -Target $old)
    try {
        try { Open-PatrickSharedCache "$parent\Release-rdna1" $navi; throw 'Redirected entry accepted.' }
        catch { if ($_.Exception.Message -notlike '*Redirected cache entry*') { throw } }
        if (![IO.File]::Exists("$nested\sample")) { throw 'Failed migration moved cache.' }
    } finally {
        if ([IO.Directory]::Exists($junction)) { [IO.Directory]::Delete($junction) }
    }
    $open = Open-PatrickSharedCache "$parent\Release-rdna1" $navi
    if ($open.Runtime -ne "$parent\SharedCache\Patrick\42194f76da9e\v1\Runtime") { throw 'Wrong cache namespace.' }
    $runtime = $open.Runtime
    if ([IO.Directory]::Exists($before) -or [IO.File]::ReadAllText("$runtime\pipelines\ab\sample") -cne 'preserved' -or
        [IO.File]::ReadAllText("$($prior.Static)\history") -cne 'old static' -or
        [IO.File]::Exists("$($open.Static)\history") -or !(Get-PatrickWarmReceipt $prior $build Native)) {
        throw 'Migration moved more or less than the old Runtime folder.'
    }
    # If the older build is run again, its cache must stay separate.
    [void](New-PatrickFolder $before)
    [IO.File]::WriteAllText("$before\sample",'second cache')
    [IO.File]::WriteAllText("$runtime\sample",'shared')
    if (Get-PatrickWarmReceipt $open $build Native) { throw 'New cache claims a preload.' }
    Save-PatrickWarmReceipt $open $build Native @{Status='Running'}
    Save-PatrickWarmReceipt $open $build Native @{Status='Observed';Made=4}
    if (Get-PatrickWarmReceipt $open $build Quality) { throw 'Preload leaked to another scale.' }
    try { Open-PatrickSharedCache "$parent\Release-rdna1" $navi; throw 'Duplicate session accepted.' }
    catch { if ($_.Exception.Message -notlike '*Another Patrick*') { throw } }
    $open.Lease.Dispose()
    $open = Open-PatrickSharedCache "$parent\Release-rdna1" $navi
    if ($open.Runtime -ne $runtime -or [IO.File]::ReadAllText("$runtime\sample") -cne 'shared' -or
        [IO.File]::ReadAllText("$before\sample") -cne 'second cache' -or
        [IO.File]::ReadAllText("$old\old.txt") -cne 'legacy' -or
        (Get-PatrickWarmReceipt $open $build Native).Result.Made -ne 4) { throw 'Shared cache continuity failed.' }
    $build.commit = 'b'*40
    if (Get-PatrickWarmReceipt $open $build Native) { throw 'Old preload leaked to another build.' }
    $open.Lease.Dispose()
    $prior = Open-PatrickSharedCache "$previous\Test1" $navi stock_s
    [IO.File]::WriteAllText("$($prior.Runtime)\sample",'different identity')
    $prior.Lease.Dispose()
    Write-PatrickState "$($prior.Base)\identity.json" @{Scope='other';Schema=1}
    $open = Open-PatrickSharedCache "$parent\Release-stock_s" $navi stock_s
    if ([IO.File]::Exists("$($open.Runtime)\sample") -or
        [IO.File]::ReadAllText("$($prior.Runtime)\sample") -cne 'different identity') { throw 'Imported an incompatible cache.' }
    $open.Lease.Dispose()
    $navi.commit = $navi.commit.Substring(0,12) + ('0'*28)
    try { Open-PatrickSharedCache "$parent\Release-rdna1" $navi; throw 'Prefix collision accepted.' }
    catch { if ($_.Exception.Message -notlike '*Incompatible Patrick*') { throw } }
    if ([IO.File]::ReadAllText("$runtime\sample") -cne 'shared') { throw 'Damaged cache overwritten.' }
    Write-Host 'Passed cache migration, continuity, preload receipts, leases, stale identity and legacy isolation.'
} finally {
    if ($open) { $open.Lease.Dispose() }
    if ($prior) { $prior.Lease.Dispose() }
    if ([IO.Directory]::Exists($work)) { Remove-Item -LiteralPath $work -Recurse -Force }
}
