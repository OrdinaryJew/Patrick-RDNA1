param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test45 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test45'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 45 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing45($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=45','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing45 "$label $size" $true
Test-Sizing45 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing45 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing45 ($label.Replace('45','26')+' '+$size) $false
Test-Sizing45 ($label.Replace('45','25')+' '+$size) $false
Test-Sizing45 ($label.Replace('45','44')+' '+$size) $false
Test-Sizing45 ($label.Replace('45','42')+' '+$size) $false
Test-Sizing45 ($label.Replace('45','40')+' '+$size) $false
Write-Host 'Verified Test 45 sizing and rejection of mixed sizes.'
