# Render a single row. Leave the last column empty to avoid terminal wrapping.
function Format-PatrickProgress {
    param([int]$Width,[string]$Trial,[int]$Seconds,[int]$Percent,[string]$Label,[int]$Idle)
    $length=[Math]::Max(1,[Math]::Min($Width-1,112))
    $slots=if ($length -ge 72) { 20 } else { 8 }
    if ($Percent -lt 0) {
        $pos=$Seconds % $slots
        $bar=('-' * $pos)+'>'+('-' * ($slots-$pos-1))
        $value='Scan'
    } else {
        $Percent=[Math]::Min(100,$Percent)
        $done=[int][Math]::Floor($Percent*$slots/100.0)
        $bar=('#' * $done)+('-' * ($slots-$done))
        $value='{0,3}%' -f $Percent
    }
    $clock='{0:00}:{1:00}' -f [int][Math]::Floor($Seconds/60.0),($Seconds%60)
    $row="[$bar] $value $clock $Trial  $Label"
    if ($Idle -ge 20) { $row="[$bar] $value $clock $Trial  Waiting for output ($Idle s)" }
    return $row.PadRight($length).Substring(0,$length)
}
