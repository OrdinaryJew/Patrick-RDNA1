param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test47 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'word mask fixture'
[void][IO.Directory]::CreateDirectory($folder)
$summary=Join-Path $folder 'test47-word-details.csv'
$path=Join-Path $folder 'patrick-words37.txt'
$runner=Join-Path $PSScriptRoot 'WordDetails.ps1'
@('Generation=47','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$folder\active-profile.txt"
@('Segment,Mode,ManualComplete,BenchmarkEligible,Status','Manual01-123,Diagnostic,True,True,Complete',
    'Manual02-456,Diagnostic,False,True,Incomplete') | Set-Content "$folder\test47-capture.csv"
$header='Segment,Epoch,Mesh,Pixel,Stride,Reference,LiveVertices,EqualMask,VariedMask'
$pair='45f081396c2c59ba,59b1ba494f18c894'
@($header,"123,7,$pair,28,Prior,5,7,6","123,8,$pair,28,Prior,3,5,4",
    "123,9,$pair,28,Earlier,3,1,1","456,2,$pair,28,Prior,3,7,7",
    "123,10,$pair,248,Prior,3,288230376151711743,144115188075855872") | Set-Content $path
& $runner -Output $folder
$rows=@(Import-Csv $summary)
$r=@($rows | Where-Object { $_.Stride -eq '28' -and $_.Reference -eq 'Prior' })
if ($rows.Count -ne 3 -or $r.Count -ne 1 -or $r[0].Comparisons -ne '2' -or
    $r[0].AllAttributesEqual -ne '1' -or $r[0].ComparedBytes -ne '96' -or
    $r[0].EqualAtEveryVertexOffsets -ne '16 24' -or $r[0].EqualAndNonconstantOffsets -ne '24' -or
    $r[0].EqualAndNonconstantBytes -ne '32' -or ($rows | Where-Object Stride -eq '248').EqualAndNonconstantOffsets -ne '244') {
    throw 'Attribute words were misclassified'
}
foreach ($bad in '28,Prior,2,3,4','28,Prior,2,8,0','24,Earlier,1,1,1','20,Prior,0,0,0','252,Prior,4,1,1','28,Other,3,1,1') {
    @($header,"123,8,$pair,$bad") | Set-Content $path
    & $runner -Output $folder
    if ([IO.File]::Exists($summary)) { throw 'Invalid attribute mask accepted' }
}
