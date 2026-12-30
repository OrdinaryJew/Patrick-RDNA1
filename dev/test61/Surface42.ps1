# Diagnostic feedback only. The local queue selects future input probes.
# It carries no offsets, resource addresses or permission to draw.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Output,
    [Parameter(Mandatory)][string]$Cache,
    [Parameter(Mandatory)][object]$Study,
    [hashtable]$Compute=@{},
    [hashtable]$Sites=@{}
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\test1\Storage.ps1"
$profilePath=Join-Path $Output 'active-profile.txt'
Assert-PlainPath $profilePath
$metadata=Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-StringData
if ($metadata.Generation -ne '61' -or $metadata.ProfileGpu -ne 'True' -or $metadata.Proof35 -ne 'True' -or
    $metadata.CaptureMode -ne 'Diagnostic' -or $Study.Counts.Publication -cne 'Verified local charts' -or
    $Study.Counts.TaggedRecords -lt 1) { return }

$private=Join-Path $Cache 'PatrickGeometry24\pc-probes42.local'
$report=Join-Path $Output 'test61-surface-probes.csv'
$events=Join-Path $Output 'test61-surface-events.csv'
foreach ($path in $private,$report,$events) { Assert-PlainPath $path }
$results=[IO.Path]::GetFullPath($Output).TrimEnd([char[]]'\/')+[IO.Path]::DirectorySeparatorChar
if ([IO.Path]::GetFullPath($private).StartsWith($results,[StringComparison]::OrdinalIgnoreCase)) {
    throw 'The surface probe list must stay outside the results directory.'
}
if ($Study.Events.Count) {
    $Study.Events | Select-Object *,@{n='PriorStoreId';e={$Study.Counts.PriorStoreId}},
        @{n='PublishedStoreId';e={$Study.Counts.PublishedStoreId}},
        @{n='Scope';e={'Match positive row and store ID across reports. Projected before depth testing. No object identity or savings inferred.'}} |
        Export-Csv -LiteralPath $events -NoTypeInformation -Encoding UTF8
}

# Preserve unused slots from an earlier drive through sparse discoveries.
# Reject the entire previous queue on malformed bytes, truncation or duplicates.
$prior=@{}
$before=''
if ([IO.File]::Exists($private) -and [IO.FileInfo]::new($private).Length -le 816) {
    $bytes=[IO.File]::ReadAllBytes($private)
    $before=[Text.Encoding]::ASCII.GetString($bytes)
    if ($before -cmatch '\A(?:[0-9a-f]{16},[0-9a-f]{16}\n){1,24}\z') {
        foreach ($key in $before.TrimEnd([char]10).Split([char]10)) {
            if ($prior.ContainsKey($key) -or $key.Contains('0000000000000000')) { $prior.Clear(); break }
            $prior[$key]=$true
        }
    }
}
$pool=@{}
function Get-SurfaceEntry42([string]$Key) {
    if ($Key -cnotmatch '\A[0-9a-f]{16},[0-9a-f]{16}\z' -or $Key.Contains('0000000000000000')) {
        throw 'Invalid shader pair in surface observations.'
    }
    if (!$pool.ContainsKey($Key)) {
        $pair=$Key.Replace(',','/')
        $cost=0.0
        if ($Compute[$pair] -cmatch '^[0-9]{1,6}(\.[0-9]{1,12})?$') {
            $cost=[double]::Parse($Compute[$pair],[Globalization.CultureInfo]::InvariantCulture)
        }
        $pool[$Key]=[pscustomobject][ordered]@{
            Mesh=$Key.Substring(0,16); Pixel=$Key.Substring(17); Reserved=$false
            InPreviousList=$prior.ContainsKey($Key); Priority=0; Reason='Earlier diagnostic'
            GuardrailCandidates=0; PeakGuardrailSpan1080p=0; GuardrailProbe=$false
            CandidateCharts=0; ChangingView=0; ChangingBroadView=0; ChangingWithAttributeDrift=0
            UniformShift=0; FixedProjection=0; AmbiguousPrior=0; PeakCandidatePixels=0
            SourceSites=if ($Sites[$pair]) { ($Sites[$pair].Keys | Sort-Object) -join ' ' } else { '' }
            ManualWholePairComputeMs=$Compute[$pair]; CostSort=$cost
            AuthorizesReplay=$false
        }
    }
    return $pool[$Key]
}
foreach ($key in $prior.Keys) { [void](Get-SurfaceEntry42 $key) }
# Reserve three diverse probes even if only a few tagged surfaces are seen.
# ff2a matched after expansion. e2bf had repeat attributes and a blocked view.
# f526 filled the lower-center area without proof of a changing viewpoint.
foreach ($key in 'ff2afa5e9a460ff0,3084ebdc38f9b9ec','e2bfb4680f41ceec,3c62430c3db42328','f5267481806849cf,61d47169dce53a3b') {
    $item=Get-SurfaceEntry42 $key
    $item.Reserved=$true
    $item.Reason='Input investigation'
}
foreach ($row in $Study.Pairs) {
    if ((!$row.CandidateCharts -and !$row.GuardrailCandidates) -or !$row.TaggedRecords) { continue }
    $item=Get-SurfaceEntry42 "$($row.Mesh),$($row.Pixel)"
    foreach ($field in 'GuardrailCandidates','CandidateCharts','ChangingView','ChangingBroadView','ChangingWithAttributeDrift','UniformShift','FixedProjection','AmbiguousPrior') {
        $item.$field+=[int]$row.$field
    }
    $item.PeakGuardrailSpan1080p=[Math]::Max($item.PeakGuardrailSpan1080p,[int]$row.PeakGuardrailSpan1080p)
    $item.PeakCandidatePixels=[Math]::Max($item.PeakCandidatePixels,[int]$row.PeakCandidatePixels)
}
foreach ($item in $pool.Values) {
    if ($item.ChangingBroadView) { $item.Priority=6; $item.Reason='Broad matching surface with changing projection' }
    elseif ($item.ChangingView) { $item.Priority=5; $item.Reason='Matching surface with changing projection' }
    elseif ($item.ChangingWithAttributeDrift) { $item.Priority=4; $item.Reason='Investigate changing attribute words' }
    elseif ($item.CandidateCharts -gt ($item.UniformShift+$item.FixedProjection+$item.AmbiguousPrior)) {
        $item.Priority=3; $item.Reason='Investigate projected surface'
    }
    elseif ($item.AmbiguousPrior) { $item.Priority=2; $item.Reason='Resolve ambiguous prior geometry' }
    elseif ($item.CandidateCharts) { $item.Priority=1; $item.Reason='Stationary or uniform motion only' }
    elseif ($item.GuardrailCandidates -and !$item.Reserved) { $item.Reason='Projected guardrail candidate' }
}
# Keep the three fixed probes ahead of new leads. Give at most two
# additional slots to projected side bands. Other candidates must qualify
# independently as road leads or come from the earlier queue.
$sideProbes=@($pool.Values | Where-Object { !$_.Reserved -and $_.GuardrailCandidates -gt 0 } |
    Sort-Object GuardrailCandidates,PeakGuardrailSpan1080p,Mesh,Pixel -Descending | Select-Object -First 2)
