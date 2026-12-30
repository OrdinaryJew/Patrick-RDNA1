# The normal launcher holds the cache mutex and verifies the active game,
# driver and required cache keys before this supplemental replay check.
# The receipt binds a completed shader index to its exact stream and variant
# history. Never trust an input path or shader filename supplied in a receipt.
function Get-PatrickProof29([string]$Cache,$Pin,$Inputs) {
    $history=Get-PatrickReplay28 $Cache
    if (!$Inputs.DriverKnown -or !$history.Version) { return }
    $warm=[Patrick.Test17.CacheIndex]::DriverBucket($Cache)
    $frozen=Join-Path $Cache 'patrick-preload.txt'
    $variants=Join-Path $Cache 'patrick-variants.csv'
    foreach ($path in $frozen,$variants) { Assert-PlainPath $path }
    if (![IO.File]::Exists($frozen)) { return }
    $base=(Get-FileHash -LiteralPath $frozen -Algorithm SHA256).Hash
    $variantHash='-'
    if ([IO.File]::Exists($variants)) {
        if ([IO.FileInfo]::new($variants).Length -gt 16MB) { throw 'Shader variant history is too large.' }
        $variantHash=(Get-FileHash -LiteralPath $variants -Algorithm SHA256).Hash
    }
    # Only the audited, compatible shader family can import the earlier
    # proof. Direct vertex pipelines have separate keys at runtime.
    if ($Pin.cachePrefix -cne '3edca40b7952') { throw 'Unrecognized shader cache family.' }
    $abi="PatrickReplay29/1 $($Pin.cachePrefix) $($Inputs.Inputs) $warm"
    $alg=[Security.Cryptography.SHA256]::Create()
    try { $key=[BitConverter]::ToString($alg.ComputeHash([Text.Encoding]::UTF8.GetBytes($abi))).Replace('-','').ToLowerInvariant() }
    finally { $alg.Dispose() }
    $previous='8c593e3633c8264bff10f7f1cf4b171a3ef636290bf5eb07cfdb83e99211f2c4'
    # Keep the ledger key. A versioned suffix marks completion of the
    # compiler change independently from variant/history updates.
    $revision=if ($Pin.generation -ge 40) { ' C40' } elseif ($Pin.generation -ge 39) { ' C39' } elseif ($Pin.generation -ge 37) { ' C37' } elseif ($Pin.generation -ge 36) { ' C36' } elseif ($Pin.generation -ge 33) { ' C33' } elseif ($Pin.generation -ge 32) { ' C32' } else { '' }
    [pscustomobject]@{
        Key=$key
        Identity="PatrickReplay29/1 $key $($history.Version) $variantHash$revision"
        Compatible="PatrickReplay28/1 $previous $($Inputs.Inputs) $warm $base $($history.Version)"
    }
}

function Get-PatrickReplayMode29([string]$Cache,$Proof) {
    $receipt="$Cache\patrick-replay29.txt"
    $index="$Cache\patrick-replay29.bin"
    $legacy="$Cache\patrick-replay28.txt"
    foreach ($path in $receipt,$index,$legacy) { Assert-PlainPath $path }
    if ([IO.File]::Exists($receipt) -and [IO.FileInfo]::new($receipt).Length -le 2048 -and
        [IO.File]::Exists($index) -and [IO.FileInfo]::new($index).Length -ge 141 -and
        [IO.FileInfo]::new($index).Length -le 18500104) {
        $value=[IO.File]::ReadAllText($receipt)
        if ($value -cmatch '\APatrickReplay29/1 ([a-f0-9]{64}) \d+-\d+ (?:-|[A-F0-9]{64})(?: (?:C3[23679]|C40))? ([A-F0-9]{64})\z' -and
            $Matches[1] -ceq $Proof.Key -and $Matches[2] -ceq (Get-FileHash -LiteralPath $index -Algorithm SHA256).Hash) {
            if ($value -ceq "$($Proof.Identity) $($Matches[2])") { return 'ready' }
            return 'delta'
        }
    }
    if ([IO.File]::Exists($legacy) -and [IO.FileInfo]::new($legacy).Length -le 2048 -and
        [IO.File]::ReadAllText($legacy) -ceq $Proof.Compatible) { return 'seed' }
    return 'cold'
}

