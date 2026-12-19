[CmdletBinding()]
param(
    [string]$RuntimeRoot=(Join-Path $env:LOCALAPPDATA 'Patrick\Runtimes\VodkaNoMesh'),
    [string]$PresentMonCsv=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick-Test8-PresentMon.csv')
)
$ErrorActionPreference='Stop'
$desktop=[Environment]::GetFolderPath('Desktop')
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
$folder=Join-Path $desktop "Patrick-Test8-Results-$stamp"
New-Item -ItemType Directory -Force $folder | Out-Null
$logs=Join-Path $RuntimeRoot 'logs'
if(Test-Path $logs){Copy-Item (Join-Path $logs '*') $folder -Recurse -Force}
foreach($name in @('test8-runtime-build.txt','SOURCE-LEDGER.json','BUILD-ID.txt','VERSION.txt')){
 $p=Join-Path $RuntimeRoot $name
 if(Test-Path $p){Copy-Item $p $folder -Force}
}
if(Test-Path $PresentMonCsv){Copy-Item $PresentMonCsv $folder -Force}
$settings=Get-ChildItem (Join-Path $RuntimeRoot 'data') -Filter settings.ini -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
if($settings){Copy-Item $settings.FullName (Join-Path $folder 'settings.ini') -Force}
$zip="$folder.zip"
Compress-Archive -Path (Join-Path $folder '*') -DestinationPath $zip -Force
Write-Host "Patrick Test 8 results: $zip" -ForegroundColor Green
Get-ChildItem $folder -File | Select-Object Name,Length
