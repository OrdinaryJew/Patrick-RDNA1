# These independent samples can narrow a follow-up probe. They do not
# identify an object, prove input stability, or grant a replay key.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$dest=Join-Path $Output 'test29-bindings.csv'
if ([IO.File]::Exists($dest)) { Remove-Item -LiteralPath $dest -Force }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '29' -or $meta.ProfileGpu -ne 'True' -or $meta.CoarseGpu -ne 'False' -or
    $meta.CaptureMode -ne 'Diagnostic') { return }

function Read-Rows25([string]$Name,[long]$Limit=16MB) {
    $file=Join-Path $Output $Name
    if ([IO.File]::Exists($file) -and [IO.FileInfo]::new($file).Length -le $Limit) {
        Import-Csv -LiteralPath $file
    }
}
# Independent producers use their own sampling clocks. Only correlate
# validated reports for one manual drive. Missing evidence stays visible.
$receipt=@(Read-Rows25 'test29-capture.csv' 1MB)
if ($receipt.Count -ne 1 -or $receipt[0].Mode -ne 'Diagnostic' -or $receipt[0].Status -ne 'Complete' -or
    $receipt[0].ManualComplete -ne 'True' -or $receipt[0].BenchmarkEligible -ne 'True' -or
    $receipt[0].Segment -cnotmatch '^Manual[0-9]{1,6}-[1-9][0-9]{0,19}$') { return }