function Test-PatrickReplayProof29([string]$Cache,$Identity) {
    return ($Identity -and (Get-PatrickReplayMode29 $Cache $Identity) -ceq 'ready')
}

function Show-PatrickReplay29([string]$Cache) {
    $history=Get-PatrickReplay28 $Cache
    Write-Host "Recorded shaders present    $($history.Shaders)    Pipeline history present    $($history.Pipelines)"
    if (!$history.Complete) {
        Write-Warning 'Replay history is incomplete. Keeping cached shaders. The game will record missing descriptions during play.'
    } elseif (!$history.Version) {
        Write-Warning 'Recorded shaders exceed the offline scanner limit. The game will load them directly.'
    }
}

function New-PatrickReplayPlan29([string]$Cache,[string]$Runtime,[string]$Mode,[string]$Key,[switch]$Refresh32,[switch]$Subset39) {
    $proc=[Diagnostics.Process]::new()
    $proc.StartInfo.FileName=Join-Path $Runtime 'vodka.exe'
    $proc.StartInfo.WorkingDirectory=$Runtime
    $proc.StartInfo.Arguments='patrick-check-cache "'+$Cache+'"'
    $proc.StartInfo.UseShellExecute=$false
    $proc.StartInfo.CreateNoWindow=$true
    $proc.StartInfo.EnvironmentVariables.Remove('PATRICK_RETIRE_VERIFY28')
    $proc.StartInfo.EnvironmentVariables.Remove('PATRICK_CHECK_DELTA28')
    $proc.StartInfo.EnvironmentVariables.Remove('PATRICK_REPLAY32_TARGETS')
    $proc.StartInfo.EnvironmentVariables.Remove('PATRICK_REFRESH39')
    if ($Refresh32 -and $Subset39) { $proc.StartInfo.EnvironmentVariables['PATRICK_REFRESH39']='1' }
    if ($Refresh32) { $proc.StartInfo.EnvironmentVariables['PATRICK_REPLAY32_TARGETS']='1' }
    $proc.StartInfo.EnvironmentVariables['PATRICK_REPLAY29_PLAN']=$Mode+':'+$Key
    $proc.StartInfo.RedirectStandardOutput=$true
    $proc.StartInfo.RedirectStandardError=$true
    $started=$false
    try {
        $started=$proc.Start()
        if (!$started) { throw 'Unable to start shader selection.' }
        $stderr=$proc.StandardError.ReadToEndAsync()
        $stdout=$proc.StandardOutput.ReadToEndAsync()
        $proc.WaitForExit()
        $lines=@($stdout.Result -split '\r?\n' -cmatch '^PATRICK_')
        if ($proc.ExitCode -ne 0 -or $lines.Count -ne 1 -or
            $lines[0] -cnotmatch '^PATRICK_REPLAY29 (\d{1,6}) (\d{1,6}) (\d{1,6}) (\d{1,6}) (\d{1,6}) (\d{1,6})$') {
            throw "Incomplete shader selection. Prior history kept. $($stderr.Result)"
        }
        $seen=[int]$Matches[1]; $adopted=[int]$Matches[2]; $reused=[int]$Matches[3]
        $added=[int]$Matches[4]; $variants=[int]$Matches[5]; $queued=[int]$Matches[6]
        $saved=[IO.FileInfo]::new("$Runtime\replay29-ledger.bin")
        if (!$seen -or $seen -gt 500000 -or $seen -ne ($adopted+$reused+$queued) -or $queued -ne ($added+$variants) -or
            ($Mode -eq 'seed' -and ($adopted+$variants -ne $seen -or $added -or (!$Refresh32 -and $variants))) -or ($Mode -ne 'seed' -and $adopted) -or
            ($Mode -eq 'cold' -and $added -ne $seen) -or !$saved.Exists -or
            $saved.Length -lt (104+37*$seen) -or $saved.Length -gt 18500104 -or (($saved.Length-104)%37) -or
            [IO.File]::Exists("$Runtime\replay29-input.bin") -ne [bool]$queued) {
            throw 'Invalid shader selection totals. Prior history kept.'
        }
        Write-Host "Shader history    Adopted $adopted    Reused $reused    New $added    Changed variants $variants    Queued $queued"
        return $queued
    } finally {
        if ($started -and !$proc.HasExited) { $proc.Kill(); $proc.WaitForExit() }
        $proc.Dispose()
    }
}

