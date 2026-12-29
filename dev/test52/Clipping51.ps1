# Screen-space comparison for triangles crossing clip planes. Neither the
# original center probe nor a clipped triangle establishes road identity.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output,[hashtable]$Validated51)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test52-clipping.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
if (!$Validated51.Device.Count -or !$Validated51.Reference.Count -or !$Validated51.Windows.Count -or
    $Validated51.Mode -cnotin 'Diagnostic','Clean') { return }
$raw=Join-Path $Output 'patrick-clip51.txt'
Assert-PlainPath $raw
if (![IO.File]::Exists($raw)) { return }
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Vertices,Model,Path,Status,Projected,Faces,Visible,Hits,Mismatch,Center,Attributes,Moving,Skipped'
$pattern='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[0-9a-f]{16},){3}[0-9]{2},(?:[1-9][0-9]{0,2},){2}'+
    '(?:Cpu|Gpu),(?:Position|Boundary|Outside|Coverage|Match),(?:[0-9]{1,3},){5}(?:[01],){3}0\z'
$Validated51.Remove('Clip52')
$verifiedClip=@{}
$groups=@{}
$seen=@{}
$reader=[IO.File]::OpenText($raw)
try {
    if (!$reader.BaseStream.Length -or $reader.BaseStream.Length -gt 4MB) { return }
    [void]$reader.BaseStream.Seek(-1,[IO.SeekOrigin]::End)
    if ($reader.BaseStream.ReadByte() -ne 10) { return }
    [void]$reader.BaseStream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { return }
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line.Length -gt 220 -or $line -cnotmatch $pattern) { return }
        $f=$line.Split(',')
        $key=$f[2]; $path=$f[8]; $status=$f[9]
        $r=$Validated51.Device[$key]
        # A projection can fail for only one path, or neither. Preserve
        # independent CPU and GPU counts and reject duplicates on either.
        if ($r.Count -ne 44 -or !$Validated51.Reference.ContainsKey($key) -or $seen.ContainsKey("$key/$path")) { return }
        $seen["$key/$path"]=$true
        for ($i=0;$i -le 7;$i++) { if ($f[$i] -cne $r[$i]) { return } }
        if ($f[11] -cne $r[10] -or $r[11] -cne '1' -or $f[17] -cne $r[15]) { return }
        if ($path -ceq 'Cpu') {
            $failed=([int]$r[20] -ne 0 -or $r[21] -cne '1' -or [int]$r[24] -gt 250 -or [int]$r[25] -gt 10000)
            if ($r[9] -cne 'Scored' -or $r[13] -cne '1' -or $failed -ne ($status -ceq 'Position') -or
                $f[10] -cne $r[22] -or $f[16] -cne $r[34]) { return }
        } elseif (!$Validated51.PartialGpu -or !$Validated51.PartialGpu.ContainsKey($key) -or
            $Validated51.PartialGpu[$key] -cne $f[16]) { return }

        $vertices=[int]$f[6]; $projected=[int]$f[10]; $faces=[int]$f[11]; $visible=[int]$f[12]
        $hits=[int]$f[13]; $mis=[int]$f[14]; $center=[int]$f[15]
        $attrs=[int]$f[16]; $moving=[int]$f[17]; $ref=[int]$Validated51.Reference[$key]
        if ($projected -ge $vertices -or $faces -lt 1 -or $faces -gt 128 -or $visible -gt $faces -or
            $hits+$mis -gt 577 -or ($center -and !$hits) -or
            ($status -ceq 'Coverage') -ne ($mis -gt 0) -or
            ($status -cin 'Match','Coverage') -ne ($visible -gt 0) -or
            (!$visible -and $hits)) { return }

        if ($path -ceq 'Gpu' -and $status -ceq 'Match') { $verifiedClip[$key]=$f }
        foreach ($id in $Validated51.Windows.Keys) {
            $dt=[long]$f[0]-$Validated51.Windows[$id].Start
            if ($dt -lt 0 -or $dt -ge 180000) { continue }
            $group="$id/$($f[3])/$($f[4])/$($f[5])/$path"
            if (!$groups.ContainsKey($group)) {
                $groups[$group]=[pscustomobject][ordered]@{
                    Segment=$id; Mode=$Validated51.Mode; Mesh=$f[3]; Pixel=$f[4]; Stride=$f[5]; Path=$path
                    Samples=0; Position=0; Boundary=0; Outside=0; Coverage=0; Match=0
                    Faces=0; Visible=0; GridHits=0; GridMismatch=0; ReferenceCenter=0
                    Moving=0; Attributes=0; MatchWithHits=0; MatchCenter=0; MatchedMoving=0
                    Complete=0; CompleteWithHits=0; CompleteCenter=0; CompleteReferenceCenter=0
                    Skipped=0; SavedMs=$null; AuthorizesReplay=$false
                    Scope='Partially projected draws only. A match checks geometry before occlusion. Complete also requires motion and exact attributes.'
                }
            }
            $g=$groups[$group]
            $g.Samples++; $g.$status++
            $g.Faces+=$faces; $g.Visible+=$visible; $g.GridHits+=$hits; $g.GridMismatch+=$mis
            $g.ReferenceCenter+=$ref; $g.Moving+=$moving; $g.Attributes+=$attrs
            if ($status -cne 'Match') { continue }
            if ($hits) { $g.MatchWithHits++ }
            $g.MatchCenter+=$center; $g.MatchedMoving+=$moving
            if (!$moving -or !$attrs) { continue }
            $g.Complete++
            if ($hits) { $g.CompleteWithHits++ }
            $g.CompleteCenter+=$center
            $g.CompleteReferenceCenter+=$center*$ref
        }
    }
} finally { $reader.Dispose() }
$Validated51.Clip52=$verifiedClip
if ($groups.Count) {
    $groups.Values | Sort-Object Segment,Mesh,Pixel,Stride,Path | Export-Csv -LiteralPath $dest -NoTypeInformation
}
