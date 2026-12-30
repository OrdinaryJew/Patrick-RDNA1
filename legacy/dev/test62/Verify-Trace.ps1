# Route the actual menu through the launch wrapper and capture its arguments
# without starting the game, requesting a trace or touching a user's cache.
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
$traceRoot=Join-Path $Root ('trace-preview-'+[guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $traceRoot)
$old=@{}
foreach ($key in 'PATRICK_REFRESH22','PATRICK_TOPOLOGY17','PATRICK_ASSET16_DISABLE','LARP_D3D12_DRED','PATRICK_NAVI62') {
    $old[$key]=[Environment]::GetEnvironmentVariable($key,'Process')
}
try {
    foreach ($name in 'test1','test8','test30','test62') { [void][IO.Directory]::CreateDirectory("$traceRoot\$name") }
    Copy-Item -LiteralPath "$PSScriptRoot\..\test30\Shared.ps1","$PSScriptRoot\..\test30\Shared.cs" -Destination "$traceRoot\test30"
    Copy-Item -LiteralPath "$PSScriptRoot\Start.ps1","$PSScriptRoot\Menu.ps1","$PSScriptRoot\build.json" -Destination "$traceRoot\test62"
    if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test62 *') { throw 'Expected isolated fixture' }
    Copy-Item -LiteralPath "$PSScriptRoot\..\test1\Storage.ps1" -Destination "$traceRoot\test1"
    'function Get-PatrickGeneration($Root) { return }' | Set-Content "$traceRoot\test8\Cache.ps1"
    '"recover" | Add-Content "$PSScriptRoot\..\calls.txt"' | Set-Content "$traceRoot\test62\Recover.ps1"
    '"navi" | Add-Content "$PSScriptRoot\..\calls.txt"' | Set-Content "$traceRoot\test62\NaviReference.ps1"
    @'
[CmdletBinding()]
param([switch]$Test62,[string]$Trial,[switch]$ProfileGpu,[switch]$NoLocalReuse,[switch]$Preload,[switch]$BrowserFallback)
if (!$Test62 -or $Trial -cne 'PatrickUnified' -or !$BrowserFallback -or $env:PATRICK_TOPOLOGY17 -ne '0' -or
    $env:PATRICK_ASSET16_DISABLE -ne '0' -or $env:PATRICK_REFRESH22 -or $env:LARP_D3D12_DRED) {
    throw 'Unexpected launch settings'
}
if ($NoLocalReuse -and ($Preload -or $ProfileGpu)) { throw 'Unpaired control settings' }
if (Test-Path "$PSScriptRoot\..\fail.txt") { throw 'Expected fixture failure' }
"$Preload/$ProfileGpu/$NoLocalReuse/$env:PATRICK_NAVI62" | Add-Content "$PSScriptRoot\..\calls.txt"
'@ | Set-Content "$traceRoot\test1\Start.ps1"
    $env:PATRICK_ASSET16_DISABLE='1'
    $env:PATRICK_TOPOLOGY17='1'
    $env:PATRICK_REFRESH22='previous'
    $env:LARP_D3D12_DRED='hw'
    $env:PATRICK_NAVI62='previous'
    $choices=[Collections.Generic.Queue[string]]::new()
    function Read-Host([string]$Prompt) {
        if ($env:PATRICK_NAVI62 -ne 'previous') { throw 'Menu launch leaked the resolution profile.' }
        $choices.Dequeue()
    }
    # A preparation and a single Diagnostic drive are sufficient for Test 62.
    foreach ($action in '1','2','5') { $choices.Enqueue($action) }
    & "$traceRoot\test62\Menu.ps1"
    if ($choices.Count -or ((Get-Content "$traceRoot\calls.txt") -join ',') -cne 'True/True/False/1,False/True/False/1') {
        throw 'Test 62 Diagnostic workflow started extra work.'
    }
    [IO.File]::Delete("$traceRoot\calls.txt")
    foreach ($action in '1','2','3','6','7','8','4','5') { $choices.Enqueue($action) }
    & "$traceRoot\test62\Menu.ps1"
    if ($choices.Count -or ((Get-Content "$traceRoot\calls.txt") -join ',') -cne
        'True/True/False/1,False/True/False/1,False/False/False/1,False/True/False/0,False/False/False/0,navi,recover') {
        throw 'Test 62 menu misrouted a Diagnostic or Clean drive for FSR or native resolution.'
    }
    foreach ($arg in 'Guided','AmdProfile','RgpCli','NoLayouts','Topology','NoLocalReuse','Control') {
        $bad=@{}
        $bad[$arg]=$true
        $rejected=$false
        try { & "$traceRoot\test62\Start.ps1" @bad -BrowserFallback }
        catch { $rejected=$true }
        if (!$rejected) { throw "Unexpected mode accepted with -$arg" }
    }
    'fail' | Set-Content "$traceRoot\fail.txt"
    try {
        & "$traceRoot\test62\Start.ps1" -Native -BrowserFallback
        throw 'Mock launch did not fail.'
    } catch {
        if ($_.Exception.Message -ne 'Expected fixture failure') { throw }
    }
    if ($env:PATRICK_NAVI62 -ne 'previous' -or $env:PATRICK_ASSET16_DISABLE -ne '1' -or $env:PATRICK_TOPOLOGY17 -ne '1' -or
        $env:PATRICK_REFRESH22 -ne 'previous' -or $env:LARP_D3D12_DRED -ne 'hw') {
        throw 'Menu launch leaked environment settings.'
    }
    Write-Host 'Test 62 FSR and native menu choices and environment restoration verified.'
} finally {
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key],'Process') }
    Remove-Item -LiteralPath $traceRoot -Recurse -Force
}
