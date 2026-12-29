# Diagnostic device views from one command. A set may cover only a prefix
# of the shader's inputs. These aggregate labels never grant draw authority.
param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
Set-StrictMode -Off
. "$PSScriptRoot\..\test1\Storage.ps1"

$dest=Join-Path $Output 'test52-join.csv'
$siteDest=Join-Path $Output 'test52-join-sites.csv'
foreach ($path in $dest,$siteDest) {Assert-PlainPath $path;[IO.File]::Delete($path)}
$profile=Join-Path $Output 'active-profile.txt'
$raw=Join-Path $Output 'patrick-join47.txt'
$coverage=Join-Path $Output 'test52-coverage.csv'
foreach ($path in $profile,$raw,$coverage) {
    Assert-PlainPath $path
    if (![IO.File]::Exists($path)) {return}
}
if ([IO.FileInfo]::new($profile).Length -gt 64KB -or [IO.FileInfo]::new($raw).Length -gt 8MB -or
    [IO.FileInfo]::new($coverage).Length -gt 1MB) {return}
$meta=Get-Content -LiteralPath $profile -Raw | ConvertFrom-StringData
if ($meta.Generation -cne '52' -or $meta.Rendering52 -cne 'Candidate' -or
    $meta.CoarseGpu -ceq 'True' -or $meta.CaptureMode -cne 'Diagnostic' -or $meta.ProfileGpu -cne 'True') {return}

# Coverage has already resolved the marker and PresentMon clocks. Do not
# attach an event to both drives even in a damaged recording.
$windows=@{}
foreach ($w in (Import-Csv -LiteralPath $coverage)) {
    if ($windows.Count -ge 16 -or $w.Segment -cnotmatch '\AManual[0-9]{1,6}-[1-9][0-9]{0,19}\z' -or
        $windows.ContainsKey($w.Segment) -or $w.StartUtcMs -cnotmatch '\A[1-9][0-9]{12}\z' -or
        $w.EndExclusiveUtcMs -cnotmatch '\A[1-9][0-9]{12}\z' -or
        ([long]$w.EndExclusiveUtcMs - [long]$w.StartUtcMs) -ne 180000) {return}
    $at=[long]$w.StartUtcMs
    foreach ($prior in $windows.Values) {if ([Math]::Abs($at-$prior) -lt 180000) {return}}
    $windows[$w.Segment]=$at
}
if (!$windows.Count) {return}

# Join only with records already accepted by Templates.ps1 for this segment.
# Missing template evidence does not erase a valid device-only observation.
$trusted=@{}
$templates=@{}
$templateSummary=Join-Path $Output 'test52-templates.csv'
$templateLog=Join-Path $Output 'patrick-templates46.txt'
foreach ($path in $templateSummary,$templateLog) {Assert-PlainPath $path}
if ([IO.File]::Exists($templateSummary) -and [IO.File]::Exists($templateLog) -and
    [IO.FileInfo]::new($templateSummary).Length -lt 1MB -and [IO.FileInfo]::new($templateLog).Length -le 3MB) {
    foreach ($row in (Import-Csv -LiteralPath $templateSummary)) {
        if ($row.Mode -ceq 'Diagnostic' -and $row.FileStatus -cin 'Sampled','AtLimit' -and
            $row.InventoryStatus -ceq 'Loaded' -and $row.AuthorizesReplay -ceq 'False' -and
            $windows.ContainsKey($row.Segment)) { $trusted[$row.Segment]=$true }
    }
    if ($trusted.Count) {
        $n=0
        foreach ($line in [IO.File]::ReadLines($templateLog)) {
             $n++
            if ($n -le 2) {continue}
            $f=$line.Split(',')
            if ($n -gt 8194 -or $f.Count -ne 19 -or $f[18] -cne '0' -or $templates.ContainsKey($f[2])) {
                $trusted.Clear(); $templates.Clear(); break
            }
            $templates[$f[2]]=$f
        }
    }
}

