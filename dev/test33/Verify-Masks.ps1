param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test33 *') { throw 'Expected isolated fixture' }
. "$PSScriptRoot\..\test1\Storage.ps1"
$folder=Join-Path $Root 'masks33'
[void][IO.Directory]::CreateDirectory($folder)
$path=Join-Path $folder 'patrick-masks33.txt'
$run=Join-Path $PSScriptRoot 'Masks.ps1'
$dest=Join-Path $folder 'test33-masks.csv'
$active=Join-Path $folder 'active-profile.txt'
$build=Join-Path $folder 'BUILD-ID.txt'
'7fc1ea06e380-20261227000100' | Set-Content -LiteralPath $build -Encoding ASCII
@('Generation=33','OptimizedComputeRequested=True') | Set-Content -LiteralPath $active
$a='39f0e9aeb156a61c'
$b='776d835da5ffa646'
$c='8bbcbda6008eaa37'
$line="Patrick compute17 shader=$a wave=32 ops=66501 dxil_bytes=86944 generation=19 mask_pass=1 mask_candidates=70 mask_booleans=4 mask_words=9 mask_selects=3 mask_remaining=57 flow_pass=1 flow_candidates=37 flow_local=4 flow_cross=3 flow_reads=7 flow_metadata=2 flow_control=6 flow_bounds=1 flow_remaining=21"
$base="Patrick compute17 shader=$a wave=32 dxil_bytes=87654 generation=19 mask_pass=1 mask_candidates=70 mask_booleans=4 mask_words=9 mask_selects=3 mask_remaining=57 flow_pass=0 flow_candidates=0 flow_local=0 flow_cross=0 flow_reads=0 flow_metadata=0 flow_control=0 flow_bounds=0 flow_remaining=0"
$events=@("Patrick compute33 candidate validated shader=$a","Patrick compute32 candidate validated shader=$a")
$badCounts=$line.Replace($a,$c).Replace('flow_remaining=21','flow_remaining=20')
$badReads=$line.Replace($a,$c).Replace('flow_reads=7','flow_reads=1')
$badPass=$line.Replace($a,$c).Replace('flow_pass=1','flow_pass=0')
$bad=$line.Replace($a,$c).Replace('remaining=57','remaining=55')
$dup=$line.Replace($a,$c)+' mask_booleans=4'
$nonTarget=$line.Replace($a,'39f0e9aeb156a61d')
& $run -Cache $folder -Runtime $folder -Phase Full -Lines @($base,$line,$bad,$dup,$badCounts,$badReads,$badPass,$nonTarget) -Checks $events
& $run -Output $folder
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 4 -or $rows[0].MaskCandidates -ne '70' -or $rows[0].BooleanAliases -ne '4' -or
    $rows[0].ProgramValidationEvents -ne '1' -or $rows[0].SelectArmsSimplified -ne '3' -or
    $rows[0].FlowSubstitutions -ne '16' -or $rows[0].CrossBlockAliases -ne '3' -or
    $rows[0].MetadataReads -ne '7' -or $rows[0].MetadataAliases -ne '2' -or $rows[0].BoundsSimplified -ne '1' -or
    $rows[1].ProgramValidationEvents -ne '1' -or $rows[1].FlowSubstitutions -ne '0' -or
    $rows[1].CompilerEvidence -ne 'T32 baseline compiled' -or $rows[2].MaskCandidates -or $rows[3].DXILBytes) {
    throw 'Mask counts, malformed reports or baseline coverage were mixed.'
}
$before=[IO.File]::ReadAllText($path)
& $run -Cache $folder -Runtime $folder -Phase Replay -Lines @('Patrick compute17 shader=39f0e9aeb156a61c wave=32 dxil_bytes=1')
if ([IO.File]::ReadAllText($path) -cne $before) { throw 'Legacy replay replaced the current receipt.' }
$events=@("Patrick compute33 candidate unavailable or invalid, using baseline shader=$b")
& $run -Cache $folder -Runtime $folder -Phase Delta -Lines @($line.Replace($a,$b)) -Checks $events
@('Generation=33','OptimizedComputeRequested=False') | Set-Content -LiteralPath $active
& $run -Output $folder
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 4 -or $rows[0].Phase -ne 'Full' -or $rows[0].OptimizedComputeRequested -ne 'False' -or
    $rows[3].ProgramFallbackEvents -ne '1' -or $rows[3].ProgramValidationEvents -ne '0' -or $rows[3].Phase -ne 'Delta') {
    throw 'Delta lost an older program, ignored a fallback or confused the requested mode with compilation.'
}
# A partial refresh for one shader keeps other observed variants and
# ignores duplicate lines. Legacy rows and stale builds never count.
$variant=$line.Replace('dxil_bytes=86944','dxil_bytes=84016')
& $run -Cache $folder -Runtime $folder -Phase Pairs -Lines @($variant,$variant)
& $run -Output $folder
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 5 -or $rows[0].DXILBytes -ne '84016' -or $rows[0].Phase -ne 'Pairs' -or
    $rows[1].DXILBytes -ne '86944' -or $rows[1].Phase -ne 'Full' -or $rows[1].ProgramValidationEvents -ne '1') {
    throw 'Partial refresh discarded an existing observation, duplicated rows or mixed phase validation events.'
}
'7fc1ea06e380-20261227000200' | Set-Content -LiteralPath $build -Encoding ASCII
& $run -Output $folder
$rows=@(Import-Csv -LiteralPath $dest)
if ($rows.Count -ne 3 -or @($rows | Where-Object { $_.DXILBytes }).Count) { throw 'Stale build reported as current.' }
