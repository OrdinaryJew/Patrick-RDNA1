$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\launcher\Test.ps1"
$work = Join-Path ([IO.Path]::GetTempPath()) ('Patrick runtime ' + [guid]::NewGuid().ToString('N'))
$backup = $env:LARP_PIPELINE_CACHE_DIR
$geom = $env:PATRICK_GEOMETRY_CSV
try {
    $save = New-PatrickFolder "$work\original"
    foreach ($child in 'saves','storage') {
        $sub = New-PatrickFolder "$save\$child\folder"
        [IO.File]::WriteAllText("$sub\data.bin","before-$child")
    }
    [IO.File]::WriteAllText("$save\settings.ini",'old')
    $bin = New-PatrickFolder "$work\bin"
    $preset = New-PatrickFolder "$bin\preset"
    [IO.File]::WriteAllText("$bin\source.txt",'Patrick')
    [IO.File]::WriteAllText("$preset\settings.ini",'new')
    [IO.File]::WriteAllText("$preset\settings.mode",'rdna1')
    @('LARP_PIPELINE_NO_HOLD=0','LARP_PIPELINE_WAIT_MS=0','LARP_KEEP_WORLD_LOAD=1','LARP_QUAD_VARIANT_WAIT=1','LARP_AMBIENT_SHADE=0.5,0.6','LARP_DEFER_CACHED_COMPUTE=0','LARP_MESH_FAST_AMD=1','LARP_DISPLAY_MODE=borderless',
        'LARP_BORDERLESS_EXACT=1','LARP_FRAME_RATE=','LARP_CARD_TIMES=0') | Set-Content -LiteralPath "$preset\user.env"
    $env:LARP_PIPELINE_CACHE_DIR = 'old'
    $env:PATRICK_GEOMETRY_CSV = 'old'
    $game = "$work\game dir\game_scarlett_master.exe"
    $paths = "$work\paths.json"
    $auto = "$work\1.0.2\UserData\Navi\data\7952987A"
    [void](New-PatrickFolder "$auto\storage")
    [IO.File]::WriteAllText("$auto\storage\slot",'default')
    $selection = Get-PatrickTestPaths $work $work $paths
    if ($selection.Profile -ne $auto) { throw 'Fresh checkout missed the Navi save.' }
    & {
        function Find-PatrickSave { throw 'Unreadable old profile' }
        $selection = Get-PatrickTestPaths $work $work $paths 3>$null
        if ($selection.Profile -or $selection.Game -ne "$work\GTA VI Game Files\game_scarlett_master.exe") {
            throw 'Unavailable default blocked folder selection.'
        }
        Write-PatrickState $paths @{Game=$game;Profile=$save}
        $selection = Get-PatrickTestPaths $work $work $paths
        if ($selection.Profile -ne $save -or $selection.Game -ne $game) { throw 'Explicit folders must take priority.' }
    }
    Write-PatrickState $paths @{Game=$game;Profile="$work\missing"}
    $selection = Get-PatrickTestPaths $work $work $paths 3>$null
    if ($selection.Profile -or $selection.Game -ne $game) { throw 'Missing explicit save triggered a substitution.' }
    foreach ($bad in '{','{}','{"Game":"game_scarlett_master.exe","Profile":42}') {
        [IO.File]::WriteAllText($paths,$bad)
        $selection = Get-PatrickTestPaths $work $work $paths 3>$null
        if ($selection.Profile -or $selection.Game -ne "$work\GTA VI Game Files\game_scarlett_master.exe") {
            throw 'Bad preferences triggered a substitution.'
        }
    }
    Write-Host 'Passed Test 1 folder selection and recovery.'
    $cache = New-PatrickFolder "$work\cache"
    foreach ($mode in 'Clean','Diagnostic') {
        $s = New-PatrickSession $work $mode $mode $save $bin
        if ([IO.File]::ReadAllText("$($s.Profile)\settings.ini") -ne 'new') { throw 'Old settings leaked.' }
        foreach ($child in 'saves','storage') {
            $file = "$child\folder\data.bin"
            [IO.File]::WriteAllText("$($s.Profile)\$file",'changed')
            if ([IO.File]::ReadAllText("$save\$file") -ne "before-$child") { throw 'Profile leaked to original.' }
        }
        $probe = if ($mode -eq 'Diagnostic') { "$($s.Report)\geometry.csv" } else { '' }
        $info = New-PatrickStartInfo $bin $game $s.Data $cache $probe
        $v = $info.EnvironmentVariables
        if ($info.Arguments -ne ('run "'+$game+'" --execute --console series-s -- -skipToIIS') -or
            $v['LARP_PIPELINE_CACHE_DIR'] -or $v['LARP_CACHE_DIR'] -ne $cache -or
            [string]$v['PATRICK_GEOMETRY_CSV'] -ne $probe -or $v['LARP_DATA_DIR'] -ne $s.Data -or
            $env:PATRICK_GEOMETRY_CSV -ne 'old' -or $env:LARP_PIPELINE_CACHE_DIR -ne 'old') { throw 'Bad launch environment.' }
        try { New-PatrickSession $work $mode $mode $save $bin; throw 'Session collision was accepted' }
        catch { if ($_.Exception.Message -notlike '*report folder already exists*') { throw } }
    }
    Write-Host 'Passed profile isolation, argument quoting and diagnostic controls.'
} finally {
    $env:LARP_PIPELINE_CACHE_DIR = $backup
    $env:PATRICK_GEOMETRY_CSV = $geom
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Force -Recurse }
}
