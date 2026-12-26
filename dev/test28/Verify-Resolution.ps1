param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test28 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test28'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 28 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing28($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=28','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing28 "$label $size" $true
Test-Sizing28 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing28 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing28 ($label.Replace('28','26')+' '+$size) $false
Test-Sizing28 ($label.Replace('28','25')+' '+$size) $false
$hash28='8c593e3633c8264bff10f7f1cf4b171a3ef636290bf5eb07cfdb83e99211f2c4'
$native28='0901c62c272ceaee2e71164bd8f62a645374da04'
$legacy=$label.Replace('28','27')
Test-Sizing28 "$legacy $size" $true $hash28 $native28
Test-Sizing28 "$legacy $size" $false 'wrong' $native28
Test-Sizing28 "$legacy $size" $false $hash28 'wrong'
Test-Sizing28 "$size $legacy" $false $hash28 $native28
Test-Sizing28 "$legacy $legacy $size" $false $hash28 $native28
Test-Sizing28 "$legacy $size renders at 1280x720 of a 1920x1080 output" $false $hash28 $native28
Write-Host 'Verified Test 28 sizing log labels and rejection of mixed sizes.'
