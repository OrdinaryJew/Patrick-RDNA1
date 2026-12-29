# An early selection is only a prediction. Match it to the completed command
# and to its independently validated template before counting a confirmation.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test50-roots.csv'
$layout=Join-Path $Output 'test50-layouts.csv'
foreach ($f in $dest,$layout) { Assert-PlainPath $f; [IO.File]::Delete($f) }
foreach ($file in 'active-profile.txt','patrick-roots47.txt','patrick-templates46.txt','test50-templates.csv') {
    $f=Join-Path $Output $file
    Assert-PlainPath $f
    if (![IO.File]::Exists($f) -or [IO.FileInfo]::new($f).Length -gt 3MB) {return}
    $stream=[IO.File]::OpenRead($f)
    try {
        if (!$stream.Length) { return }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($file -like 'patrick-*' -and $stream.ReadByte() -ne 10) {return}
    } finally { $stream.Dispose() }
}
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '50' -or $meta.Rendering50 -cne 'Candidate' -or
    $meta.CaptureMode -cnotin 'Diagnostic','Clean' -or $meta.CoarseGpu -ceq 'True') {return}
$clean=$meta.CaptureMode -ceq 'Clean'
$windows=@{}
foreach ($r in (Import-Csv -LiteralPath "$Output\test50-templates.csv")) {
    $id=$r.Segment
    if ($id -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or $windows.ContainsKey($id) -or
        $r.Mode -cne $meta.CaptureMode -or $r.FileStatus -cnotin 'Sampled','AtLimit' -or
        $r.InventoryStatus -cne 'Loaded' -or $r.AuthorizesReplay -cne 'False') {return}
    $clock="$Output\$id\capture-clock.txt"
    Assert-PlainPath $clock
    if (![IO.File]::Exists($clock) -or [IO.FileInfo]::new($clock).Length -gt 64KB) {return}
    $when=Get-Content -LiteralPath $clock -Raw | ConvertFrom-StringData
    $windows[$id]=[DateTimeOffset]::Parse($when.CaptureStartUTC,[Globalization.CultureInfo]::InvariantCulture).ToUnixTimeMilliseconds()
}
if (!$windows.Count -or $windows.Count -gt 16) {return}
$expect=@{}
foreach ($r in (Import-Csv -LiteralPath "$Output\patrick-templates46.txt")) {
    if ($r.Mesh -cnotin '443890ea4e874255','674baed2c9ef9873') {continue}
    if ($expect.ContainsKey($r.InputId) -or $r.AuthorizesReplay -cne '0') {return}
    $expect[$r.InputId]=$r
}
$rows=@(Import-Csv -LiteralPath "$Output\patrick-roots47.txt")
if ($rows.Count -ne ($expect.Count+1) -or $rows.Count -gt 8193) {return}
$inv=$rows[0]
if ($inv.Lookup -cne 'Inventory' -or $inv.Link -cne 'Open' -or $inv.Skipped -cne '0' -or
    $inv.Loaded -cnotmatch '\A\d{1,4}\z' -or [int]$inv.Loaded -gt 2048) {return}
