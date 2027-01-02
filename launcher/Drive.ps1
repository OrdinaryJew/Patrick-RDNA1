. "$PSScriptRoot\Runtime.ps1"
. "$PSScriptRoot\Shared.ps1"
. "$PSScriptRoot\Prepare-Shaders.ps1"
. "$PSScriptRoot\Report.ps1"

function New-PatrickSession([string]$Root,[string]$Id,[string]$Mode,[string]$Save,[string]$Bin,[ValidateSet('Native','Quality')][string]$Scale='Native',
        [ValidateSet('rdna1','stock_s','stock_x')][string]$Preset='rdna1') {
    $selector = Get-PatrickPreset $Bin $Preset
    $dir = Join-Path "$Root\Runs" $Id
    $out = Join-Path "$Root\Reports" $Id
    if (Test-Path -LiteralPath $out) { throw 'This report folder already exists.' }
    $data = Join-Path $dir 'data'
    $profile = Join-Path $data '7952987A'
    if ($Mode -in 'Diagnostic','Clean') {
        Copy-PatrickSave $Save $profile
    } else { [void](New-PatrickFolder $profile) }
    [void](New-PatrickFolder $out)
    foreach ($f in 'settings.ini','settings.mode') {
        [IO.File]::Copy("$selector\$f","$profile\$f")
    }
    # LarpNaviCore stores scale only in the INI. Change the disposable
    # profile, leaving the verified Navi preset and source save untouched.
    if ($Scale -eq 'Quality') {
        $ini = [IO.File]::ReadAllText("$profile\settings.ini")
        if ([regex]::Matches($ini,'(?m)^upscaler_mode = native\r?$').Count -ne 1) { throw 'Unexpected FSR scale.' }
        [IO.File]::WriteAllText("$profile\settings.ini",$ini.Replace('upscaler_mode = native','upscaler_mode = quality'))
    }
    [IO.File]::WriteAllText("$out\scale.txt",$Scale)
    [IO.File]::WriteAllText("$out\profile.txt",$Preset)
    [IO.File]::Copy("$profile\settings.ini","$out\requested.ini")
    [IO.File]::Copy("$selector\user.env","$out\preset.txt")
    [IO.File]::Copy("$Bin\source.txt","$out\source.txt")
    [IO.File]::WriteAllText("$out\mode.txt",$Mode)
    [pscustomobject]@{ Data=$data; Report=$out; Profile=$profile; Directory=$dir }
}

function Start-PatrickDrive($Info,$Session,[string]$PresentMon,[string]$Sampler,[switch]$SoftwareTrace) {
    $out = $Session.Report
    $Info.RedirectStandardOutput = $true
    $Info.RedirectStandardError = $true
    $Info.CreateNoWindow = $true
    $stdout = $stderr = $game = $null
    try {
        $stdout = [IO.File]::Open("$out\play.log",'CreateNew','Write','Read')
        $stderr = [IO.File]::Open("$out\play.err",'CreateNew','Write','Read')
        $game = [Diagnostics.Process]::Start($Info)
        $readOut = $game.StandardOutput.BaseStream.CopyToAsync($stdout)
        $readErr = $game.StandardError.BaseStream.CopyToAsync($stderr)
        if ($PresentMon) { try {
            & "$PSScriptRoot\Mark-Patrick.ps1" -Session $out -PresentMon $PresentMon -GameId $game.Id -AmdSampler $Sampler -SoftwareTrace:$SoftwareTrace
        } catch {
            Write-Warning "Capture stopped. Runtime logs will still be saved. $_"
            [IO.File]::WriteAllText("$out\capture-error.txt",$_.Exception.Message)
        } }
        $game.WaitForExit()
        $readOut.Wait()
        $readErr.Wait()
        [IO.File]::WriteAllText("$out\exit.txt",[string]$game.ExitCode)
        if ($game.ExitCode -ne 0) { Write-Warning "Patrick exited with code $($game.ExitCode)." }
    } finally {
        if ($game) { $game.Dispose() }
        if ($stdout) { $stdout.Dispose() }
        if ($stderr) { $stderr.Dispose() }
    }
}
function Restore-PatrickReports([string]$Root,[string]$Desktop,[string]$Cache) {
    $count = 0
    foreach ($marker in (Get-ChildItem -LiteralPath $Root -Filter 'pending-*.txt' -File)) {
        if ($marker.BaseName -notmatch '^pending-([0-9]{8}-[0-9]{6}-[0-9]{3}-[0-9a-f]{6})$') { continue }
        $out = Join-Path "$Root\Reports" $Matches[1]
        Assert-PlainPath $out
        [void](Export-PatrickReport -Session $out -Cache $Cache -Desktop $Desktop -ReadOnly)
        [IO.File]::Delete($marker.FullName)
        $count++
    }
    if (!$count) { Write-Host 'No interrupted drive to recover.' }
}

