# Derive a portable mesh/pixel index from the verified local preparation audit.
# This file identifies shader layouts only. It cannot authorize geometry replay.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Cache)
$ErrorActionPreference='Stop'
if (!(Get-Command Assert-PlainPath -CommandType Function -ErrorAction SilentlyContinue)) {
    . "$PSScriptRoot\..\test1\Storage.ps1"
}
$source=Join-Path $Cache 'patrick-assets16.csv'
$list=Join-Path $Cache 'patrick-pairs16.csv'
$target=Join-Path $Cache 'patrick-catalog24.csv'
$receipt=Join-Path $Cache 'patrick-catalog24.txt'
foreach ($file in $source,$list,$target,$receipt) { Assert-PlainPath $file }
if (![IO.Directory]::Exists($Cache) -or (Split-Path $Cache -Leaf) -cnotmatch '\Alocal-[a-f0-9]{12}\z') {
    throw 'Expected a Patrick cache generation.'
}

function Get-LayoutFingerprint24([string]$Path,[long]$Limit) {
    if (![IO.File]::Exists($Path)) { return 'Absent' }
    if ([IO.FileInfo]::new($Path).Length -gt $Limit) { return 'Oversize' }
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}
function Write-LayoutFile24([string]$Path,[string[]]$Lines) {
    # Atomic replacement. Never write through a hard link to another generation.
    $tmp=$Path+'.'+[guid]::NewGuid().ToString('N')
    $backup=$tmp+'.old'
    try {
        [IO.File]::WriteAllLines($tmp,$Lines,[Text.Encoding]::ASCII)
        if ([IO.File]::Exists($Path)) { [IO.File]::Replace($tmp,$Path,$backup) }
        else { [IO.File]::Move($tmp,$Path) }
    } finally {
        [IO.File]::Delete($tmp)
        [IO.File]::Delete($backup)
    }
}
$auditHash=Get-LayoutFingerprint24 $source 8MB
$listHash=Get-LayoutFingerprint24 $list 256KB
# A cache hit reads only the two small reports and the index, no shader tree.
if ([IO.File]::Exists($receipt) -and [IO.FileInfo]::new($receipt).Length -le 1024 -and
    [IO.File]::Exists($target) -and [IO.FileInfo]::new($target).Length -le 8MB) {
    $prior=[IO.File]::ReadAllLines($receipt)
    if ($prior.Length -eq 9 -and $prior[0] -ceq 'Schema=1' -and $prior[1] -ceq "AuditSHA256=$auditHash" -and
        $prior[2] -ceq "RequestsSHA256=$listHash" -and
        $prior[3] -ceq "CatalogSHA256=$(Get-LayoutFingerprint24 $target 8MB)" -and
        $prior[4] -cmatch '\APairs=[0-9]{1,5}\z' -and $prior[5] -cmatch '\AReady=[0-9]{1,5}\z' -and
        $prior[6] -cmatch '\APartial=[0-9]{1,5}\z' -and $prior[7] -cmatch '\ABlocked=[0-9]{1,5}\z' -and
        $prior[8] -cmatch '\ARejected=[0-9]{1,6}\z') {
        Write-Host "Patrick Assets    Local shader index unchanged    $($prior[4])"
        return
    }
}

