# Called once, after a successful option 1, including the warm early return.
# The launcher already verified the active manifest. Never feed filenames
# from a receipt to File.Delete or treat time since last use as obsolescence.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache,[Parameter(Mandatory)]$Inputs,[Parameter(Mandatory)]$Pin)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
. "$PSScriptRoot\..\test8\Cache.ps1"
. "$PSScriptRoot\..\test17\Cache.ps1"
. "$PSScriptRoot\..\test30\Shared.ps1"
. "$PSScriptRoot\Replay.ps1"

function Get-PreparedFingerprint42([string]$Path) {
    $index=Join-Path $Path 'patrick-index17.txt'
    $pre=Join-Path $Path 'patrick-preload.txt'
    foreach ($f in $index,$pre) {
        Assert-PlainPath $f
        if (![IO.File]::Exists($f)) { return }
    }
    if ([IO.FileInfo]::new($index).Length -gt 128MB -or [IO.FileInfo]::new($pre).Length -gt 8MB) { return }
    $reader=[IO.File]::OpenText($index)
    try {
        $head=$reader.ReadLine()
        $count=$reader.ReadLine()
    } finally { $reader.Dispose() }
    if ($count -cnotmatch '\A[1-9][0-9]{0,5}\z' -or [int]$count -lt 2 -or
        $head -cnotmatch '\APatrick17/2 ([A-Za-z0-9+/]{43}=)/[A-F0-9]{64}/[A-F0-9]{64}/(?:[A-F0-9]{64}|-)/(?:[A-F0-9]{64}|-)\z') { return }
    $finger=$Matches[1]
    $info=[pscustomobject]@{Inputs=$finger;DriverKnown=$true}
    $lines=[IO.File]::ReadAllLines($pre)
    if ($lines -ccontains 'Trial=PatrickUnified' -and $lines -ccontains 'ExitCode=0' -and
        $head -ceq ('Patrick17/2 '+(Get-PatrickStamp17 $Path $info))) { return $info }
}

# A driver change is separate from a game input change. Require independent
# prepared stamps, distinct warm buckets and verified, up-to-date replay
# receipts on both sides. A new driver with no gameplay history waits.
function Get-VerifiedDriver42([string]$Path,$Info) {
    foreach ($name in 'shaders','pipelines\blobs','patrick-retire28.txt') { Assert-PlainPath "$Path\$name" }
    if ([IO.File]::Exists("$Path\patrick-retire28.txt") -or !(Get-PatrickReplay28 $Path).Complete) { return }
    $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($Path)
    if (!$bucket) { return }
    $proof=Get-PatrickProof29 $Path $Pin $Info
    if (Test-PatrickReplayProof29 $Path $proof) { return $bucket }
}

$guard=[Threading.Mutex]::new($false,'Local\Patrick102Test1')
$owned=$false
try {
    try { $owned=$guard.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned=$true }
    if (!$owned -or (Get-Process vodka,Patrick -ErrorAction SilentlyContinue)) { throw 'Another Patrick process is active.' }
    if ($Pin.generation -ne 62 -or $Pin.cachePrefix -cne '3edca40b7952' -or !$Inputs.DriverKnown) {
        throw 'Missing game and driver identity.'
    }
    $parent=Get-PatrickSharedRoot30 $Pin.cachePrefix
    [void](Get-PatrickMarker30 $parent 30)
    if ([IO.File]::Exists("$parent.migrate") -or (Get-PatrickGeneration $parent) -ne $Cache -or
        (Get-PreparedFingerprint42 $Cache).Inputs -cne $Inputs.Inputs) { throw 'Unconfirmed active inventory.' }
    Initialize-PatrickIndex17
    if (!('Patrick.Test62.Cleanup' -as [type])) { Add-Type -Path "$PSScriptRoot\Cleanup.cs" -ErrorAction Stop }
    $clean=[Patrick.Test62.Cleanup]::new($Cache)
    $siblings=@([IO.Directory]::EnumerateDirectories($parent,'local-*') | Where-Object {
        $_ -ne $Cache -and [IO.Path]::GetFileName($_) -cmatch '\Alocal-[0-9a-f]{12}\z'
    })
    # Avoid a second ledger read on the usual single-generation warm path.
    $activeDriver=$null
    if ($siblings.Count -or [IO.File]::Exists("$Cache\patrick-replay28.txt")) {
        $activeDriver=Get-VerifiedDriver42 $Cache $Inputs
    }
    Write-Host 'SharedCache    Checking for obsolete artifacts and incomplete pipeline blobs.'
    $clean.Inspect([bool]$activeDriver)
    if ($activeDriver -and (Test-PatrickSharedOwner 30 $Inputs -Pipelines)) {
        foreach ($previous in $siblings) {
            Assert-PlainPath $previous
            $info=Get-PreparedFingerprint42 $previous
            if (!$info -or $info.Inputs -ceq $Inputs.Inputs) { continue }
            $driver=Get-VerifiedDriver42 $previous $info
            if ($driver -and $driver -cne $activeDriver) { $clean.InspectRetiredDriver($previous) }
        }
    }
    $clean.Commit()
    Write-Host ('SharedCache    Pipeline blobs checked {0:N0}    Obsolete files removed {1:N0} ({2:N1} MiB)    Deferred {3:N0}' -f
        $clean.Scanned,$clean.Removed,($clean.Bytes/1MB),$clean.Deferred) -ForegroundColor Green
} catch {
    Write-Warning "SharedCache cleanup deferred. $($_.Exception.Message)"
} finally {
    if ($owned) { $guard.ReleaseMutex() }
    $guard.Dispose()
}