# Live saves are shared by the three profiles. The first play copies legacy
# saves once. Publish the directory only after the complete copy is verified.
function Open-PatrickLiveData([string]$UserData,[string]$Template) {
    $data = New-PatrickFolder "$UserData\Patrick\data"
    $live = Join-Path $data '7952987A'
    Assert-PlainPath $live
    if (![IO.Directory]::Exists($live)) {
        # Prefer existing Navi progress. Only read older versions after
        # preparation succeeds, and never merge files from different saves.
        $version = [IO.Directory]::GetParent($UserData)
        $previous = Join-Path $version.Parent.FullName 'Patrick'
        $old = $null
        $release = Join-Path $version.Parent.FullName '1.0.2'
        foreach ($source in "$release\UserData\Navi\data\7952987A",
                            "$previous\UserData\Navi\data\7952987A",
                            "$previous\UserData\data\7952987A",
                            "$previous\Runtimes\VodkaNoMesh\data\7952987A") {
            foreach ($child in 'storage','saves') {
                if ([IO.Directory]::Exists("$source\$child") -and
                    @(Get-PlainFiles "$source\$child" | Where-Object Length -gt 0).Count) {
                    $old = $source
                    break
                }
            }
            if ($old) { break }
        }
        if ($old) {
            $staging = "$live.import-$([guid]::NewGuid().ToString('N'))"
            Copy-PatrickSave $old $staging
            [IO.Directory]::Move($staging,$live)
        } else { [void](New-PatrickFolder $live) }
    }
    foreach ($name in 'settings.ini','settings.mode') {
        $file = Join-Path $live $name
        Assert-PlainPath $file
        $part = "$file.$([guid]::NewGuid().ToString('N')).part"
        try {
            [IO.File]::Copy("$Template\$name",$part)
            if ([IO.File]::Exists($file)) {
                [IO.File]::Replace($part,$file,[System.Management.Automation.Language.NullString]::Value)
            } else { [IO.File]::Move($part,$file) }
        } finally { [IO.File]::Delete($part) }
    }
    return $data
}

