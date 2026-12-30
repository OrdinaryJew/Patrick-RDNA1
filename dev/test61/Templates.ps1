# Private, retired-draw reconstruction only. The prior-launch inventory
# and matching tests never grant pre-draw authority or populate saved time.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"
$dest=Join-Path $Output 'test61-templates.csv'
Assert-PlainPath $dest
[IO.File]::Delete($dest)
$pairs=Join-Path $Output 'test61-template-pairs.csv'
Assert-PlainPath $pairs
[IO.File]::Delete($pairs)

function Read-Text46([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 64KB) {
        Get-Content -LiteralPath $path -Raw | ConvertFrom-StringData
    }
}
$meta=Read-Text46 'active-profile.txt'
if ($meta.Generation -cne '61' -or $meta.Rendering61 -cne 'Candidate' -or $meta.CoarseGpu -ceq 'True' -or
    $meta.CaptureMode -cnotin 'Diagnostic','Clean' -or
    ($meta.CaptureMode -ceq 'Diagnostic' -and $meta.ProfileGpu -cne 'True') -or
    ($meta.CaptureMode -ceq 'Clean' -and $meta.ProfileGpu -cne 'False')) { return }

# Join completed, nonoverlapping 180-second recordings independently of the
# replay report. Missing command evidence cannot promote or hide a trial.
function Read-Small46([string]$Name) {
    $path=Join-Path $Output $Name
    Assert-PlainPath $path
    if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -lt 1MB) { Import-Csv -LiteralPath $path }
}
$segments=@(Read-Small46 'test61-capture.csv')
$markers=@(Read-Small46 'markers.csv')
if (!$segments.Count -or $segments.Count -gt 16) { return }
$windows=[ordered]@{}
$groups=@{}
foreach ($row in $segments) {
    $id=$row.Segment
    if ($id -cnotmatch '\A(Manual[0-9]{1,6})-([1-9][0-9]{0,19})\z') { continue }
    $scene=$Matches[1]; $qpc=$Matches[2]
    if ($row.Mode -cne $meta.CaptureMode -or $row.Status -cne 'Complete' -or $row.ManualEnded -cne 'True' -or
        $row.ManualComplete -cne 'True' -or $row.BenchmarkEligible -cne 'True' -or
        @($segments | Where-Object Segment -ceq $id).Count -ne 1) { continue }
    $marks=@($markers | Where-Object { $_.Event -ceq 'Start' -and $_.Scene -ceq $scene -and $_.StartQPC -ceq $qpc })
    if ($marks.Count -ne 1 -or $marks[0].Seconds -cne '180') { continue }
    $clock=Read-Text46 "$id\capture-clock.txt"
    if ($clock.Scene -cne $scene -or $clock.RequestedSeconds -cne '180' -or $clock.Marked -cne 'True') { continue }
    $inv=[Globalization.CultureInfo]::InvariantCulture
    try {
        $start=[DateTimeOffset]::Parse($clock.CaptureStartUTC,$inv)
        if ([DateTimeOffset]::Parse($marks[0].StartUTC,$inv) -ne $start -or
            ([DateTimeOffset]::Parse($clock.CaptureEndUTC,$inv)-$start).Ticks -ne [TimeSpan]::FromSeconds(180).Ticks) { continue }
    } catch { continue }
    $ms=$start.ToUnixTimeMilliseconds()
    if ($ms -lt 1000000000000L -or $ms -gt 9999999999999L) { continue }
    foreach ($earlier in $windows.Values) { if ([Math]::Abs($earlier-$ms) -lt 180000) { return } }
    $windows[$id]=$ms
    $groups[$id]=@{}
}
if (!$windows.Count) { return }

