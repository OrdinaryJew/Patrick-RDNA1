param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference='Stop'
if ($env:LOCALAPPDATA -ne $Root -or (Split-Path $Root -Leaf) -notlike 'Patrick Test58 *') { throw 'Expected isolated fixture' }
$out=Join-Path $Root 'descriptor predictions'
[void][IO.Directory]::CreateDirectory($out)
$dest=Join-Path $out 'test58-descriptors.csv'
$pairs=Join-Path $out 'test58-descriptor-pairs.csv'
$lanes=Join-Path $out 'test58-descriptor-sites.csv'
$raw=Join-Path $out 'patrick-descriptors39.txt'
$sites=Join-Path $out 'patrick-descriptor-sites39.txt'
$profile=Join-Path $out 'active-profile.txt'
$arm=@('Generation=58','CaptureMode=Diagnostic','ProfileGpu=True','Rendering58=Candidate','Static41=Candidate','Stored42=Candidate','SharedIndex42=True','IndirectTrialRequested=True')
$arm | Set-Content -LiteralPath $profile -Encoding ASCII
$pair='45f081396c2c59ba,3084ebdc38f9b9ec'
$other='0f50af1be3633c5d,3084ebdc38f9b9ec'
$receipt=Join-Path $out 'patrick-gates38.txt'
@('ResidentRows,QualifiedKeys,Requested,ConfirmedKeys','21,1,1,2') | Set-Content "$out\patrick-closure38.txt" -Encoding ASCII
@('UtcMs,Mesh,Pixel,Kind,Count',"1767225600000,$pair,VertexSkip,384") | Set-Content $receipt -Encoding ASCII
& "$PSScriptRoot\Gates.ps1" -Output $out
function Read-Descriptors39 {
    & "$PSScriptRoot\Descriptors.ps1" -Output $out
    Import-Csv -LiteralPath $dest
}
foreach ($p in $raw,$sites) { [IO.File]::Delete($p) }
$r=Read-Descriptors39
if ($r.PredictorStatus -ne 'Missing' -or (Test-Path $pairs)) { throw 'Missing predictions reported as measurements' }

$draw=@('UtcMs,Epoch,InputId,Mesh,Pixel,Stride,Slot1Declared,Slot1Resolved,CpuViews,GpuViews,MissingViews,OtherTables,RootViews,DynamicPicks,ConstantsKnown,OtherRisk,StaticInputs,AllInputs,StaticPrediction,FullPrediction')
$detail=@('InputId,Dword,Origin,Bytes,Status,SourceChange')
$cases='First','SameEpoch','Exact','FreshPositions','ChangedShape','ChangedAttributes'
for ($n=0;$n -lt $cases.Count;$n++) {
    $key=($n+1).ToString('x16')
    $epoch=[math]::Max(1,$n)
    $draw+="1767225600000,$epoch,$key,$pair,20,3,3,1,2,0,1,0,1,1,1,1,1,$($cases[$n]),First"
    $detail+=@("$key,16,Declared,40,CpuSnapshot,Same","$key,32,Indexed,80,PairedGpu,ChangedInPlace","$key,40,Half,64,PairedGpu,Relocated")
}
$draw+="1767225600100,6,0000000000000007,$pair,20,3,2,1,1,1,0,0,0,0,1,1,0,Exact,Incomplete"
$detail+=@('0000000000000007,16,Declared,40,CpuSnapshot,Same','0000000000000007,32,Declared,0,Unresolved,Unknown',
    '0000000000000007,40,Half,64,PairedGpu,Same')
$draw+="1767225600200,7,0000000000000008,$other,32,1,1,0,1,0,0,0,0,1,0,0,1,Incomplete,First"
$detail+='0000000000000008,32,Declared,64,PairedGpu,First'
$draw | Set-Content -LiteralPath $raw -Encoding ASCII
$detail | Set-Content -LiteralPath $sites -Encoding ASCII
$r=Read-Descriptors39
if ($r.PredictorStatus -ne 'Observed' -or $r.Samples -ne '8' -or $r.StaticCompared -ne '5' -or
    $r.StaticExactPct -ne '40' -or $r.StaticStableAttributes -ne '3' -or $r.FullCompared -ne '0' -or
    $r.FullExactPct -or $r.MissingViews -ne '1' -or $r.OtherRisk -ne '7' -or $r.UnknownConstants -ne '1' -or
    $r.SessionStoredSkipObserved -ne 'False' -or $r.SessionVertexSkipObserved -ne 'True' -or
    $r.PredictorAdmitsDraws -ne 'False' -or $r.RoadIdentityVerified -ne 'False') { throw "Incorrect descriptor evidence $r" }
$data=@(Import-Csv -LiteralPath $pairs)
if ($data.Count -ne 2 -or $data[0].Mesh -cne '45f081396c2c59ba' -or $data[0].Finding -ne 'Subset contradicted' -or
    $data[0].StaticKey -ne 'Slot 1 dwords 16 and 40' -or $data[1].StaticCompared -ne '0') { throw 'Incorrect family ranking' }
$site=@(Import-Csv -LiteralPath $lanes | Where-Object Origin -eq 'Indexed')
if ($site.Count -ne 1 -or $site[0].ChangedInPlace -ne '6' -or $site[0].StaticMember -ne 'False') { throw 'Incorrect slot evidence' }

Add-Content $receipt "1767225600200,$other,StoredSkip,84" -Encoding ASCII
@('UtcMs,Mesh,Pixel,Sample,Result,Indices',"1767225600200,$other,Command,Full,84") |
    Set-Content "$out\patrick-replay37.txt" -Encoding ASCII
& "$PSScriptRoot\Gates.ps1" -Output $out
$r=Read-Descriptors39
if ($r.SessionStoredSkipObserved -ne 'True' -or $r.PredictorAdmitsDraws -ne 'False') { throw 'Gate and prediction conflated' }
Add-Content $sites $detail[-1] -Encoding ASCII
$r=Read-Descriptors39
if ($r.PredictorStatus -ne 'Unmatched site' -or (Test-Path $lanes) -or (Test-Path $pairs)) { throw 'Orphan site accepted' }
$detail | Set-Content -LiteralPath $sites -Encoding ASCII
Add-Content $raw $draw[1] -Encoding ASCII
if ((Read-Descriptors39).PredictorStatus -ne 'Duplicate or invalid input') { throw 'Duplicate input accepted' }
[IO.File]::WriteAllText($raw,($draw -join [Environment]::NewLine))
if ((Read-Descriptors39).PredictorStatus -ne 'Truncated') { throw 'Unterminated evidence accepted' }
$draw | Set-Content -LiteralPath $raw -Encoding ASCII
$detail[1]=$detail[1].Replace('CpuSnapshot','PairedGpu')
$detail | Set-Content -LiteralPath $sites -Encoding ASCII
if ((Read-Descriptors39).PredictorStatus -ne 'Inconsistent inputs') { throw 'Mismatched source counts accepted' }
($arm -replace 'Diagnostic','Clean') | Set-Content -LiteralPath $profile -Encoding ASCII
& "$PSScriptRoot\Descriptors.ps1" -Output $out
if ((Test-Path $dest) -or (Test-Path $pairs) -or (Test-Path $lanes)) { throw 'Stale predictions in clean run' }
Write-Host 'Verified descriptor joins, input coverage, cross-epoch predictions and independent GPU confirmation.'
