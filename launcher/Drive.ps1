. "$PSScriptRoot\Runtime.ps1"
. "$PSScriptRoot\Shared.ps1"
. "$PSScriptRoot\Prepare-Shaders.ps1"
. "$PSScriptRoot\Report.ps1"

function New-PatrickSession([string]$Root,[string]$Id,[string]$Mode,[string]$Save,[string]$Bin,[ValidateSet('Native','Quality')][string]$Scale='Native') {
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
        [IO.File]::Copy("$Bin\preset\$f","$profile\$f")
    }
    # LarpNaviCore stores scale only in the INI. Change the disposable
    # profile, leaving the verified RDNA1 preset and source save untouched.
    if ($Scale -eq 'Quality') {
        $ini = [IO.File]::ReadAllText("$profile\settings.ini")
        if ([regex]::Matches($ini,'(?m)^upscaler_mode = native\r?$').Count -ne 1) { throw 'Unexpected RDNA1 scale.' }
        [IO.File]::WriteAllText("$profile\settings.ini",$ini.Replace('upscaler_mode = native','upscaler_mode = quality'))
    }
    [IO.File]::WriteAllText("$out\scale.txt",$Scale)
    [IO.File]::Copy("$profile\settings.ini","$out\requested.ini")
    [IO.File]::Copy("$Bin\preset\user.env","$out\preset.txt")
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
        try {
            & "$PSScriptRoot\Mark-Patrick.ps1" -Session $out -PresentMon $PresentMon -GameId $game.Id -AmdSampler $Sampler -SoftwareTrace:$SoftwareTrace
        } catch {
            Write-Warning "Capture stopped. Runtime logs will still be saved. $_"
            [IO.File]::WriteAllText("$out\capture-error.txt",$_.Exception.Message)
        }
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
function Invoke-PatrickTest {
    param([ValidateSet('Diagnostic','Clean','Prepare','Warm')][string]$Mode,
          [string]$Root,[string]$Desktop,[string]$GameExe,[string]$Save,$Build,$Navi,
          [Parameter(Mandatory)]$Shared,[ValidateSet('Native','Quality')][string]$Scale='Native')
    $ErrorActionPreference = 'Stop'
    if ($Build.commit -cnotmatch '^[a-f0-9]{40}$' -or $Navi.commit -ne $Build.navi -or $Build.generation -ne 64) {
        throw 'Unrecognized Test 64 runtime. Update the prerelease checkout.'
    }
    if ($Mode -ne 'Prepare' -and (![IO.File]::Exists($GameExe) -or [IO.Path]::GetFileName($GameExe) -ne 'game_scarlett_master.exe')) {
        throw 'Choose the game folder with option 5 first.'
    }
    $packages = New-PatrickFolder "$Root\Packages"
    $cache = $Shared.Runtime
    if (!$Shared.Lease.CanWrite -or $Shared.Lease.Name -ne "$($Shared.Base)\session.lock") { throw 'No active shared cache session.' }
    $name = "Patrick-102-T64-$($Build.commit).zip"
    $package = & "$PSScriptRoot\Get-Candidate.ps1" -Pin $Build -Packages $packages -Name $name -BrowserFallback
    $libraries = Get-PatrickLibraries $packages $Navi
    $pm = & "$PSScriptRoot\Get-PatrickPresentMon.ps1" -Directory $packages
    $id = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + [guid]::NewGuid().ToString('N').Substring(0,6)
    $run = New-PatrickFolder "$Root\Runs\$id"
    # Navi keys its warm manifest to the absolute D3D12Core.dll path. Keep
    # the path stable while replacing every DLL with a freshly verified copy.
    $runtime = $Shared.Install
    $bin = Join-Path $runtime bin
    Assert-PlainPath $bin
    if ([IO.Directory]::Exists($bin)) { [IO.Directory]::Move($bin,"$runtime\interrupted-$id") }
    try {
        Install-PatrickRuntime $package $libraries $bin $Build $Navi
        if ($Mode -eq 'Prepare') {
            Write-Host 'Patrick, RDNA1 profile, graphics libraries and PresentMon verified.' -ForegroundColor Green
            Write-Host 'Navi builds its own cache as you play. Option 6 warms known pipelines.'
            return
        }
        $session = New-PatrickSession $Root $id $Mode $Save $bin $Scale
        $out = $session.Report
        $Build | ConvertTo-Json | Set-Content -LiteralPath "$out\build.json" -Encoding ASCII
        $geometry = if ($Mode -eq 'Diagnostic') { Join-Path $out 'geometry.csv' } else { '' }
        $info = New-PatrickStartInfo $bin $GameExe $session.Data $cache $geometry
        $info.WorkingDirectory = $run
        Assert-PatrickProfile $info $session.Profile $cache
        if ($Mode -eq 'Warm') {
            Save-PatrickWarmReceipt $Shared $Build $Scale @{Status='Running'}
            try { $result = Invoke-PatrickPreload -StartInfo $info -RunDirectory $run }
            catch {
                Save-PatrickWarmReceipt $Shared $Build $Scale @{Status='Failed'}
                throw
            }
            Save-PatrickWarmReceipt $Shared $Build $Scale $result
            foreach ($file in 'preload-summary.json','preload-err.log','preload-out.log') {
                [IO.File]::Copy("$run\$file","$out\$file")
            }
            Write-Host "Preload logs saved in $out"
            return
        }
        try {
            $last = Get-PatrickWarmReceipt $Shared $Build $Scale
            if ($last) { Write-PatrickState "$out\last-preload.json" $last }
        } catch { Write-Warning 'The previous preload receipt could not be read.' }
        Write-Host "Launching Patrick Test 64 | $Mode | 1080p FSR $Scale | Borderless" -ForegroundColor Cyan
        Write-Host 'Automatic opening 8 minutes. Ctrl+Shift+1 starts a 3-minute drive. Ctrl+Shift+0 cancels it.'
        if ($Mode -eq 'Diagnostic') {
            Write-Host 'Ctrl+Shift+7 road, 8 guardrail, 9 comparison view. Hold each view 5 seconds before and after.'
        }
        Save-PatrickCacheState $cache $out before
        [IO.File]::WriteAllText("$Root\pending-$id.txt",$Mode)
        try {
            Start-PatrickDrive $info $session $pm "$bin\PatrickAmd.exe"
        } finally {
            Save-PatrickCacheState $cache $out after
            $settings = Join-Path $session.Profile 'settings.ini'
            if ([IO.File]::Exists($settings)) { [IO.File]::Copy($settings,"$out\after.ini",$true) }
            Write-Host 'Scoring the drive and saving the report...'
            [void](Export-PatrickReport -Session $out -Cache $Shared.Static -Desktop $Desktop)
            [IO.File]::Delete("$Root\pending-$id.txt")
            if ($Mode -eq 'Diagnostic' -and [IO.File]::Exists("$out\static-summary.json")) {
                try {
                    $targets = [IO.File]::ReadAllText("$out\static-summary.json") | ConvertFrom-Json
                    Write-Host "View comparison    $($targets.Status)    Road $($targets.RoadViews)    Guardrail $($targets.GuardrailViews)    Reference $($targets.ReferenceViews)"
                    if ([IO.File]::Exists("$out\topology-summary.json")) {
                        $indices = [IO.File]::ReadAllText("$out\topology-summary.json") | ConvertFrom-Json
                        Write-Host "Index checks    $($indices.Status)    Complete $($indices.Complete)    Exact returns $($indices.VerifiedReturns)    Target candidates $($indices.Candidates)"
                    }
                } catch { Write-Warning 'The archive is saved. See its detailed diagnostic results.' }
            }
        }
    } finally {
        # Only discard this invocation's extracted binaries. Keep its isolated
        # data, evidence, and the verified input archives for the next start.
        if ([IO.Directory]::Exists($bin) -and !(Get-Process -Name PatrickRuntime -ErrorAction SilentlyContinue)) {
            Remove-Item -LiteralPath $bin -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
function Invoke-PatrickComparison([string]$Root,[string]$Desktop) {
    $ErrorActionPreference = 'Stop'
    $apps = @(Get-Process -Name larp -ErrorAction SilentlyContinue)
    if ($apps.Count -ne 1) { throw 'Start a single standalone Navi session first. Option 8 only records a running larp.exe.' }
    if (Get-Process 'obs64','obs32' -ErrorAction SilentlyContinue) { Write-Warning 'Close OBS before timing the drive.' }
    $packages = New-PatrickFolder "$Root\Packages"
    $pm = & "$PSScriptRoot\Get-PatrickPresentMon.ps1" -Directory $packages
    $id = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + [guid]::NewGuid().ToString('N').Substring(0,6)
    $out = New-PatrickFolder "$Root\Reports\$id"
    [IO.File]::WriteAllText("$out\mode.txt",'External')
    [IO.File]::WriteAllText("$Root\pending-$id.txt",'External')
    Write-Host 'Timing standalone Navi. Settings unverified. Press Ctrl+Shift+1 at the same checkpoint and exit Navi after the end tones.'
    try {
        & "$PSScriptRoot\Mark-Patrick.ps1" -Session $out -PresentMon $pm -GameId $apps[0].Id
    } catch {
        [IO.File]::WriteAllText("$out\capture-error.txt",$_.Exception.Message)
        throw
    } finally {
        [void](Export-PatrickReport -Session $out -Cache "$Root\Cache" -Desktop $Desktop)
        [IO.File]::Delete("$Root\pending-$id.txt")
    }
}
function Restore-PatrickReports([string]$Root,[string]$Desktop,[string]$Cache) {
    $count = 0
    foreach ($marker in (Get-ChildItem -LiteralPath $Root -Filter 'pending-*.txt' -File)) {
        if ($marker.BaseName -notmatch '^pending-([0-9]{8}-[0-9]{6}-[0-9]{3}-[0-9a-f]{6})$') { continue }
        $out = Join-Path "$Root\Reports" $Matches[1]
        Assert-PlainPath $out
        [void](Export-PatrickReport -Session $out -Cache $Cache -Desktop $Desktop)
        [IO.File]::Delete($marker.FullName)
        $count++
    }
    if (!$count) { Write-Host 'No interrupted drive to recover.' }
}
