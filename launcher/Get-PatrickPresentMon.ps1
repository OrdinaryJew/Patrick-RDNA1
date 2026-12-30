# Same PresentMon build used for Patrick Test 62. A damaged package never runs.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Directory)
$ErrorActionPreference = 'Stop'
$name = 'PresentMon-2.6.0-x64.exe'
$sha = 'b2a706bc6ad475749e3b7e3409263aa1e6906d45bdcf993f6dbc0f660188f1af'
$dir = [IO.Directory]::CreateDirectory($Directory)
$target = Join-Path $dir.FullName $name
if (![IO.File]::Exists($target)) {
    $download = "$target.$([guid]::NewGuid().ToString('N')).partial"
    try {
        $url = "https://github.com/GameTechDev/PresentMon/releases/download/v2.6.0/$name"
        & "$env:SystemRoot\System32\curl.exe" -q --fail --silent --show-error --location --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 240 --retry 2 --output $download $url
        if ($LASTEXITCODE -ne 0 -or (Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash -ne $sha) {
            throw 'PresentMon download or checksum verification failed.'
        }
        [IO.File]::Move($download,$target)
    } finally { [IO.File]::Delete($download) }
}
if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne $sha) {
    throw "Unexpected PresentMon checksum. Move $target aside and run Prepare again."
}
return $target
