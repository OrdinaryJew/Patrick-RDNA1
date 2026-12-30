# Use the verified native schema for both the counter checks and window aggregation.
param([ValidateSet(16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62)][int]$Generation=16,[switch]$SchemaPath)
$ErrorActionPreference='Stop'
# Tests 37 through 40 retain the Test 36 CSV. Test 43 adds a separate device file to the Test 42 schema.
$schema = if ($Generation -in 43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62) { "$PSScriptRoot\..\test42\runtime.patch" } elseif ($Generation -in 37,38,39,40) { "$PSScriptRoot\..\test36\runtime.patch" } elseif ($Generation -ge 17) { "$PSScriptRoot\..\test$Generation\runtime.patch" } else { "$PSScriptRoot\assets.patch" }
if ($SchemaPath) { return $schema }
$header=(Select-String -LiteralPath $schema -Pattern '^\+.*"elapsed_us,window,frame_us' | Select-Object -First 1).Line
$extra=[regex]::Match($header,'flags_extent_invalid_total,([a-z0-9_,]+?),shader_hits_total')
if (!$extra.Success) { throw "Missing Test $Generation counter block." }
foreach ($name in $extra.Groups[1].Value.Split(',')) {
    if ($name -match '^([a-z][a-z0-9_]+)_total$') { $Matches[1] }
    else { throw "Invalid counter $name" }
}
