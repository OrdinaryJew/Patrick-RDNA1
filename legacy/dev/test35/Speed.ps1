# Score PresentMon windows against the modes actually recorded by the native
# runtime. Keep each Manual capture independent, including repeated drives.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
$summaryPath=Join-Path $Output 'test35-speed.csv'
$windowPath=Join-Path $Output 'test35-speed-windows.csv'
$blockPath=Join-Path $Output 'test35-speed-blocks.csv'
foreach ($path in $summaryPath,$windowPath,$blockPath) {
    if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
}
function Read-Speed35([string]$Path) {
    if ([IO.File]::Exists($Path) -and [IO.FileInfo]::new($Path).Length -le 2MB) {
        Import-Csv -LiteralPath $Path
    }
}
if (![IO.File]::Exists("$Output\active-profile.txt")) { return }
$meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
$rotate=$meta.SpeedMode -ceq 'Rotate'
if ($meta.Generation -ne '35' -or $meta.Trial -ne 'PatrickUnified' -or
    $meta.ManualSeconds -ne '180' -or $meta.FrameGeneration -ne 'Off') { return }
if ($rotate) {
    if ($meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -ne 'True') { return }
} elseif ($meta.SpeedMode -cnotin 'Combined','Reference' -or
    $meta.CaptureMode -cne 'Clean' -or $meta.ProfileGpu -ne 'False') { return }
$size=@(Read-Speed35 "$Output\resolution.csv")
if ($size.Count -ne 1 -or $size[0].Matched -ne 'True' -or $size[0].FirstQueryPin -ne 'True' -or
    $size[0].Output -ne '1920x1080' -or $size[0].Internal -ne '1920x1080' -or
    $size[0].FirstInternal -ne '1920x1080') { return }

$phases='Reference','Compute','Combined'
$channels=[ordered]@{Reference='reference'; Compute='compute'; Combined='combined'
    LowHeld='low_held'; HalfHeld='half_held'; FullHeld='full_held'; Shadows='shadows'
    LowRuns='low_runs'; HalfRuns='half_runs'; FullRuns='full_runs'}
function Get-SpeedWindows35($drive) {
    $folder=Join-Path $Output $drive.Segment
    $frames=@(Read-Speed35 "$folder\frame-windows.csv")
    $native=@(Read-Speed35 "$folder\bottleneck-windows.csv")
    if ($frames.Count -ne 18 -or $native.Count -ne 18) { return }
    $grid='\A(?:0|[1-9]0|1[0-7]0)\z'
    $times=@{}
    $count=0
    foreach ($f in $frames) {
        if ($f.StartSecond -notmatch $grid -or $times.ContainsKey($f.StartSecond) -or
            $f.Complete -ne 'True' -or $f.Frames -notmatch '^[1-9]\d{0,6}$' -or
            $f.MeanFrameMs -notmatch '^\d{1,6}(\.\d{1,12})?$' -or [double]$f.MeanFrameMs -le 0) { return }
        $times[$f.StartSecond]=$f
        $count+=[int]$f.Frames
    }
    if ($count -ne [int]$drive.Rows) { return }
    $indexed=@{}
    foreach ($r in $native) {
        $s=$r.StartSecond
        if ($s -notmatch $grid -or $indexed.ContainsKey($s) -or $r.Complete -ne 'True' -or
            $r.NativeSamples -notmatch '^[1-9]\d{0,6}$') { return }
        $f=$times[$s]
        $data=[ordered]@{Segment=$drive.Segment; Mode=$drive.Mode; Block=1+[int][math]::Floor([int]$s/30)
            StartSecond=[int]$s; Phase='Unresolved'; Frames=[int]$f.Frames; MeanMs=[double]$f.MeanFrameMs
            NativeSamples=[int]$r.NativeSamples; MajorityPct=$null}
        foreach ($k in $channels.Keys) {
            $raw=$r.('speed35_'+$channels[$k]+'_delta')
            if ($raw -notmatch '^\d{1,12}$') { return }
            $data[$k]=[long]$raw
        }
        $marks=$data.Reference+$data.Compute+$data.Combined
        if ($marks -gt $data.NativeSamples+2) { return }
        # Include unmarked startup frames in the denominator. A few observed
        # frames must never establish the label for an entire ten seconds.
        $denominator=[math]::Max([long]$data.Frames,[math]::Max([long]$data.NativeSamples,[long]$marks))
        foreach ($phase in $phases) {
            if (4*$data[$phase] -gt 3*$denominator) {
                $data.Phase=$phase
                $data.MajorityPct=[math]::Round(100.0*$data[$phase]/$denominator,2)
            }
        }
        $data.ComputeHeld=$data.LowHeld+$data.HalfHeld+$data.FullHeld
        $data.ComputeRuns=$data.LowRuns+$data.HalfRuns+$data.FullRuns
        # Combined can fall back to Reference when the demanding scene
        # disappears. The standalone Compute phase belongs to rotations only.
        if (!$rotate -and ($data.Phase -cne $meta.SpeedMode -or $data.Compute -or
            ($data.Phase -eq 'Reference' -and ($data.Combined -or $data.ComputeHeld -or $data.Shadows)))) { return }
        $indexed[$s]=[pscustomobject]$data
    }
    $indexed.Values | Sort-Object StartSecond
}

