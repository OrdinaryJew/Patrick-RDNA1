param([Parameter(Mandatory)][string]$Output)
$ErrorActionPreference='Stop'
# The native producer writes numeric rows with no quoted fields. Only repair
# the exported copy. The complete original stays under Runtime\logs.
$file=Join-Path $Output 'native.csv'
$lines=[IO.File]::ReadAllLines($file)
if ($lines.Length -lt 2) {
    Add-Content "$Output\status.txt" 'INCOMPLETE: missing native data rows'
    return
}
$width=$lines[0].Split(',').Length
$last=$lines.Length-1
while ($last -gt 0 -and ($lines[$last].Split(',').Length -ne $width -or $lines[$last].EndsWith(','))) { $last-- }
if ($last -lt $lines.Length-1) {
    Add-Content "$Output\status.txt" "Discarded $($lines.Length-1-$last) partial native tail rows from report copy"
    [IO.File]::WriteAllLines($file,[string[]]$lines[0..$last])
}
if (!$last) { Add-Content "$Output\status.txt" 'INCOMPLETE: no intact native data rows' }
