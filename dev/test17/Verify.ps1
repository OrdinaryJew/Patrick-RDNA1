param([Parameter(Mandatory)][string]$Root,[ValidateSet(17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=17)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike "Patrick Test$Generation *") { throw 'Expected isolated fixture' }
$fixtureDir="$PSScriptRoot\..\test$Generation"
& "$PSScriptRoot\Verify-Recovery.ps1" -Generation $Generation
if ($Generation -eq 17) { & "$PSScriptRoot\Verify-Fast.ps1" }
if ($Generation -lt 19) { & "$fixtureDir\Verify-Route.ps1" }

$repo=(Resolve-Path "$PSScriptRoot\..\..").Path
$out="$Root\session"
$dir="$out\Manual01-1000"
[void][IO.Directory]::CreateDirectory($dir)
@('Event,Scene,StartQPC,Frequency,Seconds,StartUTC',
    'Start,Manual01,1000,1000,180,2026-01-01T00:00:00Z',
    'End,Manual01,1000,1000,180,2026-01-01T00:00:00Z') | Set-Content "$out\markers.csv"
@('QPC,Frequency,UTC','1000,1000,2026-01-01T00:00:00Z') | Set-Content "$out\opening-anchor.csv"
# Two boundary ties and an otherwise steady 50 ms stream.
$records=foreach ($i in 0..3598) {
    $q=1000+50*$i
    if ($i -ge 10) { $q+=30 }
    if ($i -ge 20) { $q+=50 }
    $ms=if ($i -eq 10) { 80 } elseif ($i -eq 20) { 100 } else { 50 }
    "vodka.exe,77,0x1,$q,$ms,48,1,$ms"
}
@('Application,ProcessID,SwapChainAddress,TimeInQPC,MsBetweenPresents,MsGPUBusy,MsInPresentAPI,MsBetweenDisplayChange')+$records | Set-Content "$out\continuous.csv"
& "$repo\Mark-Patrick-Test16.ps1" -Session $out -Split
& "$repo\Measure-Patrick-Test16.ps1" -Csv "$dir\Patrick-Test16-PresentMon.csv" -Output $dir
$f=Import-Csv "$dir\scene-summary.csv"
if ($f.Complete -ne 'True' -or $f.PeakFrameMs -ne 100 -or $f.AtLeast80ms -ne 2 -or $f.AtLeast100ms -ne 1) { throw "Boundary intervals $f" }
$f | Add-Member NoteProperty SampledSeconds 176
$f | Add-Member NoteProperty MinHeadroomMiB 1200
$f | Export-Csv "$dir\scene-summary.csv" -NoTypeInformation
@("Generation=$Generation",'Trial=PatrickUnified','Scene=Driving - Clean','ProfileGpu=False','TraceBindings=False','RouteKeys=319','TraceTriggerFrame=0') | Set-Content "$out\active-profile.txt"
if ($Generation -eq 62) { Add-Content "$out\active-profile.txt" 'Navi62=False' }
@('ForcedStop=False','PresentMonExit=0') | Set-Content "$out\capture-status.txt"
@('DiagnosticCounters,Checks,ObsKnownSamples,indirect_records_clipped','True,OK,175,0') | Set-Content "$dir\workload-summary.csv"
@('Profile,Matched,Internal,Output','PatrickUnified,True,1920x1080,1920x1080') | Set-Content "$out\resolution.csv"
@("Patrick Test $Generation native sizing from first query",'title renders at 1920x1080 of a 1920x1080 output') | Set-Content "$out\larp-test.log"
$counterPatch=& "$PSScriptRoot\..\test16\Counters.ps1" -Generation $Generation -SchemaPath
$header=(Select-String -LiteralPath $counterPatch -Pattern '^\+.*"elapsed_us,window,frame_us' | Select-Object -First 1).Line
$keys=[regex]::Match($header,'broad_dispatches_total,(.*?),shader_hits_total').Groups[1].Value.Split(',')
$new=@(& "$PSScriptRoot\..\test16\Counters.ps1" -Generation $Generation)
if (!$new.Count -or $keys.Count -ne (120+$new.Count) -or ($keys | Select-Object -Unique).Count -ne $keys.Count) { throw 'Bad native counter header' }
$probe=[ordered]@{priority_first_ready_total=77}
foreach ($k in $keys) { $probe[$k]=1 }
$probe.asset16_original_bytes_total=100
$probe.asset16_packed_bytes_total=65
@('Patrick compute17 shader=39f0e9aeb156a61c wave=32 fields=6 dxil_bytes=32768',
  'Patrick render17 compact_readers=1 fallback=0 retained_bytes=512',
  'Patrick assets16 candidates=4 created=1 reused=1',
  'Patrick assets16 pairs=882 matched=2 meshes=2 pixels=2 indexed_ready=3 input_limit=0 bytes_written=500 report_failed=false standard_ready=4') | Set-Content "$out\patrick-preload.txt"
@('mesh,pixel,variant,kind,status,unpack,standard',
  '0011223344556677,8899aabbccddeeff,0,compact,created,created,created',
  '0011223344556677,8899aabbccddeeff,1,compact,no_removable_tail,created,created',
  '0123456789abcdef,0011223344556677,0,stores,reused,reused,created',
  '0123456789abcdef,0011223344556677,1,compact,original_link,indexed_ineligible,created') | Set-Content "$out\patrick-assets16.csv"
[pscustomobject]$probe | Export-Csv "$out\probe-totals.csv" -NoTypeInformation
@('Complete,native_present_ok_delta,StartSecond,mesh_pair128_direct_draws_delta,mesh_pair128_indirect_draws_delta,mesh_pair128_fallback_draws_delta,mesh_pair128_narrow_draws_delta,single_dispatch_clamps_delta,multi_dispatch_clamps_delta,gather_flags_mismatch_delta,prep_card_us_delta,mesh_direct_keys_delta,mesh_prior_frame_keys_delta,compute_requested_threads_delta,compute_padded_threads_delta,ram_shader_hits_delta,ram_shader_misses_delta,ram_shader_hit_bytes_delta,ram_budget_samples_delta,ram_budget_mib_delta,ram_shader_live_bytes_delta,mesh_arg_prior_delta,mesh_indirect_unresolved_delta,copy_queue_bytes_delta,mesh_survey_ns_delta,hybrid_samples_delta,hybrid_enabled_delta,hybrid_live_bytes_delta,hybrid_reserved_bytes_delta,peer_reuse_count_delta,peer_new_count_delta,flags_srv_buffer_delta,hybrid_bytes_delta,mesh16_prep_records_delta,mesh16_prep_dispatches_delta,mesh16_prep_saved_delta,mem16_early_fallback_delta,hybrid_growth_denied_delta,asset16_compact_direct_delta,asset16_store_indirect_delta',
    'True,100,0,20,60,20,30,35,15,44,2100,200,30,300,100,4,1,2097152,10,2560,10485760,5,20,104857600,300000,10,7,10485760,41943040,6,2,200,524288,120,70,50,20,3,123,456') | Set-Content "$dir\bottleneck-windows.csv"
& "$PSScriptRoot\..\test7\Analyze.ps1" -Output $out
& "$fixtureDir\Analyze.ps1" -Output $out
$r=Import-Csv "$out\test$Generation-summary.csv"
$impact=Import-Csv "$out\test$Generation-impact.csv"
$assets=Import-Csv "$out\test$Generation-assets.csv"
$compile=Import-Csv "$out\test$Generation-compute-compilations.csv"
if ($compile.fields -ne '6' -or $compile.shader -ne '39f0e9aeb156a61c' -or $assets.CompactReaders -ne '1') {
    throw 'Missing shader compilation evidence'
}
if ($impact.CounterAgreement -ne 'True' -or $impact.CombinedGrowthRefusals -ne '23' -or
    $impact.DispatchReductionPct -ne '41.667' -or $assets.LayoutReductionPct -ne '35' -or $assets.Generated -ne '1' -or
    $assets.MatchedPairs -ne '2' -or $assets.KnownPairs -ne '882' -or $assets.CompactVariants -ne '1' -or
    $assets.PrunedVariants -ne '1' -or $assets.IndexedVariants -ne '3' -or $assets.IndexedReady -ne '1' -or $assets.StandardVariants -ne '4' -or
    $impact.CompactDirectRequests -ne '123' -or $impact.PrunedIndirectRequests -ne '456' -or
    $impact.EstimatedDirectBytesAvoided -or @(Import-Csv "$out\test$Generation-decisions.csv").Count -ne 4) {
    throw "Test $Generation layout or grouped dispatch accounting incorrect"
}
if ($r.Scene -ne 'Driving' -or [double]$r.TargetFPS -ne 60 -or $r.Status -ne 'Peak at or above 100 ms') { throw "Bad Test $Generation peak qualification $r" }
$display=Import-Csv "$out\test$Generation-peaks.csv"
if ($display.DisplayAtLeast100 -ne 1 -or $display.DisplayPeakMs -ne 100) { throw 'Missing display peak' }
$memory=Import-Csv "$out\test$Generation-memory.csv"
$w=Import-Csv "$dir\memory-windows.csv"
if ($w.HybridEnabledPct -ne '70' -or $memory.SlabUsePct -ne '25' -or $memory.PeerReusePct -ne '75' -or
    $memory.PlacedMiB -ne '0.5' -or $w.MeanLiveMiB -ne '1' -or $w.flags_srv_buffer -or $w.HeapFailed) { throw 'Hybrid ratios or missing data incorrect' }
if ($memory.ShaderHitPct -ne '80' -or $memory.ShaderHitMiB -ne '2' -or $memory.PriorFrameKeyPct -or
    $memory.ThreadPaddingPct -or $w.MeanShaderCacheMiB -ne '1' -or $w.MeanShaderBudgetMiB -ne '256' -or
    $w.PipelineSharedHitPct -or $w.PeakWorkingMiB) { throw "Missing data or Clean memory coverage failed $memory" }
$bands=@(Import-Csv "$dir\frame-bands.csv")
$high=$bands | Where-Object Band -eq 'AtLeast100'
$low=$bands | Where-Object Band -eq 'Under80'
if ($bands.Count -ne 3 -or $high.Frames -ne 1 -or $high.MsBetweenPresents_median -ne 100 -or
    $low.MsBetweenPresents_median -ne 50 -or $low.prep_close_us_delta_median) { throw 'Incorrect band medians' }
$a=Import-Csv "$out\test$Generation-paths.csv"
if ($a.QuadPct -ne 80 -or [double]$a.QuadNarrowPct -ne 37.5 -or $a.SingleClampPct) { throw "Bad clean counter coverage $a" }
@("Generation=$Generation",'Trial=PatrickUnified','Scene=Driving','ProfileGpu=True','CaptureMode=Diagnostic') | Set-Content "$out\active-profile.txt"
& "$fixtureDir\Analyze.ps1" -Output $out
$a=Import-Csv "$out\test$Generation-paths.csv"
$memory=Import-Csv "$out\test$Generation-memory.csv"
$w=Import-Csv "$dir\memory-windows.csv"
if ($w.flags_srv_buffer -ne '200') { throw 'Missing gather rejection class' }
if ($w.QueueMiBPerPresent -ne '1' -or $memory.PriorArgumentPct -ne '25' -or $w.SurveyCpuUsPerPresent -ne '3') { throw "Copy or indirect survey calculation failed $w" }
if ($memory.PriorFrameKeyPct -ne '15' -or $memory.ThreadPaddingPct -ne '25') { throw "Incorrect binding reuse or thread padding $memory" }
if ($a.GatherFailure -ne 'gather_flags_mismatch' -or $a.LargestPrepBucket -ne 'prep_card_us' -or $a.SingleClampPct -ne 70) { throw "Diagnostic path accounting $a" }

if ($Generation -ge 18) { return }
. "$PSScriptRoot\..\test1\Storage.ps1"
$keep=New-TestCache '123456789abc-PatrickUnified' -Generation 16
$owned=New-TestCache '123456789abc-PatrickUnified' -Generation 17
foreach ($folder in $keep,$owned) {
    [void][IO.Directory]::CreateDirectory("$folder\local-112233445566")
    [IO.File]::WriteAllText("$folder\active.txt",'local-112233445566')
}
$pin=Get-Content "$PSScriptRoot\build.json" -Raw | ConvertFrom-Json
$current=New-TestCache ($pin.commit.Substring(0,12)+'-PatrickUnified') -Generation 17
$active="$current\local-112233445566"
[void][IO.Directory]::CreateDirectory("$active\PatrickLayouts16")
[IO.File]::WriteAllText("$current\active.txt",'local-112233445566')
[IO.File]::WriteAllText("$active\patrick-preload.txt",'ExitCode=0')
[IO.File]::WriteAllText("$active\PatrickLayouts16\layout.bin",'fixture')
. "$PSScriptRoot\..\test16\Assets.ps1"
if ((Get-PatrickPairLimit 17) -ne 4067 -or (Get-PatrickPairLimit 16) -ne 3214) { throw 'Wrong pair history limit' }
Show-PatrickAssets16 $out
$audit="$out\native.assets.csv"
@('mesh,pixel,variant,kind,status',
    '1122334455667788,1122334455667788,,runtime,unknown_pair,',
    '1122334455667788,1122334455667788,,runtime,unknown_pair,',
    'ffeeddccbbaa9988,ffeeddccbbaa9988,,runtime,compact_accepted,',
    'not_an_identifier,0011223344556677,,runtime,unknown_pair,') | Set-Content $audit
Save-PatrickPairs16 $current $audit 17
Copy-PatrickPairs16 $current $active 17
Add-Content $audit '00aabbccddeeff11,1122334455667788,,runtime,unknown_pair,'
Save-PatrickPairs16 $current $audit 17
if (@(Read-PatrickPairs16 "$current\observed16.csv" 17).Count -ne 2 -or
    [IO.File]::ReadAllText("$active\patrick-pairs16.csv").Trim() -cne '1122334455667788,1122334455667788') {
    throw 'Invalid IDs, repeated pairs or mutable comparison inventory'
}
& "$PSScriptRoot\Clear-Layouts.ps1" -Confirm:$false
if ((Test-Path "$active\PatrickLayouts16") -or !(Test-Path "$active\patrick-preload.txt") -or
    !(Test-Path "$current\active.txt")) { throw 'Layout cleanup changed the shader generation' }
& "$PSScriptRoot\..\test12\Clear-Caches.ps1" -Generation 17 -Confirm:$false
if ((Test-Path "$owned\active.txt") -or !(Test-Path "$keep\active.txt")) { throw 'Cross-generation cleanup' }

# A high-cost program can rise while all other work stays flat.
$windows=1..3 | ForEach-Object {
    [pscustomobject]@{ Frames=2; Main=10+$_; Pipelines=@{ drawn=[double]$_ }
        Spans=@{drawn=4}; Longest=@{drawn=[double]$_/2} }
}
& "$PSScriptRoot\..\test12\Compute.ps1" -Intervals $windows -Folder $out -TimingStatus OK -Mesh
$fit=Import-Csv "$out\mesh-sensitivity.csv"
if ($fit.UsPerSpan -ne 500 -or [double]$fit.LongestSpanMs -ne 1.5 -or $fit.CorrelationWithOtherWork) {
    throw "Mesh interval weighting failed $fit"
}
$topo="$out\Manual02-2000"
[void][IO.Directory]::CreateDirectory($topo)
@('Complete,native_present_ok_delta,topo17_draws_delta,topo17_groups_delta,topo17_empty_built_delta,topo17_empty_hit_delta,topo17_live_built_delta,topo17_live_hit_delta',
  'True,100,100,800,0,16,4,12','False,10,40,100,100,0,0,120','True,200,40,64,0,,7,12') |
    Set-Content "$topo\bottleneck-windows.csv"
& "$PSScriptRoot\Topology.ps1" -Output $out
$comp=Import-Csv "$out\test17-topology.csv" | Where-Object Segment -eq 'Manual02-2000'
if ($comp.CompleteWindows -ne 1 -or $comp.LiveReusePct -ne 75 -or $comp.MatchPct -ne 87.5 -or
    $comp.LogicalIndexAndKeyBytesAvoidedPerSample -ne 7.5) { throw 'Topology sample accounting failed' }
'Generation=17','ProfileGpu=False' | Set-Content "$out\active-profile.txt"
& "$PSScriptRoot\Topology.ps1" -Output $out
$comp=Import-Csv "$out\test17-topology.csv" | Where-Object Segment -eq 'Manual02-2000'
if ($comp.LiveReusePct -or $comp.Status -ne 'Clean - readback disabled') { throw 'Reported reuse on a Clean drive' }
