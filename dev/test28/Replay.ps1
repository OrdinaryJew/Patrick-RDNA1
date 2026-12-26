# All calls occur under the launch mutex. The launcher selects an inventory
# before reading any proof. No path ever comes from a saved receipt.
function Get-PatrickProof28([string]$Cache,$Pin,$Inputs) {
    $history=Get-PatrickReplay28 $Cache
    if (!$Inputs.DriverKnown -or !$history.Version) { return }
    $warm=[Patrick.Test17.CacheIndex]::DriverBucket($Cache)
    $frozen=Join-Path $Cache 'patrick-preload.txt'
    Assert-PlainPath $frozen
    if (![IO.File]::Exists($frozen)) { return }
    $base=(Get-FileHash -LiteralPath $frozen -Algorithm SHA256).Hash
    return "PatrickReplay28/1 $($Pin.exe_sha256) $($Inputs.Inputs) $warm $base $($history.Version)"
}

function Test-PatrickReplayProof28([string]$Cache,[string]$Identity) {
    $proof=Join-Path $Cache 'patrick-replay28.txt'
    Assert-PlainPath $proof
    return ($Identity -and [IO.File]::Exists($proof) -and [IO.FileInfo]::new($proof).Length -le 2048 -and
        [IO.File]::ReadAllText($proof) -ceq $Identity)
}

function Set-PatrickReplayProof28([string]$Cache,[string]$Identity) {
    if (!$Identity) { return }
    $proof=Join-Path $Cache 'patrick-replay28.txt'
    Assert-PlainPath $proof
    $tmp=Join-Path $Cache ('replay28-'+[guid]::NewGuid().ToString('N')+'.tmp')
    try {
        [IO.File]::WriteAllText($tmp,$Identity,[Text.Encoding]::ASCII)
        if ([IO.File]::Exists($proof)) { [IO.File]::Replace($tmp,$proof,"$tmp.previous"); [IO.File]::Delete("$tmp.previous") }
        else { [IO.File]::Move($tmp,$proof) }
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}

function Show-PatrickReplay28([string]$Cache) {
    $history=Get-PatrickReplay28 $Cache
    Write-Host "Recorded shaders present    $($history.Shaders)    Pipeline history present    $($history.Pipelines)"
    if (!$history.Complete) {
        Write-Warning 'Replay history is incomplete. Keeping cached shaders. The game must record missing pipeline descriptions during play.'
    } elseif (!$history.Version) {
        Write-Warning 'Recorded shaders exceed the offline scanner limit. The game will load them directly.'
    }
}

function Invoke-PatrickReplay28([string]$Cache,[string]$Runtime,[string]$Repo,[string]$GameExe,[string]$Data,$Pin,$Inputs) {
    $identity=Get-PatrickProof28 $Cache $Pin $Inputs
    if (!$identity -or (Test-PatrickReplayProof28 $Cache $identity)) { return }
    $stamp=Get-PatrickStamp17 $Cache $Inputs
    $index=Join-Path $Cache 'patrick-index17.txt'
    Assert-PlainPath $index
    [void][IO.Directory]::CreateDirectory($Data)
    [void][IO.Directory]::CreateDirectory("$Runtime\Preload17")
    $args28=@{RuntimeRoot=$Runtime; GameExe=$GameExe; ReleaseUserDataRoot=$Data; Trial='PatrickUnified'
        TestCache=$Cache; ProfileGpu=$true; DisplayMode='borderless'; Tuning='Release'}
    $global:LASTEXITCODE=0
    & "$Repo\Run-Patrick-Test16.ps1" @args28 -PrepareShaders -Repair17 -Replay28
    $path=Join-Path $Runtime 'replay28-output.txt'
    if ($global:LASTEXITCODE -or ![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 8MB) {
        throw 'Shader history check did not complete. Keeping the previous cache.'
    }
    $rows=[IO.File]::ReadAllLines($path)
    $totals=@($rows -cmatch '^prepared\s+')
    if ($rows -cnotcontains 'Trial=PatrickUnified' -or $rows -cnotcontains 'ExitCode=0' -or
        $totals.Count -ne 1 -or $totals[0] -cnotmatch '^prepared\s+([1-9]\d*)/([1-9]\d*) shaders \((\d+) cached, (\d+) newly translated, 0 pipelines, (\d+) skipped\)$') {
        throw 'Invalid recorded shader summary. No verification receipt saved.'
    }
    $ok=[long]$Matches[1]; $total=[long]$Matches[2]; $hits=[long]$Matches[3]; $misses=[long]$Matches[4]; $skips=[long]$Matches[5]
    if ($ok+$skips -ne $total -or $hits+$misses -lt $ok -or $identity -cne (Get-PatrickProof28 $Cache $Pin $Inputs) -or
        $stamp -cne (Get-PatrickStamp17 $Cache $Inputs)) { throw 'Replay inputs or totals changed during verification.' }
    if ($misses) {
        $fresh=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
        $delta=$fresh.Compare28($index,$stamp)
        if (!$delta -or $delta.Missing -or $fresh.Invalid -or !$delta.Check.Count) {
            throw 'Could not verify all newly written keys. The existing inventory was retained.'
        }
        $proof=Invoke-PatrickDelta28 $Runtime $Cache $delta
        if ($proof.Bad -or $proof.Repair) { throw 'Failed validating new keys. Choose 1 to repair the cache.' }
        $fresh.Save($index,$stamp)
    }
    Set-PatrickReplayProof28 $Cache $identity
}

function Show-PatrickStartup28($Row,[string]$Cache,$Pin,$Inputs) {
    if ($Row.DriverCheckpoint -ne 'Startup') { return }
    foreach ($key in 'Startup_shader_hits','Startup_shader_misses','Startup_loaded_with_blob','Startup_made_without') {
        if ($Row.$key -notmatch '^\d{1,12}$') { return }
    }
    Write-Host "Game startup    Shader hits $($Row.Startup_shader_hits)    Shader misses $($Row.Startup_shader_misses)" -ForegroundColor Cyan
    Write-Host "Driver pipelines    Loaded from disk $($Row.Startup_loaded_with_blob)    Built without a blob $($Row.Startup_made_without)"
    if ($Row.Startup_shader_store_failures -match '^[1-9]' -or $Row.Startup_write_failed -match '^[1-9]') {
        Write-Warning 'The driver or shader cache reported write failures. Check free space and directory access.'
        return
    }
    if ($Row.Startup_shader_misses -eq '0' -and [long]$Row.Startup_shader_hits -gt 0 -and $Row.ReplayQueued -match '^[1-9]\d*$' -and
        $Row.ReplayDrawnOnly -eq 'false' -and $Row.ReplayQueued -eq $Row.ReplayListed -and $Row.without_a_stored_shader -eq '0' -and
        $Row.Startup_shader_store_failures -eq '0' -and $Row.Session_shader_misses -eq '0') {
        Set-PatrickReplayProof28 $Cache (Get-PatrickProof28 $Cache $Pin $Inputs)
    }
}
