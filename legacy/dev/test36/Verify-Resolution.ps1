param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test36 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test36'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 36 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing36($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=36','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing36 "$label $size" $true
Test-Sizing36 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing36 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing36 ($label.Replace('36','26')+' '+$size) $false
Test-Sizing36 ($label.Replace('36','25')+' '+$size) $false
Test-Sizing36 ($label.Replace('36','35')+' '+$size) $false
Write-Host 'Verified Test 36 sizing and rejection of mixed sizes.'