function Invoke-PatrickRelease {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Install,[Parameter(Mandatory)][string]$HomeDir,
          [Parameter(Mandatory)][string]$GameExe,[ValidateSet('Preload','Play')][string]$Action,
          [ValidateSet('rdna1','stock_s','stock_x')][string]$Preset='rdna1',
          [ValidateSet('Native','Quality')][string]$Scale='Native',
          [ValidateSet('borderless','windowed')][string]$Display='borderless',
          [ValidateSet('Off','Clean','Diagnostic')][string]$Capture='Off')
    $ErrorActionPreference = 'Stop'
    if (![IO.File]::Exists($GameExe) -or [IO.Path]::GetFileName($GameExe) -ne 'game_scarlett_master.exe' -or
        ![IO.File]::Exists((Join-Path ([IO.Path]::GetDirectoryName($GameExe)) MicrosoftGame.config))) {
        throw 'Select the folder containing the game and MicrosoftGame.config.'
    }
    $navi = Get-Content -LiteralPath "$Install\engine\navi.json" -Raw | ConvertFrom-Json
    $build = Get-Content -LiteralPath "$Install\build.json" -Raw | ConvertFrom-Json
    if ($build.version -cne '1.0.3' -or $build.navi -cne $navi.commit -or $build.commit -cnotmatch '^[a-f0-9]{40}$') {
        throw 'Unexpected Patrick release identity.'
    }
    $root = New-PatrickFolder "$HomeDir\Release-$Preset"
    $packages = New-PatrickFolder "$HomeDir\Packages"
    $desktop = [Environment]::GetFolderPath('Desktop')
    $shared = Open-PatrickSharedCache $root $navi $Preset
    $bin = Join-Path $shared.Install bin
    $id = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + [guid]::NewGuid().ToString('N').Substring(0,6)
    $staged = $false
    try {
        if (Get-Process -Name PatrickRuntime -ErrorAction SilentlyContinue) { throw 'Close the running Patrick session first.' }
        Write-Host 'Checking the graphics libraries...'
        $libraries = Get-PatrickLibraries $packages $navi
        Assert-PlainPath $bin
        if ([IO.Directory]::Exists($bin)) { [IO.Directory]::Move($bin,"$($shared.Install)\interrupted-$id") }
        $staged = $true
        Install-PatrickRuntime "$Install\Native" $libraries $bin $build $navi
        $session = New-PatrickSession $root $id Setup '' $bin $Scale $Preset
        $run = $session.Directory
        $out = $session.Report
        Write-Host "Session logs in $run"
        $cache = $shared.Runtime
        $info = New-PatrickStartInfo $bin $GameExe $session.Data $cache '' $Preset $Display
        $info.WorkingDirectory = $run
        Assert-PatrickProfile $info $session.Profile $cache
        $result = Invoke-PatrickEnsurePreload -StartInfo $info -RunDirectory $run -Shared $shared -Build $build -Scale $Scale
        if (!$result.CanPlay) {
            # The desktop launcher reads PATRICK_ERROR one line at a time.
            $details = @(
                "Status $($result.Status), exit $($result.ExitCode)"
                if ($null -eq $result.Made) { 'No completion record' }
                else { "Completed $($result.Made), optional quad fallbacks $($result.QuadFallbacks)" }
                if ($null -ne $result.HostFailures) { "Host failures $($result.HostFailures)" }
                if ($result.MissingShaders) { "Missing shaders $($result.MissingShaders)" }
                if ($result.PendingPipelines) { "Pending pipelines $($result.PendingPipelines)" }
                if ($result.PendingWrites) { "Pending writes $($result.PendingWrites)" }
                if ($result.WriteFailures) { "Failed writes $($result.WriteFailures)" }
                if ($result.InvalidEvidence) { 'Invalid completion data' }
                if ($result.QueueWarning) { 'Pipeline queue warning' }
                if ($false -eq $result.Stable) { 'Queue changed during final checks' }
            )
            throw "Pipeline preparation did not finish. $($details -join '. '). See $run\preload-summary.json and preload-err.log."
        }
        Write-Host "PATRICK_CACHE=$($result.Status)"
        if ($Action -eq 'Preload') { return }

        $pm = ''
        if ($Capture -ne 'Off') {
            $pm = & "$PSScriptRoot\Get-PatrickPresentMon.ps1" -Directory $packages
            try { Restore-PatrickReports $root $desktop $shared.Static }
            catch { Write-Warning "An earlier benchmark needs recovery. $_" }
        }
        $data = Open-PatrickLiveData "$HomeDir\UserData" $session.Profile
        $geometry = if ($Capture -eq 'Diagnostic') { "$out\geometry.csv" } else { '' }
        $play = New-PatrickStartInfo $bin $GameExe $data $cache $geometry $Preset $Display
        $play.WorkingDirectory = $run
        Assert-PatrickProfile $play "$data\7952987A" $cache
        [IO.File]::WriteAllText("$out\mode.txt",$Capture)
        Write-PatrickState "$out\build.json" $build
        $last = Get-PatrickWarmReceipt $shared $build $Scale
        if ($last) { Write-PatrickState "$out\last-preload.json" $last }
        Save-PatrickCacheState $cache $out before
        if ($pm) { [IO.File]::WriteAllText("$root\pending-$id.txt",$Capture) }
        Write-Host "PATRICK_PLAY=$Preset"
        try {
            Start-PatrickDrive $play $session $pm "$bin\PatrickAmd.exe"
        } finally {
            Save-PatrickCacheState $cache $out after
            if ($pm) {
                [IO.File]::Copy("$data\7952987A\settings.ini","$out\after.ini",$true)
                [void](Export-PatrickReport -Session $out -Cache $shared.Static -Desktop $desktop)
                [IO.File]::Delete("$root\pending-$id.txt")
            }
        }
        if ([IO.File]::ReadAllText("$out\exit.txt").Trim() -ne '0') { throw "Runtime stopped unexpectedly. See $out\play.err." }
    } finally {
        try {
            if ($staged -and [IO.Directory]::Exists($bin) -and !(Get-Process -Name PatrickRuntime -ErrorAction SilentlyContinue)) {
                Remove-Item -LiteralPath $bin -Recurse -Force -ErrorAction SilentlyContinue
            }
        } finally { $shared.Lease.Dispose() }
    }
}
