param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test56 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test56'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 56 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing56($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=56','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing56 "$label $size" $true
Test-Sizing56 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing56 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing56 ($label.Replace('56','26')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','25')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','55')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','54')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','53')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','52')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','51')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','47')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','42')+' '+$size) $false
Test-Sizing56 ($label.Replace('56','40')+' '+$size) $false
Write-Host 'Verified Test 56 sizing and rejection of mixed sizes.'
