param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test52 *') {
    throw 'Expected isolated fixture'
}
$folder=Join-Path $Root 'Test52 raster counts'
$manualDir=Join-Path $folder 'Manual01-777777'
[void][IO.Directory]::CreateDirectory($manualDir)
$dest=Join-Path $folder 'test52-raster-details.csv'
$names='pipeline','fallback','commands','samples','planned_indices','draw_indices',
    'trimmed_draws','zero_draws','verified_single','resident','multi','invalid'
function Set-TestRaster36([string]$Mode,[string]$Gpu) {
    @('Generation=52',"Rendering52=$Mode","ProfileGpu=$Gpu") | Set-Content "$folder\active-profile.txt"
}
function Invoke-TestRaster36([string]$Totals,[string]$Manual='') {
    $head=($names | ForEach-Object { 'raster36_'+$_+'_total' }) -join ','
    @($head,$Totals) | Set-Content "$folder\probe-totals.csv"
    $detailFile=Join-Path $manualDir 'native-summary.csv'
    if ($Manual) {
        $head='Scene,'+$head.Replace('_total','_delta')
        @($head,('Manual01,'+$Manual)) | Set-Content $detailFile
    } elseif ([IO.File]::Exists($detailFile)) { [IO.File]::Delete($detailFile) }
    & "$PSScriptRoot\RasterDetails.ps1" -Output $folder
    if ([IO.File]::Exists($dest)) { Import-Csv -LiteralPath $dest }
}

Set-TestRaster36 'Candidate' 'True'
$zero='0,0,0,0,0,0,0,0,0,0,0,0'
# Three one-group draws plus a two-group draw, 256 fewer triangle slots.
$good='1,0,100,4,1920,1152,3,1,3,2,1,0'
$one='0,0,30,1,384,192,1,0,1,1,0,0'
$rows=@(Invoke-TestRaster36 $good $one)
if ($rows.Count -ne 2 -or $rows[0].Valid -ne 'True' -or $rows[0].Segment -ne 'Session' -or
    $rows[0].TriangleSlotsRemoved -ne '256' -or $rows[0].IndicesRemoved -ne '768' -or
    $rows[0].RemovedPct -ne '40' -or $rows[0].TrimmedSamplePct -ne '75' -or
    $rows[0].VerifiedSingleGroup -ne '3' -or $rows[0].BoundedMultiGroup -ne '1' -or
    $rows[1].Segment -ne 'Manual01-777777' -or $rows[1].RemovedPct -ne '50') {
    throw 'Sampled single-group and multi-group draws were not distinguished'
}
$rows=@(Invoke-TestRaster36 $good ($one.Replace('30,','105,')))
if ($rows.Count -ne 2 -or $rows[0].Valid -ne 'True' -or $rows[1].Valid -ne 'False' -or $rows[1].RemovedPct) {
    throw 'An impossible manual delta was scored'
}
$rows=@(Invoke-TestRaster36 '1,0,5,1,384,384,0,0,1,0,0,0')
if ($rows.Count -ne 1 -or $rows[0].RemovedPct -ne '0') { throw 'Untrimmed command misreported' }
$rows=@(Invoke-TestRaster36 '1,0,1,1,384,0,1,1,1,0,0,0')
if ($rows.Count -ne 1 -or $rows[0].RemovedPct -ne '100' -or $rows[0].AllCulledSamples -ne '1') {
    throw 'A fully culled one-group draw must be allowed'
}
foreach ($bad in @(
    '1,0,10,1,384,385,1,0,1,0,0,0'
    '1,0,10,1,384,383,1,0,1,0,0,0'
    '1,0,10,1,384,0,1,0,1,0,0,0'
    '1,0,10,1,768,381,1,0,0,0,1,0'
    '1,0,10,1,768,768,0,0,0,1,1,0'
    '1,0,10,1,384,360,1,0,1,1,0,1'
    '1,0,10,1,384,360,1,0,1,1,0,'
    '1,0,10,1,384,360,1,0,1,1,0,-1'
    '1,0,10,1,384,360,1,0,1,1,0,99999999999999999999'
)) {
    $rows=@(Invoke-TestRaster36 $bad)
    if ($rows.Count -ne 1 -or $rows[0].Valid -ne 'False' -or $rows[0].RemovedPct -or $rows[0].IndicesRemoved) {
        throw "Invalid raster evidence survived    $bad"
    }
}
Set-TestRaster36 'Candidate' 'False'
$r=Invoke-TestRaster36 '1,0,77,0,0,0,0,0,0,0,0,0'
if ($r.Valid -ne 'True' -or $r.RemovedPct -or $r.RecordedCommands -ne '77') {
    throw 'Clean command recording should not imply GPU savings'
}
$r=Invoke-TestRaster36 '0,1,0,0,0,0,0,0,0,0,0,0'
if ($r.Status -notlike 'Pipeline fallback*' -or $r.RemovedPct) { throw 'Pipeline fallback was not disclosed' }
$r=Invoke-TestRaster36 $good
if ($r.Valid -ne 'False' -or $r.RemovedPct) { throw 'Diagnostic evidence reported for a clean drive' }
Set-TestRaster36 'Control' 'False'
$r=Invoke-TestRaster36 $zero
if ($r.Valid -ne 'True' -or $r.Status -notlike 'No eligible*' -or $r.RemovedPct) { throw 'Control mislabeled' }
$r=Invoke-TestRaster36 '1,0,77,0,0,0,0,0,0,0,0,0'
if ($r.Valid -ne 'True' -or $r.RemovedPct) { throw 'Common clean raster command rejected' }
@('Generation=35','Rendering52=Candidate','ProfileGpu=True') | Set-Content "$folder\active-profile.txt"
& "$PSScriptRoot\RasterDetails.ps1" -Output $folder
if (Test-Path $dest) { throw 'Stale result survived a generation change' }
Write-Host 'Test 52 raster sample, manual interval, fallback, control and integrity checks passed.'