# Validate consecutive records as a unit. Bounds match join47.rs. No
# partial or repeated serial can count, even if it had a similar timestamp.
$header='UtcMs,Epoch,InputId,Mesh,Pixel,Stop,Count,Ordinal,Slot,Dword,Bytes,Class,SetClass,Status'
$shape='\A[1-9][0-9]{12},[1-9][0-9]{0,19},(?:[a-f0-9]{16},){3}[A-Za-z][A-Za-z0-9_]{0,63},[1-6],[1-6],(?:0|[1-9][0-9]{0,2}),(?:0|[1-9][0-9]{0,9}),[1-9][0-9]{0,4},(?:(?:0|[1-9][0-9]{0,4}),){2}(?:Valid|MapFailed)\z'
$allowed=@('443890ea4e874255,af0cbb33fc5c402f','674baed2c9ef9873,86077023d6c1ec62')
$groups=@{}
$seen=@{}
$symbols=@{}
$identities=@{}
$total=0
$reader=[IO.File]::OpenText($raw)
try {
    $stream=$reader.BaseStream
    if (!$stream.Length) {return}
    [void]$stream.Seek(-1,[IO.SeekOrigin]::End)
    if ($stream.ReadByte() -ne 10) {return}
    [void]$stream.Seek(0,[IO.SeekOrigin]::Begin)
    if ($reader.ReadLine() -cne $header) {return}
    while ($null -ne ($line=$reader.ReadLine())) {
        if ($line -cnotmatch $shape) {return}
        $first=$line.Split(',')
        $serial=$first[2];$pair=$first[3,4] -join ',';$count=[int]$first[6]
        if ($serial -ceq '0000000000000000' -or $pair -cnotin $allowed -or $seen.ContainsKey($serial) -or $seen.Count -ge 4096) {return}
        $seen[$serial]=$true
        $epoch=[uint64]$first[1];$utc=[long]$first[0]
        $valid=$first[13] -ceq 'Valid'
        $groupId=$first[12]
        $prefix=$first[0..6] -join ','
        $sites=@{}
        $labels=@()
        $bytes=0
        for ($i=1; $i -le $count; $i++) {
            if ($i -gt 1) { $line=$reader.ReadLine() }
            if (!$line -or $line -cnotmatch $shape) {return}
            $f=$line.Split(',')
            if (($f[0..6] -join ',') -cne $prefix -or [int]$f[7] -ne $i -or $f[12] -cne $groupId -or
                $f[13] -cne $first[13] -or [int]$f[8] -gt 255 -or [long]$f[9] -ge 4294967295 -or [int]$f[10]%4 -or
                [int]$f[11] -gt 28672 -or [int]$groupId -gt 28672 -or
                ($f[11] -cne '0') -ne $valid -or ($groupId -cne '0') -ne $valid) {return}
            $bytes+=[int]$f[10]
            $site=$f[8,9] -join '/'
            if ($sites.ContainsKey($site) -or $bytes -gt 65536) {return}
            $sites[$site]=$true
            $name=$site+'/'+$f[10]
            $symbol=$f[11]
            if ($valid) {
                $where="View,$pair,$name"
                if ($symbols.ContainsKey($symbol) -and $symbols[$symbol] -cne $where) {return}
                $symbols[$symbol]=$where
            }
            $labels+=@{Key=$name;Class=$symbol}
        }
        $total+=$bytes
        if ($total -gt 32MB) {return}
        $layout=($labels | ForEach-Object {$_.Key}) -join '|'
        if ($valid) {
            $signature='Set,'+$pair+','+$first[5]+','+$layout+','+(($labels | ForEach-Object {$_.Class}) -join '/')
            if (($symbols.ContainsKey($groupId) -and $symbols[$groupId] -cne $signature) -or
                ($identities.ContainsKey($signature) -and $identities[$signature] -cne $groupId)) {return}
            $symbols[$groupId]=$signature
            $identities[$signature]=$groupId
        }
        foreach ($segment in $windows.Keys) {
            $start=$windows[$segment]
            if ($utc -lt $start -or $utc-$start -ge 180000) {continue}
            $status=''
            if ($trusted[$segment] -and $templates.ContainsKey($serial)) {
                $sample=$templates[$serial]
                if (($sample[3,4] -join ',') -ceq $pair -and $sample[1] -ceq $first[1] -and
                    [long]$sample[0] -ge $start -and ([long]$sample[0]-$start) -lt 180000) { $status=$sample[7] }
            }
            $labels+=@{Key=$layout;Class=$groupId}
            for ($j=0; $j -le $count; $j++) {
                $label=$labels[$j]
                $kind=if ($j -eq $count) {'Set'} else {'Site'}
                $key=$segment+','+$pair+','+$first[5]+','+$kind+','+$label.Key
                if (!$groups.ContainsKey($key)) {
                    $groups[$key]=@{
                        Row=[pscustomobject][ordered]@{
                            Segment=$segment;Mesh=$first[3];Pixel=$first[4];Stop=$first[5]
                            Kind=$kind;SlotDwordBytes=$label.Key;Observations=0;MapFailed=0;Valid=0
                            DistinctClasses=0;CrossEpochClasses=0;CrossEpochSamples=0
                            TemplateEvidence=[bool]$trusted[$segment];TemplateJoined=0;TemplateSaved=0
                            TemplateValidated=0;ValidatedOnRecurringClass=0;TemplateInvalidated=0
                            AuthorizesReplay=$false;SavedMs=$null
                        }
                        Classes=@{}
                    }
                }
                $bucket=$groups[$key];$r=$bucket.Row
                $r.Observations++
                if (!$valid) {$r.MapFailed++;continue}
                $r.Valid++
                if ($status) {$r.TemplateJoined++}
                if ($status -ceq 'Saved') {$r.TemplateSaved++}
                if ($status -ceq 'Invalidated') {$r.TemplateInvalidated++}
                if ($status -ceq 'Validated') {$r.TemplateValidated++}
                if (!$bucket.Classes.ContainsKey($label.Class)) {
                    $bucket.Classes[$label.Class]=@{Earliest=$epoch;Initial=0;Later=0;Checks=0;InitialChecks=0}
                }
                $track=$bucket.Classes[$label.Class]
                # Fence landing can differ from recording order. Count only
                # epochs after the minimum, excluding every same-epoch copy.
                if ($epoch -lt $track.Earliest) {
                    $track.Later+=$track.Initial
                    $track.Initial=0; $track.InitialChecks=0; $track.Earliest=$epoch
                }
                if ($status -ceq 'Validated') {$track.Checks++}
                if ($epoch -eq $track.Earliest) {
                    $track.Initial++
                    if ($status -ceq 'Validated') {$track.InitialChecks++}
                } else {$track.Later++}
            }
            break
        }
    }
} catch { return }
finally {$reader.Dispose()}

$results=foreach ($bucket in $groups.Values) {
    $r=$bucket.Row
    $r.DistinctClasses=$bucket.Classes.Count
    foreach ($track in $bucket.Classes.Values) {
        if ($track.Later -gt 0) {$r.CrossEpochClasses++}
        $r.CrossEpochSamples+=$track.Later
        $r.ValidatedOnRecurringClass+=($track.Checks-$track.InitialChecks)
    }
    $r
}
foreach ($kind in 'Set','Site') {
    $path=if ($kind -ceq 'Set') {$dest} else {$siteDest}
    if ($groups.Count) {
        $results | Where-Object { $_.Kind -ceq $kind } | Sort-Object Segment,Mesh,Pixel,Stop,SlotDwordBytes |
            Export-Csv -LiteralPath $path -NoTypeInformation
    }
}
