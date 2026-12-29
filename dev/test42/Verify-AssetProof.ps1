param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test42 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'stored depth verification'
[void][IO.Directory]::CreateDirectory($out)
$dest=Join-Path $out 'test42-asset-proof.csv'
@('Generation=42','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
$keys='captured','bytes','loaded','match','submitted','confirmed','ia_vertices','ia_triangles','vs_calls',
    'invalid','limited','io_fail','gpu_fail','exact_confirmed','repeated','clip_output'
function Invoke-ArchiveProof35([string]$Data) {
    @( (($keys | ForEach-Object { "proof35_"+$_+"_total" }) -join ','), $Data) | Set-Content "$out\probe-totals.csv"
    & "$PSScriptRoot\AssetProof.ps1" -Output $out
}
Invoke-ArchiveProof35 '35,36000,0,0,0,0,0,0,0,0,0,0,0,0,20,0'
if ((Import-Csv $dest).Status -ne 'Collected for next diagnostic') { throw 'Same-launch data called a prior match.' }
Invoke-ArchiveProof35 '8,20000,35,0,1,1,6,2,4,0,0,0,0,0,5,0'
$x=Import-Csv $dest
if ($x.ArchiveCheckDraws -ne '1' -or $x.MatchedDepthDraws -ne '0') { throw 'Archive test mistaken for a scene recurrence.' }
Invoke-ArchiveProof35 '8,20000,35,6,2,2,18,6,10,0,0,0,0,1,5,4'
$x=Import-Csv $dest
if ($x.Confirmed -ne '2' -or $x.MatchedDepthDraws -ne '1' -or $x.ReplacedGameDraws -ne 'False') {
    throw 'Stored geometry replay scope or hardware evidence lost.'
}
foreach ($corrupt in '0,0,35,0,1,1,3,1,3,0,0,0,0,1,0,0','0,0,35,1,1,1,6,1,3,0,0,0,0,1,0,0','0,0,35') {
    Invoke-ArchiveProof35 $corrupt
    if (Test-Path $dest) { throw 'Invalid proof counters reported a replay.' }
}
@('Generation=42','ProfileGpu=False','CaptureMode=Clean') | Set-Content "$out\active-profile.txt"
Invoke-ArchiveProof35 '8,20000,35,6,2,2,18,6,10,0,0,0,0,1,5,4'
if (Test-Path $dest) { throw 'Clean run claimed a diagnostic proof.' }
Write-Host 'Test 42 isolated archive draw, prior match, clean exclusion and invalid counters verified.'