function New-TemplateResult46([string]$Id,[string]$Mesh,[string]$Pixel,[string]$Stride) {
    [ordered]@{
        Segment=$Id;Mode=$meta.CaptureMode;Mesh=$Mesh;Pixel=$Pixel;Stride=$Stride;FileStatus='Missing'
        InventoryStatus=$null;ActiveAtLaunch=$null;ActiveAfterObservations=$null
        Samples=0;First=0;Passed=0;Saved=0;Duplicate=0;Rejected=0;Conflict=0;Limited=0
        SessionValidated=0;PriorValidated=0;Invalidated=0;Mismatch=0;Miss=0;Revoked=0;WriteFailed=0
        ValidatedLiveAnchors=0;ValidatedHeldOutVertices=0;ExactValidated=0;MaxValidatedMilliPx=0
        AuthorizesReplay=$false;SavedMs=$null
        Scope='After original expansion. Prior uses an earlier launch. Clean reads only. Passing checks establish neither object identity nor a skipped command.'
    }
}
$totals=@{}
foreach ($id in $windows.Keys) { $totals[$id]=New-TemplateResult46 $id '' '' '' }
$snapshot=@{Status=$null;Start=$null;Active=$null}
$allowed=@(
    '443890ea4e874255,af0cbb33fc5c402f',
    '674baed2c9ef9873,86077023d6c1ec62',
    '7eefb872d56bb1d8,8c5512c9589ff899',
    'f5267481806849cf,61d47169dce53a3b'
)
function Read-Templates46 {
    $file=Join-Path $Output 'patrick-templates46.txt'
    Assert-PlainPath $file
    if (![IO.File]::Exists($file)) { return 'Missing' }
    $reader=[IO.File]::OpenText($file)
    $header='UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Source,Status,Vertices,Anchors,HeldOut,Projected,Exact,Near,ClipMatch,QuarterPixelDepth,MaxMilliPx,Active,AuthorizesReplay'
    $limit=if ($meta.CaptureMode -ceq 'Clean') { 128 } else { 8192 }
    $seen=@{}
    $count=0
    $saved=0
    try {
        $stream=$reader.BaseStream
        if (!$stream.Length -or $stream.Length -gt 3MB) { return 'Invalid' }
        [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
        if ($stream.ReadByte() -ne 10) { return 'Invalid' }
        [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
        if ($reader.ReadLine() -cne $header) { return 'Invalid' }
        if ($reader.ReadLine() -cnotmatch '\A0,0,(?:0{16},){3}0,Inventory,(Loaded|Missing|Unavailable),(?:0,){9}([0-9]{1,4}),0\z') { return 'Invalid' }
        $snapshot.Status=$Matches[1]; $snapshot.Start=[int]$Matches[2]; $snapshot.Active=$snapshot.Start
        if ($snapshot.Start -gt 1024 -or ($snapshot.Status -cne 'Loaded' -and $snapshot.Start -ne 0)) { return 'Invalid' }
        while ($null -ne ($line=$reader.ReadLine())) {
            $count++
            if ($count -gt $limit -or $line.Length -gt 240 -or $snapshot.Status -cne 'Loaded' -or
                $line -cnotmatch '\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[a-f0-9]{16},){3}[0-9]{2},(?:Learning|Prior|Session),[A-Za-z]{4,11},(?:[0-9]{1,3},){4}(?:[01],){4}[0-9]{1,8},[0-9]{1,4},0\z') { return 'Invalid' }
            $f=$line.Split(',')
            $time=[long]$f[0];$serial=$f[2];$stride=[int]$f[5];$source=$f[6];$eventName=$f[7]
            $n=[int]$f[8];$anchors=[int]$f[9];$held=[int]$f[10];$projected=[int]$f[11]
            $errorPx=[int]$f[16]; $current=[int]$f[17]
            if (![uint64]$f[1] -or $serial -ceq '0000000000000000' -or $seen.ContainsKey($serial) -or
                "$($f[3]),$($f[4])" -cnotin $allowed -or $stride -lt 20 -or $stride -gt 64 -or $stride%4 -or
                $n -lt 3 -or $n -gt 128 -or $current -gt 1024) { return 'Invalid' }
            $seen[$serial]=$true
            if ($meta.CaptureMode -ceq 'Clean') {
                # Surface predictions can keep Clean sampling while there are no active
                # full-attribute templates. In that case a miss is not a positive hit.
                if ($source -cne 'Prior' -or (!$snapshot.Start -and $eventName -cne 'Miss') -or
                    $eventName -cnotin 'Miss','Mismatch','Validated','Revoked') { return 'Invalid' }
            } elseif ($source -ceq 'Learning') {
                if ($eventName -cnotin 'First','Passed','Saved','Duplicate','Rejected','Limited','Conflict','WriteFailed') { return 'Invalid' }
            } elseif (($source -ceq 'Prior' -and !$snapshot.Start) -or ($source -ceq 'Session' -and !$saved) -or
                      $eventName -cnotin 'Validated','Invalidated','Revoked','WriteFailed') { return 'Invalid' }
            if (!$anchors) {
                if ($f[10..16] -cne '0') { return 'Invalid' }
            } elseif ($anchors -notin 3,4 -or $anchors+$held -ne $n -or $held -lt 2 -or $projected -gt $held -or
                      ($f[15] -eq '1' -and ($projected -ne $held -or $f[14] -ne '1' -or $errorPx -gt 250))) {
                return 'Invalid'
            }
            $passing=$anchors -gt 0 -and $f[13] -eq '1' -and $f[15] -eq '1'
            if (($eventName -cin 'Validated','Saved','Passed','Duplicate' -and !$passing) -or
                ($eventName -cin 'First','Rejected','Miss','Revoked' -and $anchors) -or
                ($eventName -cin 'Conflict','Invalidated','Mismatch' -and $passing)) { return 'Invalid' }
            if ($eventName -ceq 'Saved') { $snapshot.Active++;$saved++ }
            if ($eventName -cin 'Invalidated','Mismatch') { $snapshot.Active-- }
            if ($snapshot.Active -ne $current) { return 'Invalid' }
            foreach ($id in $windows.Keys) {
                if ($time -lt $windows[$id] -or ($time-$windows[$id]) -ge 180000) { continue }
                $key=$f[3..5] -join ','
                if (!$groups[$id].ContainsKey($key)) {
                    $groups[$id][$key]=New-TemplateResult46 $id $f[3] $f[4] $f[5]
                }
                foreach ($r in @($totals[$id],$groups[$id][$key])) {
                    $r.Samples++
                    if ($eventName -ceq 'Validated') {
                        $r["${source}Validated"]++
                        $r.ValidatedLiveAnchors+=$anchors
                        $r.ValidatedHeldOutVertices+=$held
                        $r.ExactValidated+=[int]$f[12]
                        $r.MaxValidatedMilliPx=[Math]::Max($r.MaxValidatedMilliPx,$errorPx)
                    } else { $r[$eventName]++ }
                }
            }
        }
        if ($count -ge $limit) { return 'AtLimit' }
        if ($count) { return 'Sampled' }
        return 'InventoryOnly'
    } catch { return 'Invalid' }
    finally { $reader.Dispose() }
}
$fileStatus=Read-Templates46
$rows=foreach ($id in $windows.Keys) {
    if ($fileStatus -in 'Invalid','Missing') {
        $r=New-TemplateResult46 $id '' '' ''
        $r.FileStatus=$fileStatus
        [pscustomobject]$r
        continue
    }
    foreach ($r in @($totals[$id]) + @($groups[$id].Values)) {
        $r.FileStatus=$fileStatus
        $r.InventoryStatus=$snapshot.Status
        $r.ActiveAtLaunch=$snapshot.Start
        $r.ActiveAfterObservations=$snapshot.Active
        [pscustomobject]$r
    }
}
$rows | Where-Object { !$_.Mesh } | Export-Csv -LiteralPath $dest -NoTypeInformation
if (@($rows | Where-Object Mesh).Count) {
    $rows | Where-Object Mesh | Sort-Object Segment,Mesh,Pixel,Stride | Export-Csv -LiteralPath $pairs -NoTypeInformation
}
foreach ($r in ($rows | Where-Object { !$_.Mesh })) {
    if ($r.FileStatus -in 'Sampled','AtLimit','InventoryOnly' -and $r.InventoryStatus -ceq 'Loaded') {
        Write-Host "  Local templates    Loaded $($r.ActiveAtLaunch)    Saved $($r.Saved)    Prior matches after expansion $($r.PriorValidated)    Session matches $($r.SessionValidated)"
    } else { Write-Host "  Local template evidence    $fileStatus    $($r.InventoryStatus)" }
}