$allWindows=@()
$allBlocks=@()
$results=@()
$captures=@(Read-Speed35 "$Output\test35-capture.csv")
foreach ($drive in $captures) {
    if ($drive.Segment -cnotmatch '\AManual\d{1,6}-\d{1,20}\z' -or $drive.Mode -cne $meta.CaptureMode -or
        $drive.Status -cne 'Complete' -or $drive.ManualComplete -ne 'True' -or
        $drive.BenchmarkEligible -ne 'True' -or $drive.Rows -notmatch '^[1-9]\d{0,7}$' -or
        @($captures | Where-Object Segment -eq $drive.Segment).Count -ne 1) { continue }
    $windows=@(Get-SpeedWindows35 $drive)
    if ($windows.Count -ne 18) {
        Write-Warning "Patrick Speed    $($drive.Segment)    Missing or conflicting frame and mode counters. Timing comparison omitted."
        continue
    }
    $allWindows+=$windows
    $scored=@()
    $blocks=@()
    if ($rotate) {
        foreach ($id in 1..6) {
            $triple=@($windows | Where-Object Block -eq $id)
            $byPhase=@{}
            foreach ($w in $triple) { $byPhase[$w.Phase]=$w }
            $row=[ordered]@{Segment=$drive.Segment; Block=$id; StartSecond=30*($id-1)
                Order=($triple.Phase -join '/'); Matched=$false; ReferenceMs=$null
                ComputeMs=$null; CombinedMs=$null; ComputeSavedMs=$null; CombinedSavedMs=$null
                ComputeHeld=$null; CombinedHeld=$null; CombinedShadows=$null}
            if ($byPhase.Count -eq 3 -and !$byPhase.ContainsKey('Unresolved')) {
                $row.Matched=$true
                $scored+=$triple
                $row.ReferenceMs=$byPhase.Reference.MeanMs
                $row.ComputeMs=$byPhase.Compute.MeanMs
                $row.CombinedMs=$byPhase.Combined.MeanMs
                $row.ComputeHeld=$byPhase.Compute.ComputeHeld
                $row.CombinedHeld=$byPhase.Combined.ComputeHeld
                $row.CombinedShadows=$byPhase.Combined.Shadows
                if ($row.ComputeHeld) { $row.ComputeSavedMs=[math]::Round($row.ReferenceMs-$row.ComputeMs,6) }
                if ($row.CombinedHeld -and $row.CombinedShadows) {
                    $row.CombinedSavedMs=[math]::Round($row.ReferenceMs-$row.CombinedMs,6)
                }
            }
            $blocks+=[pscustomobject]$row
        }
        $allBlocks+=$blocks
        if ($scored.Count -lt 18) {
            Write-Warning "Patrick Speed    $($drive.Segment)    Matched $($scored.Count/3) of 6 rotations. Incomplete blocks excluded."
        }
    } else { $scored=$windows }
    foreach ($phase in $phases) {
        $group=@($scored | Where-Object Phase -eq $phase)
        if (!$group.Count) { continue }
        $n=0
        $duration=0.0
        foreach ($w in $group) {
            $n+=$w.Frames
            $duration+=$w.Frames*$w.MeanMs
        }
        $record=[ordered]@{Segment=$drive.Segment; Mode=$drive.Mode; Phase=$phase
            Windows=$group.Count; Frames=$n; MeanMs=[math]::Round($duration/$n,4)
            FPS=[math]::Round(1000.0*$n/$duration,3); ComparisonBlocks=$null
            MedianSavedMs=$null; Wins=$null; Status='Steady mode. No paired comparison'}
        foreach ($field in 'NativeSamples','Reference','Compute','Combined','LowHeld','HalfHeld','FullHeld','Shadows','LowRuns','HalfRuns','FullRuns','ComputeHeld','ComputeRuns') {
            $record[$field]=[long]($group | Measure-Object -Property $field -Sum).Sum
        }
        if ($rotate -and $phase -eq 'Reference') { $record.Status='Within-block reference' }
        elseif ($rotate) {
            $key=$phase+'SavedMs'
            $diffs=@($blocks | Where-Object { $null -ne $_.$key } | ForEach-Object { [double]$_.$key } | Sort-Object)
            $record.ComparisonBlocks=$diffs.Count
            $record.Status='No block demonstrated the requested reductions'
            if ($diffs.Count) {
                $mid=[int][math]::Floor($diffs.Count/2)
                $record.MedianSavedMs=[math]::Round(($diffs[$mid]+$diffs[$diffs.Count-1-$mid])/2.0,4)
                $record.Wins=@($diffs | Where-Object { $_ -gt 0 }).Count
                $record.Status='Descriptive only. Positive median favors this phase'
            }
        } elseif ($phase -eq 'Combined' -and (!$record.ComputeHeld -or !$record.Shadows)) {
            $record.Status='One or more requested reductions were unobserved'
        }
        $record.Scope=if ($rotate) {
            'Timings and counts cover majority windows in complete triplets, including transitions. Median and wins require observed reductions against the same block reference. Scenery and traffic vary.'
        } else { 'Single requested mode. Combined may fall back to Reference. Separate drives can differ in traffic and scenery.' }
        $results+=[pscustomobject]$record
        Write-Host "Patrick Speed    $($drive.Segment)    $phase    $($record.MeanMs) ms    $($record.FPS) FPS    $($record.Windows) windows"
        if ($record.ComparisonBlocks) {
            Write-Host "  Median saved    $($record.MedianSavedMs) ms    Faster in $($record.Wins)/$($record.ComparisonBlocks) blocks    Traffic and scenery vary."
        } elseif ($phase -ne 'Reference') { Write-Host "  $($record.Status)" }
    }
}
if ($allWindows.Count) { $allWindows | Export-Csv -LiteralPath $windowPath -NoTypeInformation -Encoding UTF8 }
if ($allBlocks.Count) { $allBlocks | Export-Csv -LiteralPath $blockPath -NoTypeInformation -Encoding UTF8 }
if ($results.Count) { $results | Export-Csv -LiteralPath $summaryPath -NoTypeInformation -Encoding UTF8 }