function Set-PatrickReplayFile29([string]$Path,[string]$Source) {
    Assert-PlainPath $Path
    Assert-PlainPath $Source
    # Publish each file atomically. An interruption between renames leaves
    # the prior receipt's digest incompatible, never a falsely warm cache.
    if ([IO.File]::Exists($Path)) {
        $backup="$Source.previous"
        Assert-PlainPath $backup
        [IO.File]::Replace($Source,$Path,$backup)
        [IO.File]::Delete($backup)
    } else { [IO.File]::Move($Source,$Path) }
}

function Invoke-PatrickReplay29([string]$Cache,[string]$Runtime,[string]$Repo,[string]$GameExe,[string]$Data,$Pin,$Inputs) {
    $identity=Get-PatrickProof29 $Cache $Pin $Inputs
    if (!$identity) { return }
    $mode=Get-PatrickReplayMode29 $Cache $identity
    if ($mode -eq 'ready') { return }
    $refresh32=$false; $subset39=$false
    if ($Pin.generation -ge 32 -and $mode -in 'seed','delta') {
        # Mode delta already verified the prior receipt and ledger checksum.
        $expected=if ($Pin.generation -ge 40) { ' C40 ' } elseif ($Pin.generation -ge 39) { ' C39 ' } elseif ($Pin.generation -ge 37) { ' C37 ' } elseif ($Pin.generation -ge 36) { ' C36 ' } elseif ($Pin.generation -ge 33) { ' C33 ' } else { ' C32 ' }
        $refresh32=$mode -eq 'seed' -or [IO.File]::ReadAllText("$Cache\patrick-replay29.txt") -cnotmatch ($expected+'[A-F0-9]{64}\z')
    }
    if ($refresh32 -and $Pin.generation -in 39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62 -and $mode -eq 'delta') {
        $subset39=[IO.File]::ReadAllText("$Cache\patrick-replay29.txt") -cmatch $(if ($Pin.generation -ge 40) { ' (?:C37|C39) [A-F0-9]{64}\z' } else { ' C37 [A-F0-9]{64}\z' })
    }
    if ($subset39) { Write-Host 'Compatible compute history. Refreshing eight target programs plus changed records.' }
    elseif ($refresh32) { Write-Host 'Checking only the selected compiler targets and new or changed records.' }
    elseif ($mode -eq 'seed') { Write-Host 'Indexing compatible shader history once. No translation required.' }
    elseif ($mode -eq 'cold') { Write-Host 'No compatible shader receipt. Preparing the recorded shader set once.' }
    else { Write-Host 'Selecting new shader records and changed variants.' }
    $stamp=Get-PatrickStamp17 $Cache $Inputs
    $index="$Cache\patrick-index17.txt"
    $ledger="$Runtime\replay29-ledger.bin"
    $subset="$Runtime\replay29-input.bin"
    $record="$Runtime\replay29-receipt.txt"
    Assert-PlainPath $index
    Assert-PlainPath "$Runtime\vodka.exe"
    foreach ($path in $ledger,$subset,$record) {
        Assert-PlainPath $path
        if (Test-Path -LiteralPath $path) { throw 'Expected a fresh shader selection folder.' }
    }
    try {
        $count=New-PatrickReplayPlan29 $Cache $Runtime $mode $identity.Key -Refresh32:$refresh32 -Subset39:$subset39
        if ($count) {
            [void][IO.Directory]::CreateDirectory($Data)
            [void][IO.Directory]::CreateDirectory("$Runtime\Preload17")
            $args29=@{RuntimeRoot=$Runtime; GameExe=$GameExe; ReleaseUserDataRoot=$Data; Trial='PatrickUnified'
                TestCache=$Cache; ProfileGpu=$true; DisplayMode='borderless'; Tuning='Release'}
            $global:LASTEXITCODE=0
            & "$Repo\Run-Patrick-Test16.ps1" @args29 -PrepareShaders -Repair17 -Replay29
            $path=Join-Path $Runtime 'replay28-output.txt'
            Assert-PlainPath $path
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
            if ($count -ne $total -or $ok+$skips -ne $total -or $hits+$misses -lt $ok) {
                throw 'Replay totals do not match selected shader records.'
            }
            if ($misses) {
                $fresh=[Patrick.Test17.CacheIndex]::Scan($Cache,$false)
                $delta=$fresh.Compare28($index,$stamp)
                if (!$delta -or $delta.Missing -or $fresh.Invalid -or !$delta.Check.Count) {
                    throw 'Could not verify newly written keys. The previous inventory was retained.'
                }
                $check=Invoke-PatrickDelta28 $Runtime $Cache $delta
                if ($check.Bad -or $check.Repair) { throw 'Failed validating new keys. Choose 1 to repair the cache.' }
                if ($stamp -cne (Get-PatrickStamp17 $Cache $Inputs)) { throw 'Preparation inputs changed during verification.' }
                $fresh.Save($index,$stamp)
            }
        }
        $after=Get-PatrickProof29 $Cache $Pin $Inputs
        if (!$after -or $identity.Identity -cne $after.Identity -or $stamp -cne (Get-PatrickStamp17 $Cache $Inputs)) {
            throw 'Shader or variant history changed during verification. Retry option 1.'
        }
        $hash=(Get-FileHash -LiteralPath $ledger -Algorithm SHA256).Hash
        [IO.File]::WriteAllText($record,"$($identity.Identity) $hash",[Text.Encoding]::ASCII)
        Set-PatrickReplayFile29 "$Cache\patrick-replay29.bin" $ledger
        Set-PatrickReplayFile29 "$Cache\patrick-replay29.txt" $record
    } finally {
        foreach ($temp in $ledger,$subset,$record) {
            if ([IO.File]::Exists($temp)) { Assert-PlainPath $temp; [IO.File]::Delete($temp) }
        }
    }
}

function Show-PatrickStartup29($Row,[string]$Cache,$Pin,$Inputs) {
    if ($Row.DriverCheckpoint -ne 'Startup') { return }
    foreach ($key in 'Startup_shader_hits','Startup_shader_misses','Startup_loaded_with_blob','Startup_made_without') {
        if ($Row.$key -notmatch '^\d{1,12}$') { return }
    }
    Write-Host "Game startup    Shader hits $($Row.Startup_shader_hits)    Shader misses $($Row.Startup_shader_misses)" -ForegroundColor Cyan
    Write-Host "Driver pipelines    Loaded from disk $($Row.Startup_loaded_with_blob)    Built without a blob $($Row.Startup_made_without)"
    if ($Row.Startup_shader_store_failures -match '^[1-9]' -or $Row.Startup_write_failed -match '^[1-9]') {
        Write-Warning 'The driver or shader cache reported write failures. Check free space and directory access.'
    }
    # A completed drive may add more records. Never advance a verification
    # cursor using aggregate hit/miss counters in place of a per-record proof.
}
