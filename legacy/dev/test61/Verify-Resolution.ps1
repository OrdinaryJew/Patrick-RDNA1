param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test61'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 61 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing61($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=61','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing61 "$label $size" $true
Test-Sizing61 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing61 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing61 ($label.Replace('61','26')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','25')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','60')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','59')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','58')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','57')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','56')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','55')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','54')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','53')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','52')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','51')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','47')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','42')+' '+$size) $false
Test-Sizing61 ($label.Replace('61','40')+' '+$size) $false
Write-Host 'Verified Test 61 sizing and rejection of mixed sizes.'