$segment=$receipt[0].Segment
$pairs=@{}
function Get-Pair25([string]$Mesh,[string]$Pixel) {
    $key=$Mesh+'/'+$Pixel
    if ($key -cnotmatch '^[a-f0-9]{16}/[a-f0-9]{16}$') { return }
    if (!$pairs.ContainsKey($key)) {
        $pairs[$key]=@{Mesh=$Mesh;Pixel=$Pixel;Sources=@{};Stages=@{};Bad=$false}
    }
    return $pairs[$key]
}
# Include timed pairs which have no first-group or source samples at all.
$gpu=@(Read-Rows25 "$segment\gpu-summary.csv" 1MB)
if ($gpu.Count -eq 1 -and $gpu[0].TimingStatus -eq 'OK' -and $gpu[0].LostMarks -eq '0' -and
    $gpu[0].Frames -match '^[1-9]\d{0,6}$' -and $gpu[0].Windows -match '^[1-9]\d{0,5}$' -and
    $gpu[0].CoveragePct -match '^\d{1,3}(\.\d+)?$' -and [double]$gpu[0].CoveragePct -ge 90 -and [double]$gpu[0].CoveragePct -le 100) {
    foreach ($r in (Read-Rows25 "$segment\mesh-sensitivity.csv" 4MB)) {
        if ($r.Program -cnotmatch '^mesh (compute|raster): \[mesh ([0-9a-f]{16}), pixel ([0-9a-f]{16})\]$') { continue }
        $stage=$Matches[1]
        $p=Get-Pair25 $Matches[2] $Matches[3]
        $p.Stages[$stage]=if (!$p.Stages.ContainsKey($stage) -and $r.TimingStatus -eq 'OK' -and
            $r.Frames -eq $gpu[0].Frames -and $r.Windows -eq $gpu[0].Windows -and
            $r.MeanMs -match '^\d{1,6}(\.\d{1,12})?([eE]-\d{1,2})?$') { [double]$r.MeanMs }
    }
}
foreach ($r in (Read-Rows25 'test29-pages.csv')) {
    if ($r.Segment -cne $segment) { continue }
    $p=Get-Pair25 $r.Mesh $r.Pixel
    if ($p) { $p.Page=if (!$p.ContainsKey('Page')) { $r } }
}
foreach ($r in (Read-Rows25 'test29-sources.csv')) {
    if ($r.DriveSegment -cne $segment -or $r.DriveSeen -eq '0') { continue }
    $p=Get-Pair25 $r.Mesh $r.Pixel
    if (!$p) { continue }
    # Keep direct and indirect views of the same slot separate.
    $mode=if ($r.Indirect -eq 'True') { 'I' } else { 'D' }
    $site=$mode+'/'+$r.Source+'/'+$r.Slot+'/'+$r.TableDword
    $counts=@($r.DriveSeen,$r.DriveFull,$r.DrivePartial,$r.DriveUnavailable,$r.DriveSameFull,$r.DriveChanged,
        $r.DriveStableWithBindingChange,$r.DriveUnknownArguments,$r.DriveChangedArguments)
    if ($site -cnotmatch '^[ID]/(Root|Table|Dispatch)/\d{1,3}/\d{1,10}$' -or $r.Indirect -notin 'True','False' -or
        $p.Sources.ContainsKey($site) -or ($counts -notmatch '^\d{1,15}$').Count -or
        [long]$counts[1]+[long]$counts[2]+[long]$counts[3] -ne [long]$counts[0] -or
        [long]$counts[4] -gt [long]$counts[1] -or [long]$counts[6] -gt [long]$counts[4]) {
        $p.Bad=$true; continue
    }
    if ($r.RejectedRows -ne '0' -or $r.DroppedSamples -ne '0' -or $r.AtRowLimit -ne 'False' -or $r.HistoryResets -ne '0') { $p.Bad=$true }
    $p.Sources[$site]=[long[]]$counts
}
$writers=@{}
foreach ($r in (Read-Rows25 'test29-writers.csv' 32MB)) {
    if ($r.Segment -cne $segment -or $r.Reader -cnotin 'DispatchX','MeshInput' -or
        $r.Mesh -cnotmatch '^[a-f0-9]{16}$' -or $r.Program -cnotmatch '^[a-f0-9]{16}$') { continue }
    $key=$r.Mesh+'/'+$r.Reader
    if (!$writers.ContainsKey($key)) { $writers[$key]=@{} }
    $writers[$key][$r.Program]=$true
}
$rows=foreach ($p in $pairs.Values) {
    $argsKey=$p.Mesh+'/DispatchX'; $inputKey=$p.Mesh+'/MeshInput'
    $n=[long[]]::new(9)
    $repeat=@(); $partial=@(); $blocked=@(); $changed=@(); $dispatch=0L; $unknown=0L
    $indirect=[bool]([long]$p.Page.Indirect)
    foreach ($site in ($p.Sources.Keys | Sort-Object)) {
        $c=$p.Sources[$site]
        if ($site.StartsWith('I/')) { $indirect=$true }
        if ($site -like '*/Dispatch/*') { $dispatch+=$c[0]; $unknown+=$c[7]; continue }
        for ($i=0; $i -lt $n.Length; $i++) { $n[$i]+=$c[$i] }
        if ($c[4]) { $repeat+=$site }
        if ($c[2]) { $partial+=$site }
        if ($c[3]) { $blocked+=$site }
        if ($c[5]) { $changed+=$site }
    }
    $probe=if ($p.Bad) { 'Check missing or inconsistent input samples' }
        elseif ([long]$p.Page.IndexMismatches) { 'Investigate index mismatch' }
        elseif (!$p.Page) { 'Sample first-group outputs' }
        elseif (!$n[0]) { 'Trace roots and tables for this pair' }
        elseif ($indirect -and $writers.ContainsKey($argsKey)) { 'Trace candidate writer through final GPU dispatch arguments' }
        elseif ($indirect) { 'Capture indirect argument buffer and writer' }
        elseif ($n[5] -or $n[8]) { 'Separate variable inputs from reusable ranges' }
        elseif ($n[2] -or $n[3]) { 'Resolve missing ranges and write versions' }
        else { 'Validate all groups and inputs together on GPU' }
    [pscustomobject]@{
        Segment=$segment; Mesh=$p.Mesh; Pixel=$p.Pixel
        WholePairComputeMs=$p.Stages.compute; WholePairRasterMs=$p.Stages.raster
        LiveFirstGroups=$p.Page.VerifiedLiveFirstGroups; SourceKeyPresent=$p.Page.SourceKeyPresent
        IndexMismatches=$p.Page.IndexMismatches; DirectSingle=$p.Page.DirectSingle
        DirectMulti=$p.Page.DirectMulti; IndirectGroupsSampled=$p.Page.Indirect
        InputSamples=$n[0]; Full=$n[1]; Partial=$n[2]; Unavailable=$n[3]; SameFull=$n[4]
        Changed=$n[5]; SameFullAcrossBindingChanges=$n[6]; UnknownArgumentInputs=$n[7]; ChangedArgumentInputs=$n[8]
        DispatchXSamples=$dispatch; DispatchXUnknown=$unknown
        RepeatedSites=($repeat -join '|'); PartialSites=($partial -join '|')
        UnavailableSites=($blocked -join '|'); ChangingSites=($changed -join '|')
        MeshShaderDispatchXWriters=$(if ($writers.ContainsKey($argsKey)) { ($writers[$argsKey].Keys | Sort-Object) -join '|' })
        MeshShaderInputWriters=$(if ($writers.ContainsKey($inputKey)) { ($writers[$inputKey].Keys | Sort-Object) -join '|' })
        InputWarning=$p.Bad; FollowUp=$probe; AuthorizesReplay=$false
    }
}
if ($rows) {
    $rows | Sort-Object @{Expression='WholePairComputeMs';Descending=$true},Mesh,Pixel |
        Export-Csv -LiteralPath $dest -NoTypeInformation -Encoding UTF8
}
