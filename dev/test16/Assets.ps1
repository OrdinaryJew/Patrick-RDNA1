# During a generation the work list is frozen. Only exact ID pairs, never
# shader binaries or game paths, cross into the next local preparation.
function Read-PatrickPairs16([string]$File) {
    Assert-PlainPath $File
    if (!(Test-Path -LiteralPath $File -PathType Leaf)) { return }
    if ((Get-Item -LiteralPath $File).Length -gt 256KB) { throw 'Unexpected pair history size.' }
    [IO.File]::ReadLines($File) | Where-Object { $_ -cmatch '^[a-f0-9]{16},[a-f0-9]{16}$' } |
        Sort-Object -Unique | Select-Object -First 3214
}

function Copy-PatrickPairs16([string]$Parent,[string]$Cache) {
    $rows=@(Read-PatrickPairs16 "$Parent\observed16.csv")
    if (!$rows.Count) { return }
    $dest=Join-Path $Cache 'patrick-pairs16.csv'
    Assert-PlainPath $dest
    if (Test-Path -LiteralPath $dest) { throw 'Pair list already frozen for this generation.' }
    [IO.File]::WriteAllLines($dest,[string[]]$rows,[Text.Encoding]::ASCII)
    Write-Host "Including $($rows.Count) additional mesh and pixel pairs from local captures."
}

function Save-PatrickPairs16([string]$Parent,[string]$Audit) {
    Assert-PlainPath $Audit
    if (!(Test-Path -LiteralPath $Audit -PathType Leaf)) { return }
    if ((Get-Item -LiteralPath $Audit).Length -gt 8MB) { throw 'Unexpected runtime audit size.' }
    $file=Join-Path $Parent 'observed16.csv'
    $known=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($pair in (Read-PatrickPairs16 $file)) { [void]$known.Add($pair) }
    $prior=$known.Count
    # Reserve room for the 882 pairs built into this revision.
    foreach ($line in [IO.File]::ReadLines($Audit)) {
        if ($known.Count -ge 3214) { break }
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
    Write-Host "Patrick Assets report    $path"
}
