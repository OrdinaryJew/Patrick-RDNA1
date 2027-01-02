# Install into a new directory per invocation. Reuse only digest-checked packages
# and Navi's own versioned caches, never a previously played installation.
. "$PSScriptRoot\Storage.ps1"
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Assert-PatrickFile([string]$File,[string]$Hash) {
    if ($Hash -notmatch '^[a-f0-9]{64}$' -or ![IO.File]::Exists($File) -or
        (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Hash) {
        throw "Unable to verify $File. Move the damaged package aside and run Prepare."
    }
}

function Get-PatrickLibraries([string]$Directory,$Navi) {
    $file = Join-Path $Directory $Navi.archive
    Assert-PlainPath $file
    if (![IO.File]::Exists($file)) {
        $url = "https://github.com/$($Navi.repository)/releases/download/$($Navi.tag)/$($Navi.archive)"
        $part = "$file.$([guid]::NewGuid().ToString('N')).part"
        try {
            Write-Host "Checking Patrick graphics libraries ($($Navi.tag))..."
            $local = Join-Path (Join-Path $env:USERPROFILE Downloads) $Navi.archive
            $version = [IO.Directory]::GetParent($Directory)
            if ($version.Name -ceq '1.0.3') {
                $earlier = Join-Path $version.Parent.FullName "Patrick\Packages\$($Navi.archive)"
                if ([IO.File]::Exists($earlier)) {
                    Assert-PlainPath $earlier
                    if ((Get-FileHash -LiteralPath $earlier).Hash -eq $Navi.sha256) { $local = $earlier }
                }
            }
            if ([IO.File]::Exists($local) -and (Get-FileHash -LiteralPath $local).Hash -eq $Navi.sha256) {
                [IO.File]::Copy($local,$part)
            } else {
                & "$env:SystemRoot\System32\curl.exe" -q -fLsS --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 300 --retry 2 -o $part $url
                if ($LASTEXITCODE) { throw "Could not fetch dependencies. Save $url to Downloads and retry." }
            }
            Assert-PatrickFile $part $Navi.sha256
            [IO.File]::Move($part,$file)
        } finally { [IO.File]::Delete($part) }
    }
    Assert-PatrickFile $file $Navi.sha256
    return $file
}

function Expand-PatrickLibraries([string]$Archive,[string]$Bin) {
    # Do not run or extract any of the upstream launchers, runtime or scripts.
    $dlls = @('dxil.dll','msvcp140.dll','D3D12/D3D12Core.dll','D3D12/d3d12SDKLayers.dll',
        'fsr/amd_fidelityfx_framegeneration_dx12.dll','fsr/amd_fidelityfx_loader_dx12.dll',
        'fsr/amd_fidelityfx_upscaler_dx12.dll','xess/libxell.dll','xess/libxess_fg.dll','xess/libxess.dll')
    $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        foreach ($dll in $dlls) {
            $pattern = '(^|/)bin/' + [regex]::Escape($dll) + '$'
            $found = @($zip.Entries | Where-Object { $_.FullName.Replace('\','/') -match $pattern })
            if ($found.Count -ne 1 -or !$found[0].Length) { throw "Unexpected DLL layout for $dll" }
            $to = Join-Path $Bin $dll
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($found[0],$to)
        }
    } finally { $zip.Dispose() }
}

function Get-PatrickPreset([string]$Bin,[ValidateSet('rdna1','stock_s','stock_x')][string]$Preset) {
    if ($Preset -eq 'rdna1') { return "$Bin\preset" }
    return "$Bin\preset\$Preset"
}

# Stage the embedded native payload at a stable per-profile path. Native
# D3D12 cache identity includes the exact path to D3D12Core.
function Install-PatrickRuntime([string]$Source,[string]$Libraries,[string]$Bin,$Build,$Navi) {
    Assert-PlainPath $Bin
    if (Test-Path -LiteralPath $Bin) { throw 'Runtime staging requires a fresh folder.' }
    Assert-PatrickFile $Libraries $Navi.sha256
    foreach ($item in (Get-PlainFiles $Source)) {
        $to = Join-Path $Bin ($item.FullName.Substring($Source.Length + 1))
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
        [IO.File]::Copy($item.FullName, $to)
    }
    Assert-PatrickFile "$Bin\PatrickRuntime.exe" $Build.exe_sha256
    Assert-PatrickFile "$Bin\PatrickAmd.exe" $Build.amd_sha256
    $meta = Get-Content -LiteralPath "$Bin\source.txt"
    if ($meta -notcontains "Patrick=$($Build.commit)" -or $meta -notcontains "Navi=$($Navi.commit)") { throw 'Build/source mismatch.' }
    if (!(Get-ChildItem -LiteralPath "$Bin\shader-replace" -Recurse -File)) { throw 'Missing compiled replacement shaders.' }
    foreach ($id in 'rdna1','stock_s','stock_x') {
        $dir = Get-PatrickPreset $Bin $id
        foreach ($name in 'settings.ini','settings.mode','user.env') {
            if (![IO.File]::Exists("$dir\$name")) { throw "Missing $id profile file $name" }
        }
    }
    Expand-PatrickLibraries $Libraries $Bin
}

function New-PatrickStartInfo([string]$Bin,[string]$GameExe,[string]$Data,[string]$Cache,[string]$Geometry,
        [ValidateSet('rdna1','stock_s','stock_x')][string]$Preset='rdna1',
        [ValidateSet('borderless','windowed')][string]$Display='borderless') {
    $dir = Get-PatrickPreset $Bin $Preset
    $console = if ($Preset -eq 'stock_x') { 'series-x' } else { 'series-s' }
    $psi = [Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = Join-Path $Bin PatrickRuntime.exe
    $psi.UseShellExecute = $false
    $psi.WorkingDirectory = Split-Path -Parent $Bin
    $psi.Arguments = 'run "' + $GameExe + '" --execute --console ' + $console + ' -- -skipToIIS'
    $vars = $psi.EnvironmentVariables
    foreach ($key in @($vars.Keys)) {
        if ($key -match '^(LARP_|DARNER_|PATRICK_|VODKA_)') { $vars.Remove($key) }
    }
    $vars['LARP_GAME_DIR'] = Split-Path -Parent $GameExe
    $vars['LARP_CACHE_DIR'] = $Cache
    $vars['LARP_DATA_DIR'] = $Data
    $vars['LARP_LOG'] = 'info'
    $vars['LARP_SHADER_REPLACE'] = Join-Path $Bin 'shader-replace'
    $vars['LARP_XESS_PATH'] = Join-Path $Bin 'xess'
    $vars['LARP_FSR_PATH'] = Join-Path $Bin 'fsr'
    $vars['LARP_DLSS_PATH'] = Join-Path $Bin 'dlss'
    $vars['LARP_DS_TRIGGERS'] = '1'
    $vars['LARP_PROMPTS'] = 'auto'
    $vars['LARP_TRAINER'] = '1'
    foreach ($line in (Get-Content -LiteralPath "$dir\user.env")) {
        if (!$line.Trim() -or $line.StartsWith('#')) { continue }
        if ($line -cnotmatch '^(LARP_[A-Z0-9_]+)=(.*)$') { throw 'Bad Patrick profile.' }
        $key,$value = $line -split '=',2
        if ($value.Length) { $vars[$key] = $value } else { $vars.Remove($key) }
    }
    if ($Geometry) { $vars['PATRICK_GEOMETRY_CSV'] = $Geometry }
    if ($vars['LARP_DISPLAY_MODE'] -ne 'borderless' -or $vars['LARP_BORDERLESS_EXACT'] -ne '1' -or
        $vars['LARP_SKIP_SHADOW_MESH'] -or $vars['LARP_SKIP_SHADOW_VS'] -or $vars['LARP_MESH_FAST_AMD'] -ne '1' -or
        $vars['LARP_PIPELINE_NO_HOLD'] -ne '0' -or $vars['LARP_PIPELINE_WAIT_MS'] -ne '0' -or
        $vars['LARP_LASTING_LIVE_WAIT_MS'] -or $vars['LARP_KEEP_WORLD_LOAD'] -ne '1' -or
        $vars['LARP_AMBIENT_SHADE'] -ne '0.5,0.6' -or $vars['LARP_QUAD_VARIANT_WAIT'] -ne '1' -or
        $vars['LARP_DEFER_CACHED_COMPUTE'] -ne '0' -or
        $vars['LARP_FRAME_RATE'] -or $vars['LARP_CARD_TIMES'] -ne '0') { throw 'Invalid Patrick profile.' }
    $vars['LARP_DISPLAY_MODE'] = $Display
    if ($Display -eq 'windowed') { $vars.Remove('LARP_BORDERLESS_EXACT') }
    return $psi
}

# Ask this build to resolve the manifest and data paths before opening the title.
function Assert-PatrickProfile([Diagnostics.ProcessStartInfo]$Info,[string]$Profile,[string]$Cache) {
    $probe = [Diagnostics.ProcessStartInfo]::new($Info.FileName,'config')
    $probe.WorkingDirectory = $Info.WorkingDirectory
    $probe.UseShellExecute = $false
    $probe.CreateNoWindow = $true
    $probe.RedirectStandardOutput = $true
    $probe.StandardOutputEncoding = [Text.Encoding]::UTF8
    $probe.EnvironmentVariables.Clear()
    foreach ($key in $Info.EnvironmentVariables.Keys) {
        $probe.EnvironmentVariables[$key] = $Info.EnvironmentVariables[$key]
    }
    $proc = [Diagnostics.Process]::Start($probe)
    try {
        $read = $proc.StandardOutput.ReadToEndAsync()
        if (!$proc.WaitForExit(30000)) {
            $proc.Kill()
            throw 'Patrick timed out checking the profile.'
        }
        $output = $read.GetAwaiter().GetResult()
        if ($proc.ExitCode -or $output.Contains('POLICY VIOLATION')) {
            throw 'Patrick could not validate its folders. Keep game files and user data outside the source checkout.'
        }
        $paths = @{}
        foreach ($line in ($output -split '\r?\n')) {
            if ($line -match '^([a-z_]+)\s*:\s*(.+)$') { $paths[$Matches[1]] = $Matches[2] }
        }
        if ($paths.title_id -ne '7952987A') {
            throw 'Choose the game folder in Patrick. Patrick needs the original MicrosoftGame.config beside the executable for profile 7952987A.'
        }
        if ($paths.profile_dir -ne $Profile -or $paths.storage_dir -ne "$Profile\storage" -or $paths.cache_dir -ne $Cache) {
            throw 'Patrick resolved an unexpected save or cache path. Launch stopped before opening the title.'
        }
    } finally { $proc.Dispose() }
}
