param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test62 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'resolution-test62'
[void][IO.Directory]::CreateDirectory($folder)
$label="Patrick Test 62 native sizing from `r`nfirst query"
$size="renders at `r`n1920x1080 of a 1920x1080 output"
function Test-Sizing62($LogText,$Expected,$Hash='',$Native='') {
    @('Generation=62','Navi62=False','Scene=Driving',"Native=$Native","RuntimeHash=$Hash") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1920x1080,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $LogText | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or ($Expected -and $row.FirstQueryPin -ne "True")) { throw "Unexpected sizing verdict for $LogText" }
}
Test-Sizing62 "$label $size" $true
Test-Sizing62 "$label renders at 1280x720 of a 1920x1080 output $size" $false
Test-Sizing62 "$label $size renders at 1280x720 of a 1920x1080 output" $false
Test-Sizing62 ($label.Replace('62','26')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','25')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','61')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','60')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','59')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','58')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','57')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','56')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','55')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','54')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','53')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','52')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','51')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','47')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','42')+' '+$size) $false
Test-Sizing62 ($label.Replace('62','40')+' '+$size) $false
Write-Host 'Verified Test 62 sizing and rejection of mixed sizes.'

$dispatch62="Patrick Test 62 FSR accepted 1280x720 to 1920x1080"
$scaled62="renders at 1280x720 of a 1920x1080 output"
Test-Sizing62 "$label $size $dispatch62" $false
function Test-Fsr62($Text, $Expected, $Fg='Off', $NativeMarker=$false) {
    @('Generation=62','Navi62=True','Scene=Driving',"FrameGeneration62=$Fg") | Set-Content "$folder\active-profile.txt"
    @('Internal,Output,Matched','1280x720,1920x1080,True') | Set-Content "$folder\resolution.csv"
    $Text | Set-Content "$folder\larp-fixture.log"
    & "$PSScriptRoot\..\test7\Analyze.ps1" -Output $folder
    $row=Import-Csv "$folder\resolution.csv"
    if ($row.Matched -ne "$Expected" -or $row.FsrQualityVerified -ne "$Expected" -or $row.FirstQueryPin -ne "$NativeMarker") {
        throw "Unexpected FSR result for $Text"
    }
}
Test-Fsr62 "$scaled62 $dispatch62" $true
Test-Fsr62 "$scaled62 $dispatch62 $scaled62" $true
Test-Fsr62 "$scaled62 $dispatch62" $false 'On'
Test-Fsr62 "$scaled62 $dispatch62 Patrick Test 62 FSR dispatch mismatch" $false
Test-Fsr62 "$scaled62 $dispatch62 $size" $false
Test-Fsr62 "$size $dispatch62 $scaled62" $false
# Keep the conflicting marker as evidence even though the run is rejected.
Test-Fsr62 "$scaled62 $label $dispatch62" $false -NativeMarker $true
Test-Fsr62 "$scaled62 FSR unavailable" $false
Test-Fsr62 "$scaled62" $false
Test-Fsr62 "$scaled62 Patrick Test 62 FSR accepted 960x540 to 1920x1080" $false
Test-Fsr62 "$scaled62 Patrick Test 61 FSR accepted 1280x720 to 1920x1080" $false
Write-Host 'Verified Test 62 FSR dispatch evidence and rejection of fallback and mixed sessions.'
