# The caller holds the Patrick launch mutex. The previous cache stays usable
# until the user starts the next test. Never trust a filename as a cache hit.
function Get-PatrickSeed19([string]$GameExe) {
    $pin=Get-Content -LiteralPath "$PSScriptRoot\..\test18\build.json" -Raw | ConvertFrom-Json
    if ($pin.generation -ne 18 -or $pin.kind -ne 'Unified' -or
        $pin.commit -cnotmatch '^[a-f0-9]{40}$') { throw 'Unexpected Test 18 cache source.' }
    $leaf=$pin.commit.Substring(0,12)+'-PatrickUnified'
    $parent=Join-Path (Get-TestCacheRoot 18) $leaf
    $tag=Join-Path $parent '.patrick-cache'
    Assert-PlainPath $tag
    if (![IO.File]::Exists($tag) -or [IO.File]::ReadAllText($tag) -cne "Patrick-102-T18/$leaf") { return }
    $source=Get-PatrickGeneration $parent
    if (!$source) { return }
    $record=[IO.File]::ReadAllLines("$source\patrick-preload.txt")
    if ($record -cnotcontains 'Trial=PatrickUnified' -or $record -cnotcontains 'ExitCode=0') { return }
    $index=Join-Path $source 'patrick-index17.txt'
    Assert-PlainPath $index
    if (![IO.File]::Exists($index)) { return }
    $reader=[IO.File]::OpenText($index)
    try { $header=$reader.ReadLine() } finally { $reader.Dispose() }
    # Compare with the donor build, never stamp the new inventory as ready
    # just because the same game, profile and driver were found.
    $donorInputs=Get-PatrickInputs17 $GameExe $pin.commit
    if (!$header -or !$header.StartsWith("Patrick17/2 $($donorInputs.Inputs)/",[StringComparison]::Ordinal)) {
        Write-Host 'Test 18 inputs or driver changed. Keeping its cache separate.'
        return
    }
    foreach ($entry in 'shaders','PatrickLayouts16','pipelines\blobs','patrick-variants.csv','patrick-pairs16.csv') {
        Assert-PlainPath "$source\$entry"
    }
    $source
}

