# Cache scope survives test number and Patrick rebuilds. Navi owns adapter,
# driver, PIX, shader and pipeline validity. Never import the old runtime's data.
. "$PSScriptRoot\Storage.ps1"
function Write-PatrickState([string]$Path,$Value) {
    Assert-PlainPath $Path
    $tmp = "$Path.$([guid]::NewGuid().ToString('N')).part"
    try {
        [IO.File]::WriteAllText($tmp,($Value | ConvertTo-Json -Depth 6 -Compress))
        if ([IO.File]::Exists($Path)) {
            [IO.File]::Replace($tmp,$Path,[System.Management.Automation.Language.NullString]::Value)
        } else { [IO.File]::Move($tmp,$Path) }
    } finally { [IO.File]::Delete($tmp) }
}

function Open-PatrickSharedCache([string]$Root,$Navi) {
    if ($Navi.commit -cnotmatch '^[a-f0-9]{40}$' -or $Navi.sha256 -cnotmatch '^[a-f0-9]{64}$') {
        throw 'Invalid upstream cache identity.'
    }
    $parent = [IO.Directory]::GetParent([IO.Path]::GetFullPath($Root)).FullName
    $base = New-PatrickFolder "$parent\SharedCache\Navi\$($Navi.commit.Substring(0,12))\v1"
    $path = "$base\identity.json"
    $key = "7952987A/series-s/rdna1/$($Navi.commit)/$($Navi.sha256)/v1"
    Assert-PlainPath "$base\session.lock"
    try { $lease = [IO.File]::Open("$base\session.lock",'OpenOrCreate','ReadWrite','None') }
    catch { throw 'Another Patrick session is using the Navi shared cache, or its lock is unavailable.' }
    try {
        Assert-PlainPath $path
        if (![IO.File]::Exists($path)) {
            if (Get-ChildItem -LiteralPath $base -Force | Where-Object Name -ne 'session.lock') {
                throw "Unrecognized cache without identity at $base. No entries were imported."
            }
            Write-PatrickState $path ([ordered]@{Scope=$key; Schema=1})
        }
        if ([IO.FileInfo]::new($path).Length -gt 1024) { throw 'Invalid cache identity size.' }
        $meta = [IO.File]::ReadAllText($path) | ConvertFrom-Json
        if ($meta.Scope -cne $key -or $meta.Schema -ne 1) { throw 'Incompatible Navi cache. Existing data preserved.' }
        $cache = New-PatrickFolder "$base\Runtime"
        $static = New-PatrickFolder "$base\Static"
        foreach ($child in 'shaders','pipelines','pipelines\created-shaders.bin','pipelines\created-pipelines.bin') {
            Assert-PlainPath "$cache\$child"
        }
        [pscustomobject]@{
            Base=$base; Runtime=$cache; Static=$static; Lease=$lease
            Install=New-PatrickFolder "$base\Install"
        }
    } catch { $lease.Dispose(); throw }
}

function Get-PatrickWarmReceipt($Shared,$Build,[string]$Scale) {
    $path = "$($Shared.Base)\preload-$Scale.json"
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 16KB) { return }
    $value = [IO.File]::ReadAllText($path) | ConvertFrom-Json
    if ($value.Commit -ceq $Build.commit -and $value.Scale -ceq $Scale -and $value.Navi -ceq $Build.navi -and
        $value.Result.Status -cin 'Running','Observed','Unconfirmed','Incomplete','Failed') { return $value }
}

function Save-PatrickWarmReceipt($Shared,$Build,[string]$Scale,$Result) {
    $receipt = [ordered]@{
        Commit=$Build.commit; Navi=$Build.navi; Scale=$Scale; Utc=[datetime]::UtcNow.ToString('o')
        Result=$Result; Scope='Last preload attempt on this build and scale. A drive must confirm actual reuse.'
    }
    Write-PatrickState "$($Shared.Base)\preload-$Scale.json" $receipt
}

function Show-PatrickSharedCache($Shared,$Build,[string]$Scale) {
    try {
        $receipt = Get-PatrickWarmReceipt $Shared $Build $Scale
        $last = if ($receipt) { $receipt.Result.Status } else { 'No record' }
        if ($last -eq 'Running') { $last = 'Interrupted' }
        $cache = $Shared.Runtime
        $catalogs = @(foreach ($file in 'created-pipelines.bin','created-shaders.bin') {
            $info = [IO.FileInfo]::new("$cache\pipelines\$file")
            if ($info.Exists) { $info.Length }
        })
        $state = if ($catalogs.Count -eq 2 -and ($catalogs | Measure-Object -Minimum).Minimum -ge 13) {
            'Catalogues present'
        } else { 'New or incomplete' }
        Write-Host "  Navi shared cache    $state    Last preload    $last"
    } catch { Write-Warning 'Cache status unavailable.' }
}
