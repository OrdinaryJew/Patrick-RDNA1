param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test61 *') { throw 'Expected isolated fixture' }
$cache=Join-Path $Root 'motion test'
$report=Join-Path $Root 'motion report'
[void][IO.Directory]::CreateDirectory("$cache\PatrickGeometry24")
[void][IO.Directory]::CreateDirectory($report)
$archive="$cache\PatrickGeometry24\pc-proof37.local"
$queue="$cache\PatrickGeometry24\pc-probes42.local"
$events="$report\test61-surface-events.csv"
$selection="$report\test61-surface-probes.csv"
$profile="$report\active-profile.txt"
$manifest="$report\patrick-geometry38.txt"
# Four synthetic indexed quads. Identical projection, uniform scroll, changed
# perspective, then the same change in view with the fourth attribute altered.
$data=[Convert]::FromBase64String('UDM1R5wAAAAFAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAAAfF+YzU+tZ3wAAAQACAAEAAwACAJqZmb8AAAAAAACAPwAAAEABAAAAmpmZPwAAAAAAAIA/AAAAQAIAAACamRm/AACAvwAAAD8AAIA/AwAAAJqZGT8AAIC/AAAAPwAAgD8EAAAAUDM1R5wAAAAFAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAACzTl5l1KOr8QAAAQACAAEAAwACAOF6lL8AAAAAAACAPwAAAEABAAAAUriePwAAAAAAAIA/AAAAQAIAAADhehS/AACAvwAAAD8AAIA/AwAAAFK4Hj8AAIC/AAAAPwAAgD8EAAAAUDM1R5wAAAAFAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAAA6f3GbU3GTAAAAAQACAAEAAwACAOF6lL8AAAAAAACAPwAAAEABAAAAUriePwAAAAAAAIA/AAAAQAIAAAApXA+/AACAvwAAAD8AAIA/AwAAAArXIz8AAIC/AAAAPwAAgD8EAAAAUDM1R5wAAAAFAAAAAAAAAAYAAAAAAAAABAAAABQAAAAAAgAABgAAAAMAAAAAAAAAAAAAAAAAAADLO6fxWx2OoAAAAQACAAEAAwACAOF6lL8AAAAAAACAPwAAAEABAAAAUriePwAAAAAAAIA/AAAAQAIAAAApXA+/AACAvwAAAD8AAIA/AwAAAArXIz8AAIC/AAAAPwAAgD8FAAAA')
function Add-SurfaceSession42([int]$Start,[int]$Count) {
    @('Generation=61','ProfileGpu=True','CaptureMode=Diagnostic','Proof35=True',"ArchiveStart37=$Start") |
        Set-Content -LiteralPath $profile -Encoding ASCII
    'Offset,Epoch,Pass,Mesh,Pixel,Stamp' | Set-Content -LiteralPath $manifest -Encoding ASCII
    $file=[IO.File]::Open($archive,[IO.FileMode]::Append,[IO.FileAccess]::Write)
    try {
        for ($i=0;$i -lt $Count;$i++) {
            $offset=$file.Length
            $file.Write($data,$i*156,156)
            $stamp=[BitConverter]::ToUInt64($data,$i*156+56)
            ('{0},{1},{2:x16},{3:x16},{4:x16},{5:x16}' -f $offset,($i+1),1,5,6,$stamp) |
                Add-Content -LiteralPath $manifest -Encoding ASCII
        }
    } finally { $file.Dispose() }
    & "$PSScriptRoot\RoadBuild.ps1" -Output $report -Cache $cache
}
Add-SurfaceSession42 0 1
$initial=Import-Csv -LiteralPath $events
if ($initial.PriorRow -ne '0' -or $initial.PublishedRow -ne '1' -or $initial.PublishedStoreId -cnotmatch '^[0-9a-f]{16}$' -or
    $initial.Evidence -cne 'No prior perspective match' -or
    $initial.AuthorizesReplay -ne 'False') { throw 'Initial surface generated false history.' }
