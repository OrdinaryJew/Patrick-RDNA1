# Static pre-DCE observations only. Both A/B drives share this cache. A
# compiler receipt proves neither a live dispatch nor a speed improvement.
[CmdletBinding(DefaultParameterSetName='Report')]
param(
    [Parameter(Mandatory,ParameterSetName='Report')][string]$Output,
    [Parameter(Mandatory,ParameterSetName='Prepare')][string]$Runtime,
    [Parameter(Mandatory,ParameterSetName='Prepare')][string]$Cache,
    [Parameter(Mandatory,ParameterSetName='Prepare')][ValidateSet('Full','Replay','Pairs','Delta')][string]$Phase,
    [Parameter(Mandatory,ParameterSetName='Prepare')][AllowEmptyCollection()][string[]]$Lines,
    [Parameter(ParameterSetName='Prepare')][AllowEmptyCollection()][string[]]$Checks=@()
)
$ErrorActionPreference='Stop'
$prepare=$PSCmdlet.ParameterSetName -eq 'Prepare'
$targets='39f0e9aeb156a61c','8bbcbda6008eaa37','776d835da5ffa646'
if (!$prepare) {
    $Cache=$Runtime=$Output
    $dest=Join-Path $Output 'test33-masks.csv'
    if ([IO.File]::Exists($dest)) { Remove-Item -LiteralPath $dest -Force }
    $meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
    if ($meta.Generation -ne '33') { return }
}
$buildFile=Join-Path $Runtime 'BUILD-ID.txt'
$path=Join-Path $Cache 'patrick-masks33.txt'
if ($prepare) {
    Assert-PlainPath $path
    Assert-PlainPath $buildFile
}
if (![IO.File]::Exists($buildFile) -or [IO.FileInfo]::new($buildFile).Length -gt 256) { return }
$build=[IO.File]::ReadAllText($buildFile).Trim()
if ($build -cnotmatch '^[a-zA-Z0-9._-]{1,96}$') { return }
$header="PatrickMasks33/1 $build"
# Keep bounded, distinct compiler observations across incremental replay.
# The compiler does not expose ABI IDs here. Counts and size do not
# establish which shader a particular dispatch used.
$fields='mask_candidates','mask_booleans','mask_words','mask_selects','mask_remaining','dxil_bytes',
    'flow_candidates','flow_local','flow_cross','flow_reads','flow_metadata','flow_control','flow_bounds','flow_remaining'
