# Shared Test 18/19 transfer helpers. The caller checks both game/driver
# stamps and holds the launch mutex through verification and publication.
function Initialize-PatrickSeed19([string]$Target,[string]$Source,[string]$Runtime,
    [int]$Destination=19,[int]$FromTest=18,[string]$RequiredIndex,[switch]$NoReplay,[switch]$KeepHistory) {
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
        if ($FromTest -eq $Destination -or ($FromTest -eq 19 -and $Destination -eq 20) -or ($FromTest -eq 20 -and $Destination -eq 21) -or ($FromTest -eq 21 -and $Destination -eq 22) -or ($FromTest -eq 22 -and $Destination -eq 23) -or ($FromTest -eq 23 -and $Destination -eq 24)) {
            $links=[Patrick.Test19.Seed]::Link($Source,$Target,$progress)
        } elseif ($RequiredIndex) {
            # A new translator changes source keys. Restrict old records to
            # exact destination requirements, even on a partially repaired cache.
            $links=[Patrick.Test19.Seed]::LinkRequired($Source,$Target,$progress,$RequiredIndex)
        } else {
            $links=[Patrick.Test19.Transfer]::new()
            Write-Host 'New translator. Reusing compatible driver data and history only.'
        }
    }
    finally { Write-Progress -Id 44 -Activity $activity -Completed }
    Write-Host ("Linked candidates    Shaders {0}    Layouts {1}    Existing {2}    Skipped {3}    Shared {4:N1} MiB" -f
        $links.Shaders,$links.Assets,$links.Existing,$links.Skipped,($links.Bytes/1MB))
    # These two files are mutable metadata, never hard-link them. The driver
    # hint is checksum-checked below and native warmup probes the driver again.
    $warmCopied=$false
    $bucket=[Patrick.Test17.CacheIndex]::DriverBucket($Source)
    if ($bucket) {
        Assert-PlainPath "$Target\shaders"
        [void][IO.Directory]::CreateDirectory("$Target\shaders")
        $manifest="shaders\warmed-pipelines-v1-$bucket.bin"
        Assert-PlainPath "$Target\$manifest"
        if (![IO.File]::Exists("$Target\$manifest") -and
            [IO.Directory]::GetFiles("$Target\shaders",'warmed-pipelines-v1-*.bin').Length -eq 0) {
            [IO.File]::Copy("$Source\$manifest","$Target\$manifest",$false)
            $warmCopied=$true
        }
    }
    $history="$Target\patrick-variants.csv"
    Assert-PlainPath $history
    if (!$KeepHistory -and ![IO.File]::Exists($history) -and [IO.File]::Exists("$Source\patrick-variants.csv") -and
        [IO.FileInfo]::new("$Source\patrick-variants.csv").Length -le 8MB) {
        $ids=[string[]]@([IO.File]::ReadLines("$Source\patrick-variants.csv") | Where-Object { $_ -cmatch '^[0-9a-f]{64},[0-3]$' })
        if ($ids.Count) { [IO.File]::WriteAllLines($history,$ids,[Text.Encoding]::ASCII) }
    }
    $moved=0L; $bytes=0L; $existing=$links.Existing; $skipped=$links.Skipped; $match=0
    if ($bucket -and [Patrick.Test17.CacheIndex]::DriverBucket($Target) -ceq $bucket) {
        $match=1
        $activity='Staging matching driver pipelines before compilation'
        Assert-PlainPath "$Target\pipelines\blobs"
        try { $transfer=[Patrick.Test19.Seed]::StagePipelines($Source,$Target,$progress) }
        finally { Write-Progress -Id 44 -Activity $activity -Completed }
        $moved=$transfer.Moved; $bytes=$transfer.Bytes; $existing+=$transfer.Existing; $skipped+=$transfer.Skipped
        # The donor's current game/driver stamp has already matched. Refuse
        # partial histories, collisions and cross-session mixing.
        if (!$NoReplay) { Move-PatrickReplay18 $Source $Target }
    }
    # Verify the target once across all donors. Only the shared completion
    # step can remove the old shader, asset and driver blob names.
    return [pscustomobject]@{ Moved=$moved; Bytes=$bytes; Existing=$existing; Skipped=$skipped
        Shaders=$links.Shaders; Layouts=$links.Assets; DriverMatch=$match; WarmCopied=$warmCopied }
}

function Import-PatrickHistory19([string]$Root,[string]$Source,[ValidateSet(18,19,20,21,22,23,24)][int]$Version=19) {
    $dest=Join-Path $Root 'observed16.csv'
    Assert-PlainPath $dest
    if ([IO.File]::Exists($dest)) { return }
    $parent=Split-Path $Source -Parent
    $rows=@(Read-PatrickPairs16 "$parent\observed16.csv" $Version)
    if (!$rows.Count) { $rows=@(Read-PatrickPairs16 "$Source\patrick-pairs16.csv" $Version) }
    if ($rows.Count) { [IO.File]::WriteAllLines($dest,[string[]]$rows,[Text.Encoding]::ASCII) }
}
