[CmdletBinding()]
param(
    [string]$RuntimeRoot='',
    [string]$PresentMonCsv=(Join-Path ([Environment]::GetFolderPath('Desktop')) 'Patrick-Test9-PresentMon.csv'),
    [string]$GameplayVideo=''
)
$ErrorActionPreference='Stop'
if(-not $RuntimeRoot){
 $RuntimeRoot=(Get-Content -Raw -LiteralPath (Join-Path $env:LOCALAPPDATA 'Patrick\Test9\current-runtime.txt')).Trim()
}
if(-not (Test-Path -LiteralPath (Join-Path $RuntimeRoot 'test9-runtime-build.txt'))){throw 'No Test 9 build report in the selected runtime.'}
$desktop=[Environment]::GetFolderPath('Desktop')
$stamp=Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$folder=Join-Path $desktop "Patrick-Test9-Results-$stamp"
New-Item -ItemType Directory -Force $folder | Out-Null
$logs=Join-Path $RuntimeRoot 'logs'
if(Test-Path $logs){Get-ChildItem -LiteralPath $logs -Force | Copy-Item -Destination $folder -Recurse -Force}
Get-ChildItem -LiteralPath $RuntimeRoot -Filter '*.log' -File | ForEach-Object {
 Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $folder ('runtime-' + $_.Name))
}
foreach($name in @('test9-runtime-build.txt','SOURCE-LEDGER.json','BUILD-ID.txt','VERSION.txt','mesh-mode.txt')){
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
 ) | Set-Content -LiteralPath $captureReport -Encoding UTF8
 try {
    & (Join-Path $PSScriptRoot 'Measure-Patrick-Test9.ps1') -Csv $PresentMonCsv -Output $folder
 } catch {
    Add-Content -LiteralPath $captureReport -Value "Result=INCOMPLETE: $($_.Exception.Message)"
 }
}
if($GameplayVideo) {
 if(Test-Path -LiteralPath $GameplayVideo -PathType Leaf) { Copy-Item -LiteralPath $GameplayVideo -Destination $folder -Force }
 else { Add-Content -LiteralPath $captureReport -Value "GameplayVideo=missing: $GameplayVideo" }
} else { Add-Content -LiteralPath $captureReport -Value 'GameplayVideo=not supplied; upload matching video separately.' }
$settings=Get-ChildItem (Join-Path $RuntimeRoot 'data') -Filter settings.ini -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1
if($settings){Copy-Item $settings.FullName (Join-Path $folder 'settings.ini') -Force}
# Windows PowerShell wraps the UTF-16 runtime output across lines.
# Join only continuations and keep UTC timestamps and run IDs for attribution.
try {
 $timings = @(foreach($log in (Get-ChildItem -LiteralPath $folder -Filter 'larp-*.log' -File)) {
    $raw = (Get-Content -LiteralPath $log.FullName -Raw) -replace '\x1b\[[0-9;]*m',''
    $lines = ($raw -replace '\r?\n(?!\d{4}-\d\d-\d\dT)','') -split '\r?\n'
    foreach($line in $lines) {
        if ($line -notmatch 'card memory summary|the card.s time by what ran') { continue }
        $values = [ordered]@{Log=$log.Name; TimeUTC=($line -split ' ')[0]}
        $patterns = [ordered]@{
            LocalMiB='card_mb=(\d+)'
            BudgetMiB='budget_mb=(\d+)'
            SamplesAtBudget='at_budget_samples=(\d+)'
            Samples='\bbudget_samples=(\d+)'
            GraphicsMs='graphics queue ([0-9.]+)'
            ProbeMs='39f0e9aeb156a61c direct dispatch ([0-9.]+)'
            MeshRasterMs='mesh emulation raster ([0-9.]+)'
            MeshComputeMs='mesh emulation compute ([0-9.]+)'
        }
        foreach($entry in $patterns.GetEnumerator()){
            $values[$entry.Key]=[regex]::Match($line,$entry.Value).Groups[1].Value
        }
        [pscustomobject]$values
    }
 })
 if($timings.Count){ $timings | Export-Csv -LiteralPath (Join-Path $folder 'gpu-samples.csv') -NoTypeInformation -Encoding UTF8 }
} catch { Write-Warning "GPU summary unavailable. Keeping raw logs. $_" }
$zip="$folder.zip"
Compress-Archive -Path (Join-Path $folder '*') -DestinationPath $zip -Force
Write-Host "Patrick Test 9 results: $zip" -ForegroundColor Green
Get-ChildItem $folder -File | Select-Object Name,Length
