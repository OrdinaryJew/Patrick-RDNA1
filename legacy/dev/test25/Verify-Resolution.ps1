param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test25 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test25'
[void][IO.Directory]::CreateDirectory($folder)
$commit='3b1382558f8636e662f3db39364791e27c37e37e'
$digest='12f52dbe6ed4194ddfacf88ed662c1ab4b154f7604f6cb80e9932229c3b7458b'
$label="Patrick Test 24 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing25($LogText,$Expected,$NativeId=$commit,$ExeHash=$digest) {
    @('Generation=25','Scene=Driving',"Native=$NativeId","RuntimeHash=$ExeHash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or $row.FirstQueryPin -ne "$Expected") { throw "Unexpected sizing verdict for $LogText ($NativeId / $ExeHash)" }
}
Test-Sizing25 "$label $size" $true
Test-Sizing25 "$label $size" $false 'unknown'
Test-Sizing25 "$label $size" $false $commit 'unknown'
Test-Sizing25 "$size $label" $false
Test-Sizing25 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing25 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing25 ($label.Replace('24','26')+' '+$size) $false
Test-Sizing25 ($label.Replace('24','25')+' '+$size) $true 'other' 'other'
Write-Host 'Verified Test 25 sizing log labels and rejection of mixed sizes.'
