# Use the verified native schema for both the counter checks and window aggregation.
$ErrorActionPreference='Stop'
$header=(Select-String -LiteralPath "$PSScriptRoot\runtime.patch" -Pattern '^\+.*"elapsed_us,window,frame_us' | Select-Object -First 1).Line
$extra=[regex]::Match($header,'flags_extent_invalid_total,([a-z0-9_,]+?),shader_hits_total')
if (!$extra.Success) { throw 'Missing Test 16 counter block.' }
foreach ($name in $extra.Groups[1].Value.Split(',')) {
    if ($name -match '^([a-z][a-z0-9_]+)_total$') { $Matches[1] }
    else { throw "Invalid counter $name" }
}
