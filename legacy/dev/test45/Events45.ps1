# A mirror tells us about the heap when the CPU recorded the command.
# The resource can still change before execution. Keep GPU versions unknown.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test45-compute-events.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
foreach ($name in 'active-profile.txt','test45-capture.csv','test45-compute-views.csv','patrick-events45.txt') {
    $path=Join-Path $Output $name
    Assert-PlainPath $path
    if (![IO.File]::Exists($path) -or [IO.FileInfo]::new($path).Length -gt 4MB) { return }
}
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '45' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True' -or
    $meta.CoarseGpu -ceq 'True') { return }

$windows=@{}
foreach ($c in (Import-Csv -LiteralPath "$Output\test45-capture.csv")) {
    if ($c.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    $id=$Matches[1]
    if ($windows.ContainsKey($id) -or $windows.Count -ge 16) { throw 'Duplicate or excessive manual segments' }
    $windows[$id]=$null
    if ($c.Mode -ceq 'Diagnostic' -and $c.BenchmarkEligible -ceq 'True' -and $c.ManualComplete -ceq 'True' -and
        $c.ManualEnded -ceq 'True' -and $c.Status -ceq 'Complete') { $windows[$id]=$c.Segment }
}
$sites=@{}
foreach ($r in (Import-Csv -LiteralPath "$Output\test45-compute-views.csv")) {
    if ($r.Segment -cnotmatch '\AManual[0-9]{1,6}-([1-9][0-9]{0,19})\z') { continue }
    if ($windows[$Matches[1]] -cne $r.Segment -or $r.Queue -cne 'Main' -or $r.Binding -cne 'SRV' -or
        $r.Write -cne '0' -or !$r.Test44ImageShape) { continue }
    $key="$($r.Segment)/$($r.Program)/$($r.Kind)/$($r.Slot)/$($r.Dword)"
    if ($sites.ContainsKey($key) -or $sites.Count -ge 224 -or $r.VersionVerified -cne 'False' -or
        $r.Observations -cnotmatch '\A[0-9]{0,9}\z' -or $r.PlacedEventImage -cnotmatch '\A[0-9]{0,9}\z') {
        throw 'Ambiguous event binding evidence'
    }
    $sites[$key]=[ordered]@{
        Segment=$r.Segment; Program=$r.Program; Kind=$r.Kind; Slot=$r.Slot; Dword=$r.Dword
        CensusSamples=[int]$r.Observations; CensusEventImages=[int]$r.PlacedEventImage
        Coverage='Unsampled'; Samples=0; EventImages=0; HostRecordAndShape=0; DifferentShape=0
        SameBackingAddress=0; MovedSlots=0; ChangedBacking=0; AbsentBacking=0; OtherRecord=0
        Uncertain=0; Drain=0; Mip=0; Retry=0; Release=0; Remake=0; EventShapes=@{}
        VersionVerified=$false; RemovalProven=$false; SavedMs=$null
        Scope='CPU slot observations. Event counts overlap. No GPU contents, ordering or lifetime inferred.'
    }
}
if (!$sites.Count) { return }
$file=Join-Path $Output 'patrick-events45.txt'
$header='Segment,Epoch,Program,Kind,Slot,Dword,Status,Mirror,Shape,ResourceChange,EventMask,DeclaredWidth,DeclaredHeight,DeclaredDepth,DeclaredLevels,DeclaredFormat,HostWidth,HostHeight,HostDepth,HostLevels,HostFormat,VersionVerified'
$reader=[IO.File]::OpenText($file)
$count=0
try {
    $stream=$reader.BaseStream
    if (!$stream.Length) { return }
    [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
    if ($stream.ReadByte() -ne 10) { throw 'Truncated event survey' }
    [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) { throw 'Unexpected event survey schema' }
    $grammar='\A[1-9][0-9]{0,19},[0-9]{1,20},(39f0e9aeb156a61c,Direct,0,(424|448|488|584|928)|8bbcbda6008eaa37,Indirect,(0,(192|272|336|344|400|528|568|600)|1,32)),[A-Za-z0-9_]{1,64},(CurrentRecord|NoBacking|Unpublished|DifferentRecord|ChangedDuringRead|Unavailable),(Match|Different|Unknown),(First|Moved|Appeared|Lost|Absent|Same|Changed|Unknown),[0-9]{1,2},([0-9]{1,20},){10}0\z'
    while ($null -ne ($line=$reader.ReadLine())) {
        $count++
        if ($count -gt 16384 -or $line.Length -gt 512 -or $line -cnotmatch $grammar) { throw 'Invalid event survey row' }
        $v=$line.Split(',')
        $mask=[int]$v[10]
        if ($mask -gt 31 -or ($mask -and $v[9] -cin 'First','Moved','Unknown')) { throw 'Impossible event history' }
        $a=$v[11..15] -join '/'
        $b=$v[16..20] -join '/'
        if ($v[8] -ceq 'Match' -and ($a -cne $b -or $v[7] -cin 'NoBacking','Unavailable','ChangedDuringRead' -or
            $a -match '(^|/)0(/|$)')) { throw 'Invalid matching event shape' }
        $segment=$windows[$v[0]]
        if (!$segment) { continue }
        $key=$segment+'/'+($v[2..5] -join '/')
        $r=$sites[$key]
        if (!$r) { continue }
        $r.Samples++
        if ($v[6] -cne 'PlacedEventImage') { continue }
        $r.EventImages++
        $r.EventShapes[$a]=$true
        if ($v[7] -ceq 'CurrentRecord' -and $v[8] -ceq 'Match') { $r.HostRecordAndShape++ }
        elseif ($v[7] -ceq 'CurrentRecord' -and $v[8] -ceq 'Different') { $r.DifferentShape++ }
        elseif ($v[7] -ceq 'NoBacking') { $r.AbsentBacking++ }
        elseif ($v[7] -cin 'DifferentRecord','Unpublished') { $r.OtherRecord++ }
        else { $r.Uncertain++ }
        if ($v[9] -ceq 'Same') { $r.SameBackingAddress++ }
        if ($v[9] -ceq 'Moved') { $r.MovedSlots++ }
        if ($v[9] -cin 'Appeared','Lost','Changed') { $r.ChangedBacking++ }
        if ($mask -band 1) { $r.Drain++ }
        if ($mask -band 2) { $r.Mip++ }
        if ($mask -band 4) { $r.Retry++ }
        if ($mask -band 8) { $r.Release++ }
        if ($mask -band 16) { $r.Remake++ }
    }
} finally { $reader.Dispose() }
$rows=foreach ($key in ($sites.Keys|Sort-Object)) {
    $s=$sites[$key]
    if ($s.Samples) {
        $s.Coverage=if ($count -eq 16384) { 'AtLimit' }
            elseif ($s.Samples -ne $s.CensusSamples -or $s.EventImages -ne $s.CensusEventImages) { 'Partial' }
            else { 'Paired counts' }
    }
    $s.EventShapes=($s.EventShapes.Keys|Sort-Object) -join '|'
    [pscustomobject]$s
}
$rows|Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
