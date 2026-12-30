# Route the actual menu through the launch wrapper and capture its arguments
# without starting the game, requesting a trace or touching a user's cache.
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$traceRoot=Join-Path $Root ('trace-preview-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $traceRoot)
$old=@{}
foreach ($key in 'PATRICK_REFRESH22','PATRICK_TOPOLOGY17','PATRICK_ASSET16_DISABLE','LARP_D3D12_DRED') {
    $old[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
}
try {
    foreach ($name in 'test1','test8','test30','test52') { [void][IO.Directory]::CreateDirectory("$traceRoot\$name") }
    Copy-Item -LiteralPath "$PSScriptRoot\..\test30\Shared.ps1","$PSScriptRoot\..\test30\Shared.cs" -Destination "$traceRoot\test30"
    Copy-Item -LiteralPath "$PSScriptRoot\Start.ps1","$PSScriptRoot\Menu.ps1","$PSScriptRoot\build.json" -Destination "$traceRoot\test52"
    if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') { throw 'Expected isolated fixture' }
    Copy-Item -LiteralPath "$PSScriptRoot\..\test1\Storage.ps1" -Destination "$traceRoot\test1"
    'function Get-PatrickGeneration($Root) { return }' | Set-Content "$traceRoot\test8\Cache.ps1"
    '"recover" | Add-Content "$PSScriptRoot\..\calls.txt"' | Set-Content "$traceRoot\test52\Recover.ps1"
    @'
[CmdletBinding()]
param([switch]$Test52,[string]$Trial,[switch]$ProfileGpu,[switch]$NoLocalReuse,[switch]$Preload,[switch]$BrowserFallback)
if (!$Test52 -or $Trial -cne 'PatrickUnified' -or !$BrowserFallback -or $env:PATRICK_TOPOLOGY17 -ne '0' -or
    $env:PATRICK_ASSET16_DISABLE -ne '0' -or $env:PATRICK_REFRESH22 -or $env:LARP_D3D12_DRED) {
    throw 'Unexpected launch settings'
}
if ($NoLocalReuse -and ($Preload -or $ProfileGpu)) { throw 'Unpaired control settings' }
"$Preload/$ProfileGpu/$NoLocalReuse" | Add-Content "$PSScriptRoot\..\calls.txt"
'@ | Set-Content "$traceRoot\test1\Start.ps1"
    $env:PATRICK_ASSET16_DISABLE='1'
    $env:PATRICK_TOPOLOGY17='1'
    $env:PATRICK_REFRESH22='previous'
    $env:LARP_D3D12_DRED='hw'
    $choices=[Collections.Generic.Queue[string]]::new()
    function Read-Host([string]$Prompt) { $choices.Dequeue() }
    # A preparation and a single Diagnostic drive are sufficient for Test 52.
    foreach ($action in '1','2','5') { $choices.Enqueue($action) }
    & "$traceRoot\test52\Menu.ps1"
    if ($choices.Count -or ((Get-Content "$traceRoot\calls.txt") -join ',') -cne 'True/True/False,False/True/False') {
        throw 'Test 52 Diagnostic workflow started extra work.'
    }
    [IO.File]::Delete("$traceRoot\calls.txt")
    foreach ($action in '1','2','3','4','5') { $choices.Enqueue($action) }
    & "$traceRoot\test52\Menu.ps1"
    if ($choices.Count -or ((Get-Content "$traceRoot\calls.txt") -join ',') -cne
        'True/True/False,False/True/False,False/False/False,recover') {
        throw 'Test 52 menu did not select exactly two drive modes.'
    }
    foreach ($arg in 'Guided','AmdProfile','RgpCli','NoLayouts','Topology','NoLocalReuse','Control') {
        $bad=@{}
        $bad[$arg]=$true
        $rejected=$false
        try { & "$traceRoot\test52\Start.ps1" @bad -BrowserFallback }
        catch { $rejected=$true }
        if (!$rejected) { throw "Unexpected mode accepted with -$arg" }
    }
    if ($env:PATRICK_ASSET16_DISABLE -ne '1' -or $env:PATRICK_TOPOLOGY17 -ne '1' -or
        $env:PATRICK_REFRESH22 -ne 'previous' -or $env:LARP_D3D12_DRED -ne 'hw') {
        throw 'Menu launch leaked environment settings.'
    }
    Write-Host 'Test 52 Diagnostic workflow, automatic discovery and optional Clean drive verified.'
} finally {
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key],'Process') }
    Remove-Item -LiteralPath $traceRoot -Recurse -Force
}