function Test-PatrickFlowCounters33([long[]]$Values,[int]$Pass) {
    if ($Values.Count -ne 14 -or $Values[5] -lt 1 -or
        $Values[0] -ne ($Values[1]+$Values[2]+$Values[4]) -or
        $Values[6] -ne ($Values[7]+$Values[8]+$Values[10]+$Values[11]+$Values[12]+$Values[13]) -or
        $Values[10] -gt $Values[9] -or $Values[9] -gt $Values[6] -or
        ($Pass -eq 0 -and $Values[6])) { return $false }
    return $true
}
$rows=@{}
$syntax='^([a-f0-9]{16}) ([01]) ([0-9]{14}) (Full|Replay|Pairs|Delta) ([0-9]{1,2}) ([0-9]{1,2}) ((?:[0-9]{1,10} ){13}[0-9]{1,10})$'
if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 16KB) {
    $stored=[IO.File]::ReadAllLines($path)
    if ($stored.Length -gt 1 -and $stored.Length -le 49 -and $stored[0] -ceq $header) {
        foreach ($line in $stored[1..($stored.Length-1)]) {
            if ($line -cnotmatch $syntax -or $Matches[1] -cnotin $targets) { continue }
            $key=$Matches[1]+$Matches[2]
            if (!(Test-PatrickFlowCounters33 ([long[]]($Matches[7].Split(' '))) ([int]$Matches[2]))) { continue }
            $rows[$key]=@($rows[$key] | Where-Object { $_ }) + $line
        }
    }
}
if ($prepare) {
    $now=[DateTime]::UtcNow.ToString('yyyyMMddHHmmss',[Globalization.CultureInfo]::InvariantCulture)
    $fresh=@{}
    foreach ($line in $Lines) {
        if ($line.Length -gt 4096 -or $line -cnotmatch '^Patrick compute17 shader=([a-f0-9]{16})( [a-z_]+=[0-9]{1,10})+$') { continue }
        $shader=$Matches[1]
        if ($shader -cnotin $targets) { continue }
        $v=@{}
        foreach ($part in [regex]::Matches($line,' ([a-z_]+)=([0-9]+)')) {
            $name=$part.Groups[1].Value
            if ($v.ContainsKey($name)) { $v.Clear(); break }
            $v[$name]=[long]$part.Groups[2].Value
        }
        if ($v.wave -ne 32 -or $v.mask_pass -ne 1 -or !$v.ContainsKey('flow_pass') -or
            $v.flow_pass -notin 0,1 -or @($fields | Where-Object { !$v.ContainsKey($_) }).Count) { continue }
        $values=[long[]]($v[$fields])
        if (!(Test-PatrickFlowCounters33 $values $v.flow_pass)) { continue }
        $key=$shader+[string]$v.flow_pass
        $version=if ($v.flow_pass) { '33' } else { '32' }
        # These are counts for the whole program per phase. Missing trace
        # lines do not imply that validation succeeded.
        $events=@($Checks | Where-Object { $_ -cmatch "\bshader=$shader\b" })
        $ok=@($events -cmatch "Patrick compute$version candidate validated").Count
        $fail=@($events -cmatch "Patrick compute$version candidate unavailable or invalid").Count
        $payload=$values -join ' '
        $item="$shader $($v.flow_pass) $now $Phase $ok $fail $payload"
        $older=@($rows[$key] | Where-Object { $_ -and !$_.EndsWith(" $payload") } | Select-Object -First 7)
        $rows[$key]=@($item)+$older
        $fresh[$key]=$true
    }
    if (!$fresh.Count) { return }
    $out=@($header)+@(foreach ($key in ($rows.Keys | Sort-Object)) { $rows[$key] | Select-Object -First 8 })
    $tmp="$path.$([guid]::NewGuid().ToString('N'))"
    try {
        [IO.File]::WriteAllLines($tmp,[string[]]$out,[Text.Encoding]::ASCII)
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($tmp,$path,"$tmp.old") } else { [IO.File]::Move($tmp,$path) }
    } finally {
        foreach ($file in $tmp,"$tmp.old") { if ([IO.File]::Exists($file)) { [IO.File]::Delete($file) } }
    }
    $n=@($fresh.Keys | Where-Object { $_.EndsWith('1') }).Count
    if ($n) { Write-Host "Patrick Compute    Integer and descriptor optimization ran on $n of 3 target programs in this step." }
    return
}
$report=foreach ($shader in $targets) {
    $seen=$false
    foreach ($pass in '1','0') {
        foreach ($line in $rows[$shader+$pass]) {
            if ($line -cnotmatch $syntax) { continue }
            $v=[long[]]($Matches[7].Split(' '))
            if (!(Test-PatrickFlowCounters33 $v ([int]$pass))) { continue }
            $seen=$true
            [pscustomobject][ordered]@{
                Shader=$shader; OptimizedComputeRequested=$meta.OptimizedComputeRequested
                CompilerEvidence=if ($pass -eq '1') { 'T33 flow pass ran' } else { 'T32 baseline compiled' }
                RecordedUTC=$Matches[3]; Phase=$Matches[4]
                ProgramValidationEvents=$Matches[5]; ProgramFallbackEvents=$Matches[6]
                MaskCandidates=$v[0]; BooleanAliases=$v[1]; WordAliases=$v[2]
                SelectArmsSimplified=$v[3]; RemainingCandidates=$v[4]; DXILBytes=$v[5]
                FlowCandidates=$v[6]; LocalAliases=$v[7]; CrossBlockAliases=$v[8]
                MetadataReads=$v[9]; MetadataAliases=$v[10]; ControlSimplified=$v[11]
                BoundsSimplified=$v[12]; FlowRemaining=$v[13]; FlowSubstitutions=($v[6]-$v[13])
            }
        }
    }
    if (!$seen) {
        [pscustomobject][ordered]@{
            Shader=$shader; OptimizedComputeRequested=$meta.OptimizedComputeRequested
            CompilerEvidence='No matching compiler receipt'; RecordedUTC=''; Phase=''
            ProgramValidationEvents=''; ProgramFallbackEvents=''; MaskCandidates=''; BooleanAliases=''
            WordAliases=''; SelectArmsSimplified=''; RemainingCandidates=''; DXILBytes=''
            FlowCandidates=''; LocalAliases=''; CrossBlockAliases=''
            MetadataReads=''; MetadataAliases=''; ControlSimplified=''
            BoundsSimplified=''; FlowRemaining=''; FlowSubstitutions=''
        }
    }
}
$report | Export-Csv -LiteralPath $dest -NoTypeInformation
