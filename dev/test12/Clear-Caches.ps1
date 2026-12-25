[CmdletBinding(SupportsShouldProcess,ConfirmImpact='High')]
param([ValidateSet(12,13,14,15,16,17,18)][int]$Generation=12)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$lock = [Threading.Mutex]::new($false,'Local\Patrick102Test1')
$taken=$false
try {
    try { $taken=$lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $taken=$true }
    if (!$taken -or (Get-Process vodka,Patrick -ErrorAction SilentlyContinue)) { throw 'Close Patrick and the game before cleanup.' }
    $root=Get-TestCacheRoot $Generation
    Assert-PlainPath $root
    if (!(Test-Path -LiteralPath $root)) { Write-Host "No Test $Generation shader caches found."; return }
    $targets=@(foreach ($folder in (Get-ChildItem -LiteralPath $root -Directory -Force)) {
        if ($folder.Name -cnotmatch '^[a-f0-9]{12}-PatrickUnified$') { continue }
        $stamp=Join-Path $folder.FullName '.patrick-cache'
        Assert-PlainPath $stamp
        if (!(Test-Path -LiteralPath $stamp -PathType Leaf) -or [IO.File]::ReadAllText($stamp) -cne "Patrick-102-T$Generation/$($folder.Name)") { continue }
        foreach ($child in (Get-ChildItem -LiteralPath $folder.FullName -Directory -Force)) {
            if ($child.Name -cnotmatch '^local-[0-9a-f]{12}$') { continue }
            Assert-PlainPath $child.FullName
            $child.FullName
        }
    })
    if (!$targets.Count) { Write-Host "No Test $Generation shader caches found."; return }
    $targets | ForEach-Object { Write-Host $_ }
    if (!$PSCmdlet.ShouldProcess("$($targets.Count) Test $Generation shader generations",'Delete shaders and local preload records')) { return }
    foreach ($path in $targets) {
        $parent=Split-Path $path -Parent
        $stamp=Join-Path $parent '.patrick-cache'
        Assert-PlainPath $stamp
        if ([IO.File]::ReadAllText($stamp) -cne "Patrick-102-T$Generation/$(Split-Path $parent -Leaf)") { throw 'Cache owner changed.' }
        Get-PlainFiles $path | Out-Null
        $active=Join-Path $parent 'active.txt'
        Assert-PlainPath $active
        if ((Test-Path -LiteralPath $active) -and [IO.File]::ReadAllText($active) -ceq (Split-Path $path -Leaf)) {
            Remove-Item -LiteralPath $active -Force -Confirm:$false
        }
        Remove-Item -LiteralPath $path -Recurse -Force -Confirm:$false
    }
    Write-Host "Test $Generation shaders removed. Saves, test results and downloaded packages retained."
} finally {
    if ($taken) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
