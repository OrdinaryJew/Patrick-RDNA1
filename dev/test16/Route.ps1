# Compare the same programs on the main queue only. The reference is the
# Test 15 AMD drive. Missing work is never counted as a zero-cost sample.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.ProfileGpu -ne 'True') { return }
$reference=Import-Csv "$PSScriptRoot\route-costs.csv"
$native=$false
if (Test-Path "$Output\resolution.csv") {
    $res=Import-Csv "$Output\resolution.csv" | Select-Object -First 1
    $native=$res.Matched -eq 'True' -and $res.FirstQueryPin -eq 'True' -and
        $res.FirstInternal -eq '1920x1080' -and $res.Internal -eq '1920x1080' -and $res.Output -eq '1920x1080'
}
$peaks=@(if (Test-Path "$Output\test16-peaks.csv") { Import-Csv "$Output\test16-peaks.csv" })
foreach ($dir in (Get-ChildItem -LiteralPath $Output -Directory -Filter 'Manual*')) {
    $data=@{}
    foreach ($stage in 'mesh','compute') {
        $table=Join-Path $dir.FullName "$stage-sensitivity.csv"
        if (!(Test-Path -LiteralPath $table)) { continue }
        foreach ($row in (Import-Csv -LiteralPath $table)) {
            if (!$row.Program) { continue }
            if ($data.ContainsKey($row.Program)) { $data[$row.Program]=$null }
            else { $data[$row.Program]=$row }
        }
    }
    if (!$data.Count) { continue }
    $work=Join-Path $dir.FullName 'workload-summary.csv'
    $ok=(Test-Path $work) -and (Import-Csv $work | Select-Object -First 1).Checks -eq 'OK'
    $timing=@($peaks | Where-Object { $_.Segment -eq $dir.Name -and $_.Complete -eq 'True' })
    $matched=$meta.CaptureMode -eq 'AMD Profile' -and $meta.Scene -eq 'Driving' -and
        $native -and $ok -and $timing.Count -eq 1 -and $meta.TraceTriggerFrame -eq '4750'
    $rows=foreach ($base in $reference) {
        $name=if ($base.Pixel) { "$($base.Stage): [mesh $($base.Shader), pixel $($base.Pixel)]" } else { $base.Shader }
        $sample=$data[$name]
        $usable=$matched -and $sample.TimingStatus -eq 'OK' -and $sample.MeanMs -match '^\d+(\.\d+)?([eE][-+]?\d+)?$'
        [pscustomobject]@{
            Stage=$base.Stage; Shader=$base.Shader; Pixel=$base.Pixel
            Mode=$meta.CaptureMode; Observed=($null -ne $sample); TimingStatus=$sample.TimingStatus
            Frames=$sample.Frames; ActiveWindows=$sample.ActiveWindows; Windows=$sample.Windows
            MeanMs=$sample.MeanMs; SpansPerFrame=$sample.SpansPerFrame; LongestSpanMs=$sample.LongestSpanMs
            T15AmdMeanMs=$base.T15MeanMs; T15AmdSpansPerFrame=$base.T15SpansPerFrame
            DeltaMs=$(if ($usable) { [math]::Round(([double]$sample.MeanMs-[double]$base.T15MeanMs),6) })
        }
    }
    $rows | Export-Csv -LiteralPath "$($dir.FullName)\route-costs.csv" -NoTypeInformation -Encoding UTF8
}
