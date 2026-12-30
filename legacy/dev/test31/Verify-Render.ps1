param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test31 *') { throw 'Expected isolated fixture' }
$folder=Join-Path $Root 'render-test31'
[void][IO.Directory]::CreateDirectory($folder)
$run="$PSScriptRoot\Render.ps1"
$file="$folder\test31-render.csv"
$meta=@('Generation=31','CaptureMode=Diagnostic','ProfileGpu=True','LocalReuseRequested=True','PCIndexRows=10',('PCIndexHash='+('A'*64)))
$meta | Set-Content "$folder\active-profile.txt"
@('Requested=true','MatchedFile=true','ArchiveRows=10','HotPages=2','ResidentBytes=1536') | Set-Content "$folder\patrick-render25.txt"
@('render25_loaded_total,hybrid23_fallback_total','1,0') | Set-Content "$folder\probe-totals.csv"
@('Segment,BenchmarkEligible,ManualComplete,Status,Mode','Manual01-100,True,True,Complete,Diagnostic') | Set-Content "$folder\test31-capture.csv"
@('Segment,PipelineFallbacks,Invalid,SampleBalance,ReplayedDispatches','Manual01-100,0,False,True,0') | Set-Content "$folder\test31-replay.csv"
$row=[pscustomobject]@{Segment='Manual01-100';Mode='Diagnostic';WindowsUsed=18;WindowsSeen=18;render25_bound=3;render25_invalid=0
    width25_sampled=14;width25_new_short=7;width25_invalid=0;width25_saved_bytes=9000;width25_commands=100;width25_wide=0;width25_zero=1
    compute25_hits=40;compute25_misses=14;compute25_saved_bytes=2560;static24_verified=15;static24_page_matches=5;static24_page_faces=30;static24_replay=0}
$sub=Join-Path $folder 'Manual01-100'
[void][IO.Directory]::CreateDirectory($sub)
$fixture=0..17 | ForEach-Object {
    $w=[ordered]@{StartSecond=10*$_;Complete='True';native_present_ok_delta=103}
    foreach ($p in $row.PSObject.Properties) {
        if ($p.Name -match '^(width25|render25|compute25|static24)_') {
            $w[$p.Name+'_delta']=if ($_ -eq 0) { $p.Value } else { 0 }
        }
    }
    [pscustomobject]$w
}
$fixture | Export-Csv "$sub\bottleneck-windows.csv" -NoTypeInformation
function Test-Receipt25 {
    $row | Export-Csv "$folder\test31-draws.csv" -NoTypeInformation
    & $run -Output $folder
    Import-Csv $file
}
$r=Test-Receipt25
if ($r.SampledLocalIndexCommands -ne '3' -or $r.SampledIndexStoresAvoidedBytes -ne '2304' -or
    $r.FullMeshDispatchesBypassed -ne '0' -or $r.ArchivedFullMeshDispatches -ne '0' -or
    $r.ComputeUploadsAvoided -ne '40') { throw 'Mixed units in render proof' }
$big=$meta -replace 'PCIndexRows=10','PCIndexRows=65536'
$big | Set-Content "$folder\active-profile.txt"
foreach ($pages in 32768,65536,65537) {
    @('Requested=true','MatchedFile=true','ArchiveRows=65536',"HotPages=$pages","ResidentBytes=$($pages*768)") |
        Set-Content "$folder\patrick-render25.txt"
    $proof=Test-Receipt25
    if ($pages -le 65536) {
        if ([int]$proof.ResidentIndexPages -ne $pages -or $proof.SampledLocalIndexCommands -ne '3') {
            throw 'Expanded page bank lost its receipt.'
        }
    } elseif ($proof.ResidentIndexPages -or $proof.SampledLocalIndexCommands) { throw 'Oversize page bank passed.' }
}
$meta | Set-Content "$folder\active-profile.txt"
@('Requested=true','MatchedFile=true','ArchiveRows=10','HotPages=2','ResidentBytes=1536') | Set-Content "$folder\patrick-render25.txt"
foreach ($field in 'render25_invalid','width25_invalid','WindowsUsed','static24_page_matches') {
    $save=$row.$field; $row.$field=1
    if ((Test-Receipt25).SampledLocalIndexCommands) { throw "Untrusted PC indices accepted with $field" }
    $row.$field=$save
}
$row.WindowsUsed=17
$fixture[17].Complete='False'
$fixture[17].render25_bound_delta=800
$fixture | Export-Csv "$sub\bottleneck-windows.csv" -NoTypeInformation
@('Segment,PipelineFallbacks,Invalid,SampleBalance,ReplayedDispatches,StaticGeometryRequested,Requested,CompiledPipelines,Pages,Records,CompleteWindows,WindowsSeen',
    'Manual01-100,0,False,False,,True,True,3,10,10,17,18') | Set-Content "$folder\test31-replay.csv"
$partial=Test-Receipt25
if ($partial.Coverage -ne 'Partial' -or $partial.CoveredSeconds -ne '170' -or
    $partial.Status -notlike 'Partial*' -or $partial.SampledLocalIndexCommands -ne '3' -or $partial.ArchivedFullMeshDispatches) {
    throw "Partial render accounting included a tail or a full-drive result $partial"
}
$fixture[5].StartSecond=40
$fixture | Export-Csv "$sub\bottleneck-windows.csv" -NoTypeInformation
if ((Test-Receipt25).SampledLocalIndexCommands) { throw 'Duplicate interval accepted as valid render coverage.' }
$fixture[5].StartSecond=50
$fixture[17].Complete='True'
$fixture[17].render25_bound_delta=0
$fixture | Export-Csv "$sub\bottleneck-windows.csv" -NoTypeInformation
$row.WindowsUsed=18
$row.Mode='Clean'
@('Segment,BenchmarkEligible,ManualComplete,Status,Mode','Manual01-100,True,True,Complete,Clean') | Set-Content "$folder\test31-capture.csv"
@('Segment,PipelineFallbacks,Invalid,SampleBalance,ReplayedDispatches','Manual01-100,0,False,True,0') | Set-Content "$folder\test31-replay.csv"
($meta -replace 'Diagnostic','Clean' -replace 'ProfileGpu=True','ProfileGpu=False') | Set-Content "$folder\active-profile.txt"
if ((Test-Receipt25).SampledLocalIndexCommands) { throw 'Clean cannot attest sampled commands.' }
Remove-Item "$folder\test31-draws.csv"
& $run -Output $folder
if (Test-Path $file) { throw 'Stale render proof' }
Write-Host 'PC index, full replay, compute and disabled readback accounting verified.'