foreach ($item in $sideProbes) {
    $item.GuardrailProbe=$true
    $item.Reason='Projected guardrail candidate'
}
# Sort per distinct pair. A pair's GPU timing covers all uses of its shaders.
# Never sum these costs across layouts or report them as recovered frame time.
$ranked=@($pool.Values | Sort-Object Reserved,GuardrailProbe,Priority,ChangingView,CostSort,PeakCandidatePixels,Mesh,Pixel -Descending)
$chosen=@($ranked | Where-Object { $_.Reserved -or $_.GuardrailProbe -or $_.CandidateCharts -or $_.InPreviousList } |
    Select-Object -First 24)
$body=($chosen | ForEach-Object { "$($_.Mesh),$($_.Pixel)" }) -join ([char]10)
$body+=[char]10
if ($body -cne $before) {
    $temp=$private+'.'+[Guid]::NewGuid().ToString('N')+'.partial'
    $backup=$temp+'.old'
    $created=$false
    try {
        $file=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        $created=$true
        try {
            $data=[Text.Encoding]::ASCII.GetBytes($body)
            $file.Write($data,0,$data.Length)
            $file.Flush($true)
        } finally { $file.Dispose() }
        if ([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($temp)) -cne $body) {
            throw 'Surface probe verification failed.'
        }
        Assert-PlainPath $private
        if ([IO.File]::Exists($private)) {
            [IO.File]::Replace($temp,$private,$backup)
            [IO.File]::Delete($backup)
        } else { [IO.File]::Move($temp,$private) }
    } finally {
        if ($created -and [IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}
$selected=@{}
foreach ($row in $chosen) { $selected["$($row.Mesh)/$($row.Pixel)"]=$true }
$ranked | Select-Object -Property *,@{n='SelectedNextLaunch';e={$selected.ContainsKey("$($_.Mesh)/$($_.Pixel)")}} -ExcludeProperty CostSort |
    Export-Csv -LiteralPath $report -NoTypeInformation -Encoding UTF8
Write-Host "Patrick Assets    Next launch probes $($chosen.Count)    Changed-view charts $(($chosen | Measure-Object ChangingView -Sum).Sum)    Probe selection grants no replay permission."
