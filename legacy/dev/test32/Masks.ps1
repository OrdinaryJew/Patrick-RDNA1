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
    $dest=Join-Path $Output 'test32-masks.csv'
    if ([IO.File]::Exists($dest)) { Remove-Item -LiteralPath $dest -Force }
    $meta=Get-Content -LiteralPath "$Output\active-profile.txt" -Raw | ConvertFrom-StringData
    if ($meta.Generation -ne '32') { return }
}
$buildFile=Join-Path $Runtime 'BUILD-ID.txt'
$path=Join-Path $Cache 'patrick-masks32.txt'
if ($prepare) {
    Assert-PlainPath $path
    Assert-PlainPath $buildFile
}
if (![IO.File]::Exists($buildFile) -or [IO.FileInfo]::new($buildFile).Length -gt 256) { return }
$build=[IO.File]::ReadAllText($buildFile).Trim()
if ($build -cnotmatch '^[a-zA-Z0-9._-]{1,96}$') { return }
$header="PatrickMasks32/1 $build"
# One row per observed translation variant. Retain the latest phase for
# each program and pass separately, so a cache hit cannot erase evidence.
$rows=@{}
$syntax='^([a-f0-9]{16}) ([01]) ([0-9]{14}) (Full|Replay|Pairs|Delta) ([0-9]{1,2}) ([0-9]{1,2}) ((?:[0-9]{1,10} ){5}[0-9]{1,10})$'
if ([IO.File]::Exists($path) -and [IO.FileInfo]::new($path).Length -le 16KB) {
    $stored=[IO.File]::ReadAllLines($path)
    if ($stored.Length -gt 1 -and $stored.Length -le 49 -and $stored[0] -ceq $header) {
        foreach ($line in $stored[1..($stored.Length-1)]) {
            if ($line -cnotmatch $syntax -or $Matches[1] -cnotin $targets) { continue }
            $key=$Matches[1]+$Matches[2]
            $rows[$key]=@($rows[$key] | Where-Object { $_ }) + $line
        }
    }
}
if ($prepare) {
    $now=[DateTime]::UtcNow.ToString('yyyyMMddHHmmss',[Globalization.CultureInfo]::InvariantCulture)
    $fresh=@{}
    $fields='mask_candidates','mask_booleans','mask_words','mask_selects','mask_remaining','dxil_bytes'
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
        if ($v.wave -ne 32 -or !$v.ContainsKey('mask_pass') -or $v.mask_pass -notin 0,1 -or
            @($fields | Where-Object { !$v.ContainsKey($_) }).Count -or $v.dxil_bytes -lt 1 -or
            $v.mask_candidates -ne ($v.mask_booleans+$v.mask_words+$v.mask_remaining) -or
            (!$v.mask_pass -and ($v.mask_candidates -or $v.mask_selects))) { continue }
        $key=$shader+[string]$v.mask_pass
        if (!$fresh.ContainsKey($key)) { $rows[$key]=@(); $fresh[$key]=$true }
        if ($rows[$key].Count -ge 8) { continue }
        # Validator logs can be absent at restrictive log levels. Counts
        # belong to the program and phase, never to a particular ABI.
        $events=@($Checks | Where-Object { $_ -cmatch "\bshader=$shader\b" })
        $ok=@($events -cmatch 'Patrick compute32 candidate validated').Count
        $fail=@($events -cmatch 'Patrick compute32 candidate unavailable or invalid').Count
        $rows[$key]+="$shader $($v.mask_pass) $now $Phase $ok $fail $($v[$fields] -join ' ')"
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
    if ($n) { Write-Host "Patrick Compute    Mask optimization ran on $n of 3 target programs in this step." }
    return
}
$report=foreach ($shader in $targets) {
    $seen=$false
    foreach ($pass in '1','0') {
        foreach ($line in $rows[$shader+$pass]) {
            if ($line -cnotmatch $syntax) { continue }
            $v=[long[]]($Matches[7].Split(' '))
            if ($v[0] -ne ($v[1]+$v[2]+$v[4]) -or $v[5] -lt 1 -or ($pass -eq '0' -and ($v[0] -or $v[3]))) { continue }
            $seen=$true
            [pscustomobject][ordered]@{
                Shader=$shader; OptimizedComputeRequested=$meta.OptimizedComputeRequested
                CompilerEvidence=if ($pass -eq '1') { 'Mask pass ran' } else { 'Baseline compiled' }
                RecordedUTC=$Matches[3]; Phase=$Matches[4]
                ProgramValidationEvents=$Matches[5]; ProgramFallbackEvents=$Matches[6]
                MaskCandidates=$v[0]; BooleanAliases=$v[1]; WordAliases=$v[2]
                SelectArmsSimplified=$v[3]; RemainingCandidates=$v[4]; DXILBytes=$v[5]
            }
        }
    }
    if (!$seen) {
        [pscustomobject][ordered]@{
            Shader=$shader; OptimizedComputeRequested=$meta.OptimizedComputeRequested
            CompilerEvidence='No matching compiler receipt'; RecordedUTC=''; Phase=''
            ProgramValidationEvents=''; ProgramFallbackEvents=''; MaskCandidates=''; BooleanAliases=''
            WordAliases=''; SelectArmsSimplified=''; RemainingCandidates=''; DXILBytes=''
        }
    }
}
$report | Export-Csv -LiteralPath $dest -NoTypeInformation
