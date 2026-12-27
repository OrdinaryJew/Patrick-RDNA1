param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test32 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\..\test1\Storage.ps1"
$folder=Join-Path $Root 'masks32'
[void][IO.Directory]::CreateDirectory($folder)
$path=Join-Path $folder 'patrick-masks32.txt'
$run=Join-Path $PSScriptRoot 'Masks.ps1'
$dest=Join-Path $folder 'test32-masks.csv'
$active=Join-Path $folder 'active-profile.txt'
$build=Join-Path $folder 'BUILD-ID.txt'
'7fc1ea06e380-20261227000100' | Set-Content -LiteralPath $build -Encoding ASCII
@('Generation=32','OptimizedComputeRequested=True') | Set-Content -LiteralPath $active
$a='39f0e9aeb156a61c'
$b='776d835da5ffa646'
$c='8bbcbda6008eaa37'
$line="Patrick compute17 shader=$a wave=32 ops=66501 dxil_bytes=86944 generation=19 mask_pass=1 mask_candidates=70 mask_booleans=4 mask_words=9 mask_selects=3 mask_remaining=57"
$base="Patrick compute17 shader=$a wave=32 dxil_bytes=87654 generation=19 mask_pass=0 mask_candidates=0 mask_booleans=0 mask_words=0 mask_selects=0 mask_remaining=0"
$events=@("Patrick compute32 candidate validated shader=$a")
$bad=$line.Replace($a,$c).Replace('remaining=57','remaining=55')
$dup=$line.Replace($a,$c)+' mask_booleans=4'
$nonTarget=$line.Replace($a,'39f0e9aeb156a61d')
& $run -Cache $folder -Runtime $folder -Phase Full -Lines @($base,$line,$bad,$dup,$nonTarget) -Checks $events
& $run -Output $folder
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 4 -or $rows[0].MaskCandidates -ne '70' -or $rows[0].BooleanAliases -ne '4' -or
    $rows[0].ProgramValidationEvents -ne '1' -or $rows[0].SelectArmsSimplified -ne '3' -or
    $rows[1].CompilerEvidence -ne 'Baseline compiled' -or $rows[2].MaskCandidates -or $rows[3].DXILBytes) {
    throw 'Mask counts, malformed reports or baseline coverage were mixed.'
}
$before=[IO.File]::ReadAllText($path)
& $run -Cache $folder -Runtime $folder -Phase Replay -Lines @('Patrick compute17 shader=39f0e9aeb156a61c wave=32 dxil_bytes=1')
if ([IO.File]::ReadAllText($path) -cne $before) { throw 'Legacy replay replaced the current receipt.' }
$events=@("Patrick compute32 candidate unavailable or invalid, using baseline shader=$b")
& $run -Cache $folder -Runtime $folder -Phase Delta -Lines @($line.Replace($a,$b)) -Checks $events
@('Generation=32','OptimizedComputeRequested=False') | Set-Content -LiteralPath $active
& $run -Output $folder
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 4 -or $rows[0].Phase -ne 'Full' -or $rows[0].OptimizedComputeRequested -ne 'False' -or
    $rows[3].ProgramFallbackEvents -ne '1' -or $rows[3].ProgramValidationEvents -ne '0' -or $rows[3].Phase -ne 'Delta') {
    throw 'Delta lost an older program, ignored a fallback or confused the requested mode with compilation.'
}
'7fc1ea06e380-20261227000200' | Set-Content -LiteralPath $build -Encoding ASCII
& $run -Output $folder
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 3 -or @($rows | Where-Object { $_.DXILBytes }).Count) { throw 'Stale build reported as current.' }
