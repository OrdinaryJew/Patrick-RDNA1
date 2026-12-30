# Derived from Patrick storage checks. Never follow a link in a save tree.
function Assert-PlainPath([string]$Path) {
    $item = [IO.Path]::GetFullPath($Path)
    while ($item) {
        if (Test-Path -LiteralPath $item) {
            if ((Get-Item -LiteralPath $item -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Refusing redirected path: $item"
            }
        }
        $item = [IO.Path]::GetDirectoryName($item)
    }
}

function Get-PlainFiles([string]$Path) {
    Assert-PlainPath $Path
    foreach ($item in (Get-ChildItem -LiteralPath $Path -Force -ErrorAction Stop)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Link refused: $($item.FullName)" }
        if ($item.PSIsContainer) { Get-PlainFiles $item.FullName }
        else { $item }
    }
}

function Copy-PatrickSave([string]$Source,[string]$Destination) {
    Assert-PlainPath $Source
    Assert-PlainPath $Destination
    if ([IO.Directory]::Exists($Destination)) { throw 'Use a fresh title directory.' }
    $copied = 0
    foreach ($sub in 'storage','saves') {
        $from = Join-Path $Source $sub
        if (![IO.Directory]::Exists($from)) { continue }
        foreach ($file in (Get-PlainFiles $from)) {
            $rel = $file.FullName.Substring($from.Length + 1)
            $dest = Join-Path (Join-Path $Destination $sub) $rel
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
            [IO.File]::Copy($file.FullName, $dest, $false)
            if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath $dest).Hash) {
                throw 'Save changed during copy. Close the other launcher and retry.'
            }
            if ($file.Length -gt 0) { $copied++ }
        }
    }
    if (!$copied) { throw "No saves found under $Source. Use option 5 to select your profile folder." }
    Write-Host "Copied and checked $copied non-empty save files. Original files stay untouched."
}

function New-PatrickFolder([string]$Path) {
    Assert-PlainPath $Path
    [void][IO.Directory]::CreateDirectory($Path)
    return [IO.Path]::GetFullPath($Path)
}
