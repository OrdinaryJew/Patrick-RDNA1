# Attribute columns from matching topology and layout, grouped by reference.
# These are observations of completed GPU output. They never authorize a draw.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$result=Join-Path $Output 'test49-word-details.csv'
if ([IO.File]::Exists($result)) { [IO.File]::Delete($result) }
$path=Join-Path $Output 'patrick-words37.txt'
$profile=Join-Path $Output 'active-profile.txt'
$capture=Join-Path $Output 'test49-capture.csv'
foreach ($item in $path,$profile,$capture) {
    if (![IO.File]::Exists($item) -or [IO.FileInfo]::new($item).Length -gt 2MB) { return }
}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '49' -or $meta.ProfileGpu -ne 'True' -or $meta.CaptureMode -ne 'Diagnostic') { return }
$segments=@{}
foreach ($r in (Import-Csv -LiteralPath $capture)) {
    if ($r.Mode -eq 'Diagnostic' -and $r.ManualComplete -eq 'True' -and $r.BenchmarkEligible -eq 'True' -and
        $r.Status -eq 'Complete' -and $r.Segment -cmatch '\AManual[0-9]{1,6}-([0-9]{1,20})\z') {
        if ($segments.ContainsKey($Matches[1])) { return }
        $segments[$Matches[1]]=$r.Segment
    }
}
if (!$segments.Count) { return }
$rows=[IO.File]::ReadAllLines($path)
if ($rows.Count -lt 2 -or $rows.Count -gt 8193 -or
    $rows[0] -cne 'Segment,Epoch,Mesh,Pixel,Stride,Reference,LiveVertices,EqualMask,VariedMask') { return }
$groups=@{}
for ($i=1;$i -lt $rows.Count;$i++) {
    if ($rows[$i] -cnotmatch '\A[0-9]{1,20},[0-9]{1,20},[a-f0-9]{16},[a-f0-9]{16},[0-9]{1,3},(Prior|Earlier),[0-9]{1,3},[0-9]{1,18},[0-9]{1,18}\z') { return }
    $f=$rows[$i].Split(',')
    $stride=[int]$f[4]
    $live=[int]$f[6]
    $equal=[long]$f[7]
    $varied=[long]$f[8]
    if ($stride -lt 20 -or $stride -gt 248 -or $stride%4 -or $live -lt 1 -or $live -gt 128 -or
        $f[2] -eq '0000000000000000' -or $f[3] -eq '0000000000000000') { return }
    $columns=[int](($stride-16)/4)
    $all=([long]1 -shl $columns)-1
    if ($equal -gt $all -or ($varied -band $equal) -ne $varied -or ($live -eq 1 -and $varied)) { return }
    if (!$segments.ContainsKey($f[0])) { continue }
    $key=$f[0]+':'+($f[2..5] -join ':')
    if (!$groups.ContainsKey($key)) {
        $groups[$key]=[ordered]@{
            Segment=$segments[$f[0]]; Mesh=$f[2]; Pixel=$f[3]; Stride=$stride; Reference=$f[5]
            Comparisons=0; AllAttributesEqual=0; ReferencedVertices=0L; ComparedBytes=0L
            Common=$all; Varied=$all
        }
    }
    $g=$groups[$key]
    $g.Comparisons++
    if ($equal -eq $all) { $g.AllAttributesEqual++ }
    $g.ReferencedVertices+=$live
    $g.ComparedBytes+=$live*($stride-16)
    $g.Common=$g.Common -band $equal
    $g.Varied=$g.Varied -band $varied
}
if (!$groups.Count) { return }
$report=foreach ($key in ($groups.Keys | Sort-Object)) {
    $g=$groups[$key]
    $common=@()
    $varied=@()
    for ($column=0;16+4*$column -lt $g.Stride;$column++) {
        $bit=[long]1 -shl $column
        if ($g.Common -band $bit) { $common+=(16+4*$column) }
        if ($g.Varied -band $bit) { $varied+=(16+4*$column) }
    }
    [pscustomobject][ordered]@{
        Segment=$g.Segment; Mesh=$g.Mesh; Pixel=$g.Pixel; Stride=$g.Stride; Reference=$g.Reference
        Comparisons=$g.Comparisons; AllAttributesEqual=$g.AllAttributesEqual
        ReferencedVertices=$g.ReferencedVertices; ComparedBytes=$g.ComparedBytes
        EqualAtEveryVertexOffsets=($common -join ' '); EqualAndNonconstantOffsets=($varied -join ' ')
        EqualAndNonconstantBytes=4*$varied.Count*$g.ReferencedVertices
        SampleLimitReached=($rows.Count -eq 8193)
    }
}
$report | Export-Csv -LiteralPath $result -NoTypeInformation -Encoding UTF8
