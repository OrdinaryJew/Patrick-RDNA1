# Publish a single self-contained desktop application. Only the graphics
# libraries (and optional PresentMon recorder) are retrieved on first use.
[CmdletBinding()]
param([string]$NativeZip="$PSScriptRoot\out\Release\Patrick-Runtime.zip")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = $PSScriptRoot
$dir = Join-Path $root 'out\Desktop'
if (Test-Path -LiteralPath $dir) { throw "Use a new build folder. Already present at $dir" }
$stage = "$dir\bundle"
$native = "$stage\Native"
[void][IO.Directory]::CreateDirectory("$stage\engine")
[void][IO.Directory]::CreateDirectory("$stage\launcher")
[IO.Compression.ZipFile]::ExtractToDirectory((Resolve-Path -LiteralPath $NativeZip).Path,$native)
$pin = Get-Content -LiteralPath "$root\engine\navi.json" -Raw | ConvertFrom-Json
$meta = ConvertFrom-StringData -StringData ([IO.File]::ReadAllText("$native\source.txt"))
if ($meta.Patrick -cnotmatch '^[a-f0-9]{40}$' -or $meta.Navi -cne $pin.commit) { throw 'Invalid native revision.' }
foreach ($name in 'PatrickAmd.exe','PatrickRuntime.exe','LICENSE','CREDITS.md','ADLX-LICENSE.txt','preset\user.env',
        'preset\stock_s\settings.ini','preset\stock_x\settings.ini') {
    if (![IO.File]::Exists("$native\$name")) { throw "Missing native component $name" }
}
if (!(Get-ChildItem -LiteralPath "$native\shader-replace" -Recurse -File)) { throw 'No compiled replacement shaders.' }
Copy-Item -LiteralPath "$root\engine\navi.json" "$stage\engine"
Copy-Item -LiteralPath "$root\LICENSE","$root\THIRD-PARTY-NOTICES.md" $stage
foreach ($name in 'Session','Drive','Prepare-Shaders','Runtime','Shared','Storage','Get-PatrickPresentMon',
                   'Report','Workload','Mark-Patrick','Measure-Patrick','Measure-Geometry','Static','SharedCache') {
    Copy-Item -LiteralPath "$root\launcher\$name.ps1" "$stage\launcher"
}
$build = [ordered]@{
    version='1.0.3'; commit=$meta.Patrick; navi=$meta.Navi
    exe_sha256=(Get-FileHash "$native\PatrickRuntime.exe").Hash.ToLowerInvariant()
    amd_sha256=(Get-FileHash "$native\PatrickAmd.exe").Hash.ToLowerInvariant()
}
[IO.File]::WriteAllText("$stage\build.json",($build | ConvertTo-Json))
$manifest = [ordered]@{}
foreach ($file in (Get-ChildItem -LiteralPath $stage -Recurse -File | Sort-Object FullName)) {
    $name = $file.FullName.Substring($stage.Length+1).Replace('\','/')
    $manifest[$name] = (Get-FileHash -LiteralPath $file.FullName).Hash
}
[IO.File]::WriteAllText("$stage\bundle-files.json",($manifest | ConvertTo-Json))
$zip = "$dir\RuntimeBundle.zip"
[IO.Compression.ZipFile]::CreateFromDirectory($stage,$zip)
& dotnet publish "$root\launcher\PatrickLauncher.Wpf.csproj" -c Release -r win-x64 --self-contained true "-p:RuntimeBundlePath=$zip" -o "$dir\publish"
if ($LASTEXITCODE) { throw 'Desktop publishing failed.' }
$exe = "$dir\publish\Patrick.exe"
if (!(Test-Path -LiteralPath $exe) -or @(Get-ChildItem -LiteralPath "$dir\publish" -Recurse -File).Count -ne 1) {
    throw 'Expected exactly one Patrick.exe.'
}
Write-Host "Patrick.exe $((Get-FileHash -LiteralPath $exe).Hash)"
Write-Host "Native source $($build.commit)"
