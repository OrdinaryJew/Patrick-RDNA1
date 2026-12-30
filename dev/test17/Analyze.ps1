# The common analyzer owns PresentMon qualification, pressure, spikes,
# bindings and shader-pair coverage. Keep Test 16 available for controls.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$meta=Get-Content "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
if ($meta.Generation -notin '17','18','19','20','21','22','23','24','25','26','27','28','29','30','31','32','33','34','35','36','37','38','39','40','41','42','43','44','45','46','47','48','49','50','51','52','53','54','55','56','57','58','59','60','61','62') { throw 'Expected a Test 17 through 62 recording.' }
& "$PSScriptRoot\..\test16\Analyze.ps1" -Output $Output
foreach ($kind in 'assets','decisions','impact','peaks','paths','memory','deadlines') {
    $shared=Join-Path $Output "test16-$kind.csv"
    if (Test-Path -LiteralPath $shared -PathType Leaf) {
        Move-Item -LiteralPath $shared -Destination "$Output\test$($meta.Generation)-$kind.csv" -Force
    }
}
& "$PSScriptRoot\Topology.ps1" -Output $Output

# Keep every compilation, including alternative lowering choices. These are
# opportunities seen in the translator, never dynamic dispatch counts.
$preload=Join-Path $Output 'patrick-preload.txt'
if (Test-Path -LiteralPath $preload -PathType Leaf) {
    $reports=foreach ($line in [IO.File]::ReadLines($preload)) {
        if ($line -cnotmatch '^Patrick compute17 shader=([a-f0-9]{16}) ') { continue }
        $row=[ordered]@{shader=$Matches[1]}
        foreach ($part in [regex]::Matches($line,' ([a-z_]+)=([0-9]+)(?= |$)')) {
            $row[$part.Groups[1].Value]=$part.Groups[2].Value
        }
        if ($row.Contains('dxil_bytes')) { [pscustomobject]$row }
    }
    if ($reports) { $reports | Export-Csv "$Output\test$($meta.Generation)-compute-compilations.csv" -NoTypeInformation }
}