$groups=@{}
$codecs=@{}
foreach ($r in ($rows | Select-Object -Skip 1)) {
    $e=$expect[$r.InputId]
    if (!$e -or $r.Loaded -cne $inv.Loaded -or $r.Skipped -cne '0') {return}
    $expect.Remove($r.InputId)
    foreach ($key in 'UtcMs','Epoch','Mesh','Pixel','Stride','Vertices') {if ($r.$key -cne $e.$key) {return}}
    if ($r.Lookup -cnotin 'NoLocator','NotIndexed','Confirmed','BodyChanged','PoseFailed','Disabled' -or
        $r.Link -cnotin 'None','Changed','Unavailable','ReadOnly','Revoked','Known','Pending','Limited','Linked','WriteFailed' -or
        ($clean -and $r.Link -cne 'None')) {return}
    foreach ($k in 'Layouts','Start','Offset','Width','Triangles','PreparedBytes') {
        if ($r.$k -cnotmatch '\A[0-9]{1,6}\z') {return}
    }
    $picked=$r.Lookup -cin 'Confirmed','BodyChanged','PoseFailed'
    if ($picked -and (![int]$inv.Loaded -or [int]$r.Triangles -lt 1 -or [int]$r.Triangles -gt 128 -or
        [int]$r.PreparedBytes -lt 1 -or [int]$r.PreparedBytes -gt 16384)) {return}
    if (!$picked -and ($r.Triangles -cne '0' -or $r.PreparedBytes -cne '0')) {return}
    if ($r.Lookup -ceq 'Confirmed' -and ($e.Source -cne 'Prior' -or $e.Status -cne 'Validated')) {return}
    if ($r.Link -ceq 'Linked' -and $e.Status -cnotin 'Saved','Validated') {return}
    if ($clean -and $r.Layouts -cne '0') {return}
    if ($r.Layouts -ceq '1') {
        if ($r.Start -cnotin '128','0' -or $r.Width -cnotin '2','4' -or [int]$r.Offset -gt 22) {return}
    } elseif ($r.Start -cne '0' -or $r.Width -cne '0' -or $r.Offset -cne '0') {return}
    foreach ($id in $windows.Keys) {
        $dt=[long]$r.UtcMs-$windows[$id]
        if ($dt -lt 0 -or $dt -ge 180000) {continue}
        $key="$id/$($r.Mesh)/$($r.Pixel)/$($r.Stride)"
        if (!$groups.ContainsKey($key)) {
            $groups[$key]=[pscustomobject]@{
                Segment=$id;Mode=$meta.CaptureMode;Mesh=$r.Mesh;Pixel=$r.Pixel;Stride=$r.Stride
                ModelsAtLaunch=[int]$inv.Loaded;Samples=0;NewLinks=0;Revoked=0;WriteFailed=0;NoLocator=0
                Selected=0;Confirmed=0;BodyChanged=0;PoseFailed=0;ConfirmedTriangles=0;ConfirmedVertices=0
                SingleLayout=0;AmbiguousLayout=0;AuthorizesReplay=$false;SavedMs=$null
                Scope='Prior PC streams checked against completed original draws. Live anchors were required.'
            }
        }
        $g=$groups[$key];$g.Samples++
        if ($picked) {$g.Selected++}
        if ($r.Link -ceq 'Linked') {$g.NewLinks++}
        if ($r.Link -ceq 'Revoked') {$g.Revoked++}
        if ($r.Link -ceq 'WriteFailed') {$g.WriteFailed++}
        if ($r.Lookup -cin 'NoLocator','Confirmed','BodyChanged','PoseFailed') {$name=$r.Lookup; $g.$name++}
        if ($r.Lookup -ceq 'Confirmed') {
            $g.ConfirmedTriangles+=[int]$r.Triangles
            $g.ConfirmedVertices+=[int]$r.Vertices
        }
        if ([int]$r.Layouts -gt 1) {$g.AmbiguousLayout++}
        if ($r.Layouts -ceq '1') {
            $g.SingleLayout++
            $code="$key/$($r.Start)/$($r.Offset)/$($r.Width)"
            if (!$codecs.ContainsKey($code)) {
                $codecs[$code]=[pscustomobject]@{Segment=$id;Mesh=$r.Mesh;Pixel=$r.Pixel;Start=$r.Start
                    Offset=$r.Offset;ComponentBytes=$r.Width;Observed=0;AuthorizesReplay=$false}
            }
            $codecs[$code].Observed++
        }
    }
}
if ($expect.Count -or !$groups.Count) {return}
$groups.Values | Sort-Object Segment,Mesh,Stride | Export-Csv -NoTypeInformation -LiteralPath $dest
if ($codecs.Count) {$codecs.Values | Sort-Object Segment,Mesh,Offset | Export-Csv -NoTypeInformation -LiteralPath $layout}
foreach ($g in $groups.Values) {
    Write-Host "  Mesh $($g.Mesh.Substring(0,4))    New links $($g.NewLinks)    Selected before expansion $($g.Selected)    Confirmed after expansion $($g.Confirmed)"
}
