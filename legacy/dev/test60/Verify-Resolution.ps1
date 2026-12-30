param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test60 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test60'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 60 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing60($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=60','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing60 "$label $size" $true
Test-Sizing60 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing60 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing60 ($label.Replace('60','26')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','25')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','59')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','58')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','57')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','56')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','55')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','54')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','53')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','52')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','51')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','47')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','42')+' '+$size) $false
Test-Sizing60 ($label.Replace('60','40')+' '+$size) $false
Write-Host 'Verified Test 60 sizing and rejection of mixed sizes.'