Add-SurfaceSession42 156 4
$observations=@(Import-Csv -LiteralPath $events | Sort-Object Epoch)
$lead=@(Import-Csv -LiteralPath $selection | Where-Object Mesh -eq '0000000000000005')
if ($observations.Count -ne 4 -or $observations[0].Evidence -cne 'Below motion threshold' -or
    $observations[1].Evidence -cne 'Uniform shift' -or $observations[2].Evidence -cne 'Changing view' -or
    $observations[2].PriorStoreId -cne $initial.PublishedStoreId -or $observations[2].PriorRow -ne $initial.PublishedRow -or
    $observations[2].FirstOffset -ne '468' -or
    $observations[2].StableAttributeWords -cne '0000000000000001' -or $observations[2].MovedPoints -ne 4 -or
    $observations[3].Evidence -cne 'Changing shape projection only' -or $observations[3].AttributesAgree -ne 'False' -or
    $observations[3].StableAttributeWords -cne '0000000000000000' -or $lead.Count -ne 1 -or
    $lead[0].ChangingView -ne 1 -or $lead[0].ChangingWithAttributeDrift -ne 1 -or
    $lead[0].SelectedNextLaunch -ne 'True' -or $lead[0].AuthorizesReplay -ne 'False') {
    throw "Projection evidence failed. $($observations | ConvertTo-Json -Compress)"
}
$first=[IO.File]::ReadAllText($queue)
& "$PSScriptRoot\RoadBuild.ps1" -Output $report -Cache $cache
if ((Test-Path $events) -or (Test-Path $selection) -or [IO.File]::ReadAllText($queue) -cne $first) {
    throw 'Recovery fed its own records back as a new observation.'
}
# Force competition for a bounded queue. A changed-view chart must outrank a
# stationary overlay regardless of area. Duplicate layouts get only one slot.
$sample=@(foreach ($i in 1..36) {
    [pscustomobject]@{
        Mesh=('{0:x16}' -f $i); Pixel='0000000000000007'; TaggedRecords=2; CandidateCharts=1
        GuardrailCandidates=0; PeakGuardrailSpan1080p=0
        ChangingView=[int]($i -eq 1); ChangingBroadView=0; ChangingWithAttributeDrift=0
        UniformShift=0; FixedProjection=[int]($i -ne 1); AmbiguousPrior=0; PeakCandidatePixels=$i*100
    }
})
# Add competing guardrail-only leads with no qualifying central chart.
# Preserve all three reserved inputs. Ignore the untagged high-span row.
$bands=@(foreach ($i in 1..6) {
    [pscustomobject]@{
        Mesh=('{0:x16}' -f $i); Pixel='0000000000000008'; TaggedRecords=[int]($i -ne 6)
        GuardrailCandidates=1; PeakGuardrailSpan1080p=120*$i
        CandidateCharts=0; ChangingView=0; ChangingBroadView=0; ChangingWithAttributeDrift=0
        UniformShift=0; FixedProjection=0; AmbiguousPrior=0; PeakCandidatePixels=0
    }
})
$mock=[pscustomobject]@{
    Counts=[pscustomobject]@{Publication='Verified local charts';TaggedRecords=5}
    Events=@();Pairs=$sample+@($sample[0])+$bands+@($bands[0])
}
[IO.File]::WriteAllText($queue,"2222222222222222,3333333333333333" + [char]10 + 'truncated')
& "$PSScriptRoot\Surface42.ps1" -Output $report -Cache $cache -Study $mock
$body=[Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($queue))
$lines=@([IO.File]::ReadAllLines($queue))
$side=@(Import-Csv -LiteralPath $selection | Where-Object GuardrailProbe -eq 'True')
if ($side.Count -ne 2 -or $lines[3] -cnotmatch ',0000000000000008$' -or $lines[4] -cnotmatch ',0000000000000008$' -or
    $lines -cnotcontains '0000000000000001,0000000000000008' -or $lines -cnotcontains '0000000000000005,0000000000000008' -or
    $lines -cnotcontains 'ff2afa5e9a460ff0,3084ebdc38f9b9ec' -or $lines -cnotcontains 'e2bfb4680f41ceec,3c62430c3db42328' -or
    @($lines | Where-Object { $_ -cmatch ',0000000000000008$' }).Count -ne 2) {
    throw 'Guardrail search displaced reserved probes or selected invalid side leads.'
}
if ($body -cnotmatch '\A(?:[0-9a-f]{16},[0-9a-f]{16}\n){24}\z' -or
    @($lines | Select-Object -Unique).Count -ne 24 -or $lines -cnotcontains '0000000000000001,0000000000000007' -or
    $lines -cnotcontains 'f5267481806849cf,61d47169dce53a3b' -or $lines -ccontains '2222222222222222,3333333333333333' -or
    @(Import-Csv -LiteralPath $selection | Where-Object SelectedNextLaunch -eq 'True').Count -ne 24) {
    throw 'Queue bounds, ordering or pair validation failed.'
}
$mock.Pairs=@()
& "$PSScriptRoot\Surface42.ps1" -Output $report -Cache $cache -Study $mock
$kept=@([IO.File]::ReadAllLines($queue))
if (Compare-Object $kept $lines) { throw 'A sparse discovery lost prior targets.' }
$unchanged=[IO.File]::ReadAllText($queue)
'Generation=61','CaptureMode=Clean','ProfileGpu=False' | Set-Content -LiteralPath $profile
$mock.Pairs=$sample
& "$PSScriptRoot\Surface42.ps1" -Output $report -Cache $cache -Study $mock
if ([IO.File]::ReadAllText($queue) -cne $unchanged -or (Get-ChildItem -LiteralPath $report -Recurse -Filter '*.local')) {
    throw 'Clean drive changed the queue or emitted private records.'
}
Write-Host 'Verified prior chart comparisons, displacement, attribute changes and bounded feedback for the next launch.'