function Initialize-PatrickSeed19([string]$Target,[string]$Source,[string]$Runtime,
    [int]$Destination=19,[int]$FromTest=18,[switch]$NoReplay,[switch]$KeepHistory) {
    if (!$Source) { return }
    Assert-PlainPath $Target
    Assert-PlainPath $Source
    if (!('Patrick.Test19.Seed' -as [type])) { Add-Type -Path "$PSScriptRoot\Seed.cs" -ErrorAction Stop }
    $time=[Diagnostics.Stopwatch]::StartNew()
    $progress=[Action[int,int,long]]{
        param($i,$count,$done)
        if ($count -gt 0 -and ($i -eq 1 -or $i -eq $count -or $time.ElapsedMilliseconds -ge 200)) {
            Write-Progress -Id 44 -Activity $activity -Status "$done files    $i / $count folders" -PercentComplete (100*$i/$count)
            $time.Restart()
        }
    }
    $activity="Matching Test $FromTest shaders and mesh layouts before compilation"
    Write-Host $activity -ForegroundColor Cyan
    try {
        if ($FromTest -eq 17 -and $Destination -eq 18) {
            $expected=Join-Path $Target 'patrick-index17.txt'
            Assert-PlainPath $expected
            $links=[Patrick.Test19.Seed]::LinkRequired($Source,$Target,$progress,$expected)
        } else { $links=[Patrick.Test19.Seed]::Link($Source,$Target,$progress) }
    }
    finally { Write-Progress -Id 44 -Activity $activity -Completed }
    Write-Host ("Linked candidates    Shaders {0}    Layouts {1}    Existing {2}    Skipped {3}    Shared {4:N1} MiB" -f
        $links.Shaders,$links.Assets,$links.Existing,$links.Skipped,($links.Bytes/1MB))
    # These two files are mutable metadata, never hard-link them. The driver
    # hint is checksum-checked below and native warmup probes the driver again.
    $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($Source)
    if ($bucket) {
        Assert-PlainPath "$Target\shaders"
        [void][IO.Directory]::CreateDirectory("$Target\shaders")
        $manifest="shaders\warmed-pipelines-v1-$bucket.bin"
        Assert-PlainPath "$Target\$manifest"
        if (![IO.File]::Exists("$Target\$manifest") -and
            [IO.Directory]::GetFiles("$Target\shaders",'warmed-pipelines-v1-*.bin').Length -eq 0) {
            [IO.File]::Copy("$Source\$manifest","$Target\$manifest",$false)
        }
    }
    $history="$Target\patrick-variants.csv"
    Assert-PlainPath $history
    if (!$KeepHistory -and ![IO.File]::Exists($history) -and [IO.File]::Exists("$Source\patrick-variants.csv") -and
        [IO.FileInfo]::new("$Source\patrick-variants.csv").Length -le 8MB) {
        $ids=[string[]]@([IO.File]::ReadLines("$Source\patrick-variants.csv") | Where-Object { $_ -cmatch '^[0-9a-f]{64},[0-3]$' })
        if ($ids.Count) { [IO.File]::WriteAllLines($history,$ids,[Text.Encoding]::ASCII) }
    }
    $moved=0L; $bytes=0L; $existing=0L; $skipped=0L; $match=0
    if ($bucket -and [Patrick.Test17.CacheIndex]::DriverBucket($Target) -ceq $bucket) {
        $match=1
        $activity='Moving matching driver pipelines before compilation'
        Assert-PlainPath "$Target\pipelines\blobs"
        try { $transfer=[Patrick.Test17.CacheIndex]::MovePipelines($Source,$Target,$bucket,$progress) }
        finally { Write-Progress -Id 44 -Activity $activity -Completed }
        $moved=$transfer.Moved; $bytes=$transfer.Bytes; $existing=$transfer.Existing; $skipped=$transfer.Skipped
        # The donor's current game/driver stamp has already matched. Refuse
        # partial histories, collisions and cross-session mixing.
        if (!$NoReplay) { Move-PatrickReplay18 $Source $Target }
    }
    # The verifier checks key-bound digests before use. Removing a broken
    # destination link cannot delete the original. Native misses rebuild it.
    # The Test 18 caller batches verification after scanning all donors.
    if ($Destination -eq 18) {
        return [pscustomobject]@{ Moved=$moved; Bytes=$bytes; Existing=$existing; Skipped=$skipped
            Shaders=$links.Shaders; Layouts=$links.Assets; DriverMatch=$match }
    }
    $checked=Invoke-PatrickCheck17 $Runtime $Target
    Write-Host "Before compilation    Pipelines moved $moved    Existing $existing    Damaged entries discarded $($checked.Bad)"
    $audit=Join-Path $Target 'patrick-cache17.txt'
    Assert-PlainPath $audit
    @("Migration=Checked","MatchingFolders=$match","PipelinesMoved=$moved","PipelineBytesMoved=$bytes",
        "AlreadyPresent=$existing","Skipped=$skipped","LinkedShaders=$($links.Shaders)","LinkedLayouts=$($links.Assets)",
        "SharedBytes=$($links.Bytes)","SeedBad=$($checked.Bad)") | Set-Content -LiteralPath $audit -Encoding Ascii
}

function Import-PatrickHistory19([string]$Root,[string]$Source) {
    $dest=Join-Path $Root 'observed16.csv'
    Assert-PlainPath $dest
    if ([IO.File]::Exists($dest)) { return }
    $parent=Split-Path $Source -Parent
    $rows=@(Read-PatrickPairs16 "$parent\observed16.csv" 19)
    if (!$rows.Count) { $rows=@(Read-PatrickPairs16 "$Source\patrick-pairs16.csv" 19) }
    if ($rows.Count) { [IO.File]::WriteAllLines($dest,[string[]]$rows,[Text.Encoding]::ASCII) }
}
