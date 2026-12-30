# During a generation the work list is frozen. Only exact ID pairs, never
# shader binaries or game paths, cross into the next local preparation.
# Leave space for 882/4096 built-in combinations on Test 16 or
# 4125/8192 on Test 17 or 5723/10240 on Test 18 and 5732/10240 on Tests 19 and 20. A later preload alone consumes new observations.
function Get-PatrickPairLimit([ValidateSet(16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version) {
    if ($Version -ge 19) { return 10240-5732 }
    if ($Version -eq 18) { return 10240-5723 }
    if ($Version -eq 17) { return 8192-4125 }
    return 4096-882
}
function Read-PatrickPairs16([string]$File,[ValidateSet(16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=16) {
    Assert-PlainPath $File
    if (!(Test-Path -LiteralPath $File -PathType Leaf)) { return }
    if ((Get-Item -LiteralPath $File).Length -gt 256KB) { throw 'Unexpected pair history size.' }
    [IO.File]::ReadLines($File) | Where-Object { $_ -cmatch '^[a-f0-9]{16},[a-f0-9]{16}$' } |
        Sort-Object -Unique | Select-Object -First (Get-PatrickPairLimit $Version)
}

function Copy-PatrickPairs16([string]$Parent,[string]$Cache,[ValidateSet(16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=16) {
    $rows=@(Read-PatrickPairs16 "$Parent\observed16.csv" $Version)
    if (!$rows.Count) { return }
    $dest=Join-Path $Cache 'patrick-pairs16.csv'
    Assert-PlainPath $dest
    if (Test-Path -LiteralPath $dest) { throw 'Pair list already frozen for this generation.' }
    [IO.File]::WriteAllLines($dest,[string[]]$rows,[Text.Encoding]::ASCII)
    Write-Host "Including $($rows.Count) additional mesh and pixel pairs from local captures."
}

function Save-PatrickPairs16([string]$Parent,[string]$Audit,[ValidateSet(16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Version=16) {
    Assert-PlainPath $Audit
    if (!(Test-Path -LiteralPath $Audit -PathType Leaf)) { return }
    if ((Get-Item -LiteralPath $Audit).Length -gt 8MB) { throw 'Unexpected runtime audit size.' }
    $file=Join-Path $Parent 'observed16.csv'
    $known=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($pair in (Read-PatrickPairs16 $file $Version)) { [void]$known.Add($pair) }
    $prior=$known.Count
    $limit=Get-PatrickPairLimit $Version
    foreach ($line in [IO.File]::ReadLines($Audit)) {
        if ($known.Count -ge $limit) { break }
        if ($line -cmatch '^([a-f0-9]{16},[a-f0-9]{16}),,runtime,unknown_pair,') { [void]$known.Add($Matches[1]) }
    }
    if ($known.Count -eq $prior) { return }
    $temp=Join-Path $Parent ([guid]::NewGuid().ToString('N')+'.tmp')
    $previous=$temp+'.bak'
    Assert-PlainPath $previous
    Assert-PlainPath $temp
    try {
        [IO.File]::WriteAllLines($temp,[string[]]@($known | Sort-Object),[Text.Encoding]::ASCII)
        if ([IO.File]::Exists($file)) {
            [IO.File]::Replace($temp,$file,$previous)
            [IO.File]::Delete($previous)
        }
        else { [IO.File]::Move($temp,$file) }
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
    Write-Host "Saved $($known.Count-$prior) new pair IDs for a future preload. Finish the comparison using the current cache."
}

function Show-PatrickAssets16([string]$Cache) {
    $path=Join-Path $Cache 'patrick-assets16.csv'
    Assert-PlainPath $path
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) {
        Write-Warning 'No Patrick Assets audit. Keep the preload summary and use Diagnostic to check fallback.'
        return
    }
    $rows=@(Import-Csv -LiteralPath $path)
    $ready=@($rows | Where-Object { $_.status -in 'created','reused' })
    $compact=@($ready | Where-Object kind -eq 'compact').Count
    $stores=@($ready | Where-Object kind -eq 'stores').Count
    $standard=@($rows | Where-Object { $_.standard -in 'created','reused' }).Count
    $indexed=@($rows | Where-Object { $_.unpack -in 'created','reused' }).Count
    Write-Host "Prepared variants    Smaller records $compact    Fewer writes $stores    Standard shaders $standard    Indexed shaders $indexed"
    $rows | Where-Object { $_.status -notin 'created','reused' } | Group-Object status |
        Sort-Object Count -Descending | Select-Object -First 5 | ForEach-Object { Write-Host "  $($_.Name)    $($_.Count)" }
    if (!$compact -and !$stores) { Write-Warning 'No reduced color layouts. Use Diagnostic to collect fallback details.' }
    if ($Test28 -or $Test29 -or $Test30 -or $Test31 -or $Test32 -or $Test33 -or $Test34 -or $Test35 -or $Test36 -or $Test37 -or $Test38 -or $Test39 -or $Test40 -or $Test41 -or $Test42 -or $Test43 -or $Test44 -or $Test45 -or $Test46 -or $Test47 -or $Test48 -or $Test49 -or $Test50 -or $Test51 -or $Test52 -or $Test53 -or $Test54 -or $Test55 -or $Test56 -or $Test57 -or $Test58 -or $Test59 -or $Test60 -or $Test61 -or $Test62) { Write-Host 'Patrick Assets report    patrick-assets16.csv' }
    else { Write-Host "Patrick Assets report    $path" }
}
