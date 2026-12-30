[CmdletBinding()]
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
$names='test47-consumers.csv','test47-producers.csv'
foreach ($name in $names) { [IO.File]::Delete((Join-Path $Output $name)) }
$profile=Join-Path $Output 'active-profile.txt'
if (![IO.File]::Exists($profile)) { return }
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -ne '47' -or $meta.CaptureMode -cne 'Diagnostic' -or
    $meta.ProfileGpu -ne 'True' -or $meta.Static41 -cne 'Candidate') { return }
# The existing timeline reader streams the reduced reports only. This adds
# no GPU queries or reads of native frame traces.
foreach ($source in 'census-health','dependencies','compute-inventory','gate-pairs','static-pairs') {
    $path=Join-Path $Output "test47-$source.csv"
    if (![IO.File]::Exists($path)) { if ($source -in 'gate-pairs','static-pairs') { continue }; return }
    if ([IO.FileInfo]::new($path).Length -gt 64MB) { throw "Unexpected size for $source" }
}
if (!('Patrick.Test47.Timeline38' -as [type])) {
    if ($PSVersionTable.PSVersion.Major -le 5) {
        Add-Type -Path "$PSScriptRoot\Timeline38.cs" -ReferencedAssemblies 'System.dll','System.Core.dll'
    } else {
        Add-Type -Path "$PSScriptRoot\Timeline38.cs"
    }
}
$temp=Join-Path $Output ('.consumers41-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
try {
    [Patrick.Test47.Timeline38]::Consumers41($Output,$temp)
    foreach ($name in $names) {
        $from=Join-Path $temp $name
        if ([IO.File]::Exists($from)) { [IO.File]::Move($from,(Join-Path $Output $name)) }
    }
} finally {
    foreach ($name in $names) { [IO.File]::Delete((Join-Path $temp $name)) }
    [IO.Directory]::Delete($temp)
}
$report=Join-Path $Output 'test47-consumers.csv'
if ([IO.File]::Exists($report)) {
    foreach ($s in @(Import-Csv -LiteralPath $report | Where-Object { $_.Mesh -ceq 'All' -and $_.WriterQueue -ceq 'Main' })) {
        Write-Host "Patrick Compute    $($s.Segment)    Possible mesh writers $($s.PossibleWriters)    Other readers $($s.WithNonMeshReaders)    Savings unknown"
    }
}
