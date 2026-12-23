# The profile root owns metadata. Only the chosen generation contains executable caches.
function Get-PatrickGeneration([string]$Root) {
    $pointer=Join-Path $Root 'active.txt'
    Assert-PlainPath $pointer
    if (!(Test-Path -LiteralPath $pointer -PathType Leaf)) { return }
    $name=[IO.File]::ReadAllText($pointer)
    if ($name -cnotmatch '^local-[0-9a-f]{12}$') { throw 'Invalid Patrick cache selection.' }
    $path=Join-Path $Root $name
    Assert-PlainPath "$path\patrick-preload.txt"
    if (!(Test-Path -LiteralPath "$path\patrick-preload.txt" -PathType Leaf)) { throw 'Missing shader record. Prepare this profile again.' }
    return $path
}
function New-PatrickGeneration([string]$Root) {
    $new=Join-Path $Root ('local-'+[guid]::NewGuid().ToString('N').Substring(0,12))
    Assert-PlainPath $new
    [void](New-Item -ItemType Directory -Path $new -ErrorAction Stop)
    # Allow only the locally observed identities and previous counters, never compiled bytes.
    $old=Get-PatrickGeneration $Root
    if ($old) {
        foreach ($name in 'patrick-variants.csv','patrick-startup.txt') {
            Assert-PlainPath "$old\$name"
            if (Test-Path -LiteralPath "$old\$name" -PathType Leaf) {
                $pattern=if ($name -eq 'patrick-variants.csv') { '^[0-9a-f]{64},[0-3]$' } else { '^(Misses|WithoutBlob|WaitMs|WorldMisses)=\d+$' }
                Get-Content -LiteralPath "$old\$name" | Where-Object { $_ -match $pattern } | Set-Content -LiteralPath "$new\$name" -Encoding ASCII
            }
        }
    }
    return $new
}
function Set-PatrickGeneration([string]$Root,[string]$Path) {
    $leaf=Split-Path $Path -Leaf
    if ((Split-Path $Path -Parent) -ne $Root -or $leaf -cnotmatch '^local-[0-9a-f]{12}$') { throw 'Unexpected shader path.' }
    $record=Join-Path $Path 'patrick-preload.txt'
    Assert-PlainPath $record
    $rows=Get-Content -LiteralPath $record -ErrorAction Stop
    if ($rows -notcontains 'ExitCode=0' -or !($rows -match '^Patrick local containers=[1-9]') -or !($rows -match '^prepared\s+[1-9]')) { throw 'Incomplete shader generation.' }
    $active=Join-Path $Root 'active.txt'
    Assert-PlainPath $active
    $tmp=Join-Path $Root "$leaf.tmp"
    Assert-PlainPath $tmp
    [IO.File]::WriteAllText($tmp,$leaf)
    if ([IO.File]::Exists($active)) { [IO.File]::Replace($tmp,$active,(Join-Path $Root "$leaf.previous")) }
    else { [IO.File]::Move($tmp,$active) }
}