$header='mesh,pixel,variant,kind,status,original_bytes,packed_bytes,vertex_words,vertex_read,primitive_words,primitive_read,unused_attributes,partial_attributes,unpack,build_us,standard'
$keys=@{}
$rejected=0
# Keep a pair even if it was requested but did not yield a shader. Unknown
# fields, driver diagnostics and user paths must never enter this report.
if ($listHash.Length -eq 64) {
    $n=0
    foreach ($key in [IO.File]::ReadLines($list)) {
        if (++$n -gt 4508) { $rejected++; break }
        if ($key -cmatch '\A[0-9a-f]{16},[0-9a-f]{16}\z') { $keys[$key]=@{} }
        else { $rejected++ }
    }
}
if ($auditHash.Length -eq 64) {
    $n=0
    foreach ($line in [IO.File]::ReadLines($source)) {
        if (++$n -eq 1) {
            if ($line -cne $header) { $rejected++; break }
            continue
        }
        if ($n -gt 32769) { $rejected++; break }
        if ($line.Length -gt 512 -or $line -cnotmatch '\A([0-9a-f]{16},[0-9a-f]{16}),') { $rejected++; continue }
        $key=$Matches[1]
        if (!$keys.ContainsKey($key)) { $keys[$key]=@{} }
        $entry=$keys[$key]
        $f=$line.Split(',')
        if ($f.Length -ne 16) { $rejected++; $entry.Invalid=$true; continue }
        if ($f[3] -ceq 'unmatched' -and !$f[2]) { $entry.Unmatched=$true; continue }
        if ($f[2] -cnotmatch '\A[01]\z' -or $f[3] -cnotin 'compact','stores' -or
            $f[5] -cnotmatch '\A[1-9][0-9]{0,9}\z' -or $f[15] -cnotmatch '\A[a-z0-9_]{1,48}\z') {
            $rejected++; $entry.Invalid=$true; continue
        }
        $slot=$f[2]
        if ($entry.ContainsKey($slot)) {
            # A conflicting audit cannot establish which variant was valid.
            $rejected++; $entry.Invalid=$true; continue
        }
        $size=[long]$f[5]
        $after=$size
        $special=$f[4] -cin 'created','reused'
        if ($special) {
            if ($f[6] -cnotmatch '\A[1-9][0-9]{0,9}\z' -or [long]$f[6] -gt $size) {
                $rejected++; $entry.Invalid=$true; continue
            }
            $after=[long]$f[6]
        }
        $entry[$slot]=@{
            Standard=($f[15] -cin 'created','reused'); Indexed=($f[13] -cin 'created','reused')
            Compact=($special -and $f[3] -ceq 'compact'); Stores=($special -and $f[3] -ceq 'stores')
            Original=$size; Packed=$after
        }
    }
} else { $rejected++ }
# Bit zero represents the base shader. Bit one represents a distinct
# alternative when available. Single-variant coverage is not a load error.
# Byte columns sum logical group sizes across distinct variants. For an
# unchanged layout, use the original size. These totals do not measure VRAM.
$lines=[Collections.Generic.List[string]]::new()
$lines.Add('Mesh,Pixel,Variants,Ready,Compact,Indexed,OriginalBytes,PackedBytes,Status,VariantMask,ReadyMask,CompactMask,IndexedMask,StoresMask,Reason,Original0,Packed0,Original1,Packed1')
$counts=@{Ready=0;Partial=0;Blocked=0}
foreach ($key in ($keys.Keys | Sort-Object)) {
    $entry=$keys[$key]
    $variants=0; $ready=0; $compact=0; $indexed=0; $before=0L; $after=0L
    $variantBits=0; $readyBits=0; $compactBits=0; $indexedBits=0; $storeBits=0
    $state='Blocked'; $reason='NoAudit'
    $original0=$null; $packed0=$null; $original1=$null; $packed1=$null
    if ($entry.Invalid) { $reason='Invalid' }
    elseif ($entry.Unmatched) { $reason='Unmatched' }
    else {
        foreach ($i in 0,1) {
            $v=$entry[[string]$i]
            if (!$v) { continue }
            $bit=1 -shl $i
            $variants++; $variantBits+=$bit
            if ($v.Standard) { $ready++; $readyBits+=$bit }
            if ($v.Indexed) { $indexed++; $indexedBits+=$bit }
            if ($v.Compact) { $compact++; $compactBits+=$bit }
            if ($v.Stores) { $storeBits+=$bit }
            $before+=$v.Original; $after+=$v.Packed
            if ($i -eq 0) { $original0=$v.Original; $packed0=$v.Packed }
            else { $original1=$v.Original; $packed1=$v.Packed }
        }
        if ($ready -eq 2) { $state='Ready'; $reason='Both' }
        elseif ($ready -eq 1) {
            $state='Partial'
            $reason=if ($variants -eq 1) { 'Single' } else { 'ReaderGap' }
        } elseif ($variants) { $reason='ReaderGap' }
    }
    $counts[$state]++
    $lines.Add("$key,$variants,$ready,$compact,$indexed,$before,$after,$state,$variantBits,$readyBits,$compactBits,$indexedBits,$storeBits,$reason,$original0,$packed0,$original1,$packed1")
}
if ($auditHash -cne (Get-LayoutFingerprint24 $source 8MB) -or $listHash -cne (Get-LayoutFingerprint24 $list 256KB)) {
    throw 'Patrick shader audit changed while indexing.'
}
Write-LayoutFile24 $target ($lines.ToArray())
$record=@('Schema=1',"AuditSHA256=$auditHash","RequestsSHA256=$listHash","CatalogSHA256=$(Get-LayoutFingerprint24 $target 8MB)",
    "Pairs=$($keys.Count)","Ready=$($counts.Ready)","Partial=$($counts.Partial)","Blocked=$($counts.Blocked)","Rejected=$rejected")
Write-LayoutFile24 $receipt $record
Write-Host "Patrick Assets    Shader pairs $($keys.Count)    Both variants $($counts.Ready)    One $($counts.Partial)    Blocked $($counts.Blocked)"
if ($rejected) { Write-Warning "Skipped $rejected invalid or unavailable shader audit records. Check the local index before comparing coverage." }
