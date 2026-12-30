param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test39 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test39'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 39 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing39($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=39','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing39 "$label $size" $true
Test-Sizing39 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing39 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing39 ($label.Replace('39','26')+' '+$size) $false
Test-Sizing39 ($label.Replace('39','25')+' '+$size) $false
Test-Sizing39 ($label.Replace('39','38')+' '+$size) $false
Write-Host 'Verified Test 39 sizing and rejection of mixed sizes.'
