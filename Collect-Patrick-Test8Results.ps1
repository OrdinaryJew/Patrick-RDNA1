[CmdletBinding()]
param(
    [string]$RuntimeRoot='',
    [string]$PresentMonCsv=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick-Test8-PresentMon.csv'),
    [string]$GameplayVideo=''
)
$ErrorActionPreference='Stop'
if(-not $RuntimeRoot){
 $RuntimeRoot=(Get-Content -Raw -LiteralPath (Join-Path $env:LOCALAPPDATA 'Patrick\Test8\current-runtime.txt')).Trim()
}
if(-not (Test-Path -LiteralPath (Join-Path $RuntimeRoot 'test8-runtime-build.txt'))){throw 'No Test 8 build report in the selected runtime.'}
$desktop=[Environment]::GetFolderPath('Desktop')
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$folder=Join-Path $desktop "Patrick-Test8-Results-$stamp"
New-Item -ItemType Directory -Force $folder | Out-Null
$logs=Join-Path $RuntimeRoot 'logs'
if(Test-Path $logs){Get-ChildItem -LiteralPath $logs -Force | Copy-Item -Destination $folder -Recurse -Force}
Get-ChildItem -LiteralPath $RuntimeRoot -Filter '*.log' -File | ForEach-Object {
 Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $folder ('runtime-' + $_.Name))
}
foreach($name in @('test8-runtime-build.txt','SOURCE-LEDGER.json','BUILD-ID.txt','VERSION.txt')){
 $p=Join-Path $RuntimeRoot $name
 if(Test-Path $p){Copy-Item $p $folder -Force}
}
$captureReport = Join-Path $folder 'capture-validation.txt'
if(-not (Test-Path -LiteralPath $PresentMonCsv -PathType Leaf)) {
 @('PresentMonCsv=missing', 'CaptureDurationValidated=false', 'Result=INCOMPLETE - no CSV supplied') | Set-Content -LiteralPath $captureReport -Encoding UTF8
} else {
 $csvItem = Get-Item -LiteralPath $PresentMonCsv
 $reader = [System.IO.StreamReader]::new($PresentMonCsv)
 try {
  $header = $reader.ReadLine()
  $rows = 0L
  while($null -ne $reader.ReadLine()) { $rows++ }
 } finally { $reader.Dispose() }
 Copy-Item -LiteralPath $PresentMonCsv -Destination $folder -Force
 @(
  "PresentMonCsv=$($csvItem.FullName)"
  "CsvBytes=$($csvItem.Length)"
  "DataRows=$rows"
  "Header=$header"
  'CaptureDurationValidated=false'
  'Note=Row count and file presence are recorded; verify the capture spans the intended 600 seconds before comparing performance.'
  "Result=$(if($csvItem.Length -gt 0 -and $rows -gt 0){'CSV_PRESENT_REVIEW_REQUIRED'}else{'INCOMPLETE - empty CSV'})"
 ) | Set-Content -LiteralPath $captureReport -Encoding UTF8
}
if($GameplayVideo) {
 if(Test-Path -LiteralPath $GameplayVideo -PathType Leaf) { Copy-Item -LiteralPath $GameplayVideo -Destination $folder -Force }
 else { Add-Content -LiteralPath $captureReport -Value "GameplayVideo=missing: $GameplayVideo" }
} else { Add-Content -LiteralPath $captureReport -Value 'GameplayVideo=not supplied; upload matching video separately.' }
$settings=Get-ChildItem (Join-Path $RuntimeRoot 'data') -Filter settings.ini -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
if($settings){Copy-Item $settings.FullName (Join-Path $folder 'settings.ini') -Force}
$zip="$folder.zip"
Compress-Archive -Path (Join-Path $folder '*') -DestinationPath $zip -Force
Write-Host "Patrick Test 8 results: $zip" -ForegroundColor Green
Get-ChildItem $folder -File | Select-Object Name,Length
