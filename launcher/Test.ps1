. "$PSScriptRoot\Drive.ps1"

# A bad preference or an unreadable old save must not lock the user out
# of Folders, Prepare or Preload. Never substitute another save on error.
function Get-PatrickTestPaths([string]$Local,[string]$Desktop,[string]$Paths) {
    $ErrorActionPreference = 'Stop'
    $game = Join-Path $Desktop 'GTA VI Game Files\game_scarlett_master.exe'
    $profile = ''
    try {
        Assert-PlainPath $Paths
        if ([IO.File]::Exists($Paths)) {
            $saved = [IO.File]::ReadAllText($Paths) | ConvertFrom-Json
            if ($saved.Game -isnot [string] -or [IO.Path]::GetFileName($saved.Game) -ne 'game_scarlett_master.exe' -or
                $saved.PSObject.Properties.Name -notcontains 'Profile' -or
                ($null -ne $saved.Profile -and $saved.Profile -isnot [string])) {
                throw 'Unexpected folder settings.'
            }
            $game = $saved.Game
            if ($saved.Profile) {
                if (!(Test-PatrickSave $saved.Profile)) { throw 'The selected save is missing or empty.' }
                $profile = $saved.Profile
            }
        } else {
            $profile = [string](Find-PatrickSave $Local)
        }
    } catch {
        Write-Warning "Choose folders again with option 5. $($_.Exception.Message)"
    }
    return [pscustomobject]@{Game=$game;Profile=$profile}
}

# Both the Actions wrapper and the inner runtime are pinned. Stage into a
# unique scratch directory before using the same installer as the desktop.
function Install-PatrickCandidate([string]$Package,[string]$Libraries,[string]$Bin,$Build,$Navi) {
    Assert-PlainPath $Bin
    Assert-PatrickFile $Package $Build.sha256
    $temp = "$Bin.$([guid]::NewGuid().ToString('N'))"
    $inner = "$temp.zip"
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($Package)
        try {
            if ($zip.Entries.Count -ne 1 -or $zip.Entries[0].FullName -cne 'Patrick-Runtime.zip') { throw 'Unexpected Test 1 build layout.' }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.Entries[0],$inner)
        } finally { $zip.Dispose() }
        Assert-PatrickFile $inner $Build.bundle_sha256
        [IO.Compression.ZipFile]::ExtractToDirectory($inner,$temp)
        Install-PatrickRuntime $temp $Libraries $Bin $Build $Navi
    } finally {
        [IO.File]::Delete($inner)
        if ([IO.Directory]::Exists($temp)) { Remove-Item -LiteralPath $temp -Recurse -Force }
    }
}

function Invoke-PatrickTest {
    param([ValidateSet('Diagnostic','Clean','Prepare','Warm')][string]$Mode,
          [string]$Root,[string]$Desktop,[string]$GameExe,[string]$Save,$Build,$Navi,
          [Parameter(Mandatory)]$Shared,[ValidateSet('Native','Quality')][string]$Scale='Native')
    $ErrorActionPreference = 'Stop'
    if ($Build.commit -cnotmatch '^[a-f0-9]{40}$' -or $Navi.commit -ne $Build.navi -or $Build.generation -ne 1 -or $Build.version -cne '1.0.3') {
        throw 'Unrecognized Test 1 runtime. Update the prerelease checkout.'
    }
    if ($Mode -ne 'Prepare' -and (![IO.File]::Exists($GameExe) -or [IO.Path]::GetFileName($GameExe) -ne 'game_scarlett_master.exe')) {
        throw 'Choose the game folder with option 5 first.'
    }
    $packages = New-PatrickFolder "$Root\Packages"
    $cache = $Shared.Runtime
    if (!$Shared.Lease.CanWrite -or $Shared.Lease.Name -ne "$($Shared.Base)\session.lock") { throw 'No active shared cache session.' }
    $name = "Patrick-103-T1-$($Build.commit).zip"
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
        Install-PatrickCandidate $package $libraries $bin $Build $Navi
        if ($Mode -eq 'Prepare') {
            Write-Host 'Patrick, RDNA1 profile, graphics libraries and PresentMon verified.' -ForegroundColor Green
            Write-Host 'Use option 6 to verify and warm known pipelines before driving.'
            return
        }
        $session = New-PatrickSession $Root $id $Mode $Save $bin $Scale
        $out = $session.Report
        $Build | ConvertTo-Json | Set-Content -LiteralPath "$out\build.json" -Encoding ASCII
        $geometry = if ($Mode -eq 'Diagnostic') { Join-Path $out 'geometry.csv' } else { '' }
        $info = New-PatrickStartInfo $bin $GameExe $session.Data $cache $geometry
        $info.WorkingDirectory = $run
        Assert-PatrickProfile $info $session.Profile $cache
        $result = Invoke-PatrickEnsurePreload -StartInfo $info -RunDirectory $run -Shared $Shared -Build $Build -Scale $Scale
        foreach ($file in 'preload-summary.json','preload-err.log','preload-out.log') {
            if ([IO.File]::Exists("$run\$file")) { [IO.File]::Copy("$run\$file","$out\$file") }
        }
        if (!$result.CanPlay) { throw "Patrick could not finish preparation. See $out\preload-summary.json." }
        Write-Host "Patrick preparation    $($result.Status)"
        if ($Mode -eq 'Warm') { return }
        try {
            $last = Get-PatrickWarmReceipt $Shared $Build $Scale
            if ($last) { Write-PatrickState "$out\last-preload.json" $last }
        } catch { Write-Warning 'The previous preload receipt could not be read.' }
        Write-Host "Launching Patrick Test 1 | $Mode | 1080p FSR $Scale | Borderless" -ForegroundColor Cyan
        Write-Host 'Automatic opening 8 minutes. Ctrl+Shift+1 starts a 3-minute drive. Ctrl+Shift+0 cancels it.'
        Write-Host 'Ctrl+Shift+3 marks lighting, 4 shadows, 6 stutter.'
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
                    if ([IO.File]::Exists("$out\sharedcache-summary.json")) {
                        $plans = [IO.File]::ReadAllText("$out\sharedcache-summary.json") | ConvertFrom-Json
                        Write-Host "SharedCache    $($plans.Status)    Shortlist $($plans.Shortlisted)    Previously seen $($plans.SeenBefore)"
                    }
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
