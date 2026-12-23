[CmdletBinding()]
param(
    [ValidateSet('Baseline','Scale','Mesh','Light','Shadow','Focus','Depth','Control','Reference','Throughput','Room','Atlas','Trace','FullHD','Anchor','Batch','Steady','Cascade','Inspect','Surface')]
    [string]$Trial = 'Baseline',
    [string]$GameExe = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'GTA VI Game Files\game_scarlett_master.exe'),
    [ValidateSet('Driving','Mission','Cinematic','Aim','Camera','Mixed')][string]$Scene = 'Driving',
    [switch]$ProfileGpu,
    [switch]$CoarseGpu,
    [switch]$Preload,
    [string]$CandidateZip
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Storage.ps1"
$Trial = @("Baseline","Scale","Mesh","Light","Shadow","Focus","Depth",'Control','Reference','Throughput','Room','Atlas','Trace','FullHD','Anchor','Batch','Steady','Cascade','Inspect','Surface') | Where-Object { $_ -eq $Trial }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
$generation = if ($Trial -in 'Anchor','Batch','Steady','Cascade','Inspect','Surface') { 3 } elseif ($Trial -in 'Control','Reference','Throughput','Room','Atlas','Trace','FullHD') { 2 } else { 1 }
if ($CoarseGpu -and (!$ProfileGpu -or $generation -ne 3)) { throw 'Use -CoarseGpu with Test 3 -ProfileGpu.' }
$diagnostic = $generation -eq 3 -and $ProfileGpu
$manifest = if ($diagnostic) { 'profile.json' } else { 'build.json' }
$pin = Get-Content "$repo\dev\test$generation\$manifest" -Raw | ConvertFrom-Json
if ($generation -eq 3 -and $diagnostic -ne ($pin.kind -eq 'Profile')) { throw 'Wrong Test 3 build type.' }
if ($diagnostic) { Write-Host 'Instrumented GPU capture. Excluded from clean FPS comparisons.' }
if ($generation -eq 3 -and $pin.generation -ne 3) { throw 'Wrong generation for Test 3.' }
$patrick = Join-Path $env:LOCALAPPDATA 'Patrick'
$installed = Join-Path $patrick 'Runtimes\Patrick-1.0.1-5806dd79'
$home102 = Join-Path $patrick "Prerelease-1.0.2\Test$generation"
if (!(Test-Path -LiteralPath $GameExe -PathType Leaf)) { throw "Select your game with -GameExe. Missing $GameExe" }
$GameExe = (Get-Item -LiteralPath $GameExe).FullName
if (Get-Process vodka,Patrick -ErrorAction SilentlyContinue) { throw 'Close Patrick and the game before copying your save.' }
$stamp = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + [guid]::NewGuid().ToString('N').Substring(0,6)
$run = Join-Path $home102 "Runs\$stamp"
$runtime = Join-Path $run 'Runtime'
$data = Join-Path $run 'UserData'
$session = Join-Path $run 'Capture'
$output = Join-Path ([Environment]::GetFolderPath('Desktop')) "Patrick 1.0.2 T$generation - $Trial - $Scene - $stamp"
$lock = [Threading.Mutex]::new($false,'Local\Patrick102Test1')
try {
    try { $taken = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $taken = $true }
    if (!$taken) { throw 'Another Patrick operation is active.' }
    Assert-PlainPath $run
    $packages = New-TestCache 'Packages' -Generation $generation
    $cache = New-TestCache "$($pin.commit.Substring(0,12))-$Trial" -Generation $generation
    Copy-TestSave (Join-Path $patrick 'UserData') $data
    & "$PSScriptRoot\Stage.ps1" -Runtime $runtime -Installed $installed -Packages $packages -Pin $pin -CandidateZip $CandidateZip
    $launch = @{
        RuntimeRoot=$runtime; GameExe=$GameExe; ReleaseUserDataRoot=$data; Trial=$Trial
        TestCache=$cache; ProfileGpu=$ProfileGpu; DisplayMode='borderless'; Tuning='Release'
    }
    if ($CoarseGpu) { $launch.CoarseGpu = $true }
    $global:LASTEXITCODE = 0
    if ($Preload) {
        & "$repo\Run-Patrick-Test16.ps1" @launch -PrepareShaders
        Write-Host 'Shaders prepared. Run the same trial without -Preload to measure.'
        return
    }
    $pm = & "$repo\Get-Patrick-Test16.ps1" -Package PresentMon -PackageDirectory $packages
    $global:LASTEXITCODE = 0
    $note = @("Generation=$generation","Tuning=$Trial","Trial=$Trial","Scene=$Scene","ProfileGpu=$ProfileGpu","Native=$($pin.commit)","LauncherSave=isolated-copy")
    if ($generation -eq 3) {
        $note += @('ReportVersion=2',"CoarseGpu=$CoarseGpu","RuntimeHash=$($pin.exe_sha256)")
    }
    $note | Set-Content "$runtime\active-profile.txt"
    $arguments = @('-NoProfile','-ExecutionPolicy','Bypass','-File',('"' + $repo + '\Mark-Patrick-Test16.ps1"'),
        '-Session',('"' + $session + '"'),'-PresentMon',('"' + $pm + '"'),'-Seconds','300','-Prearm','-EventKeys')
    if ($generation -ge 2) { $arguments += '-SampleRam' }
    if ($generation -eq 3) { $arguments += '-MeshKeys' }
    if ($Trial -in 'Inspect','Surface') { $arguments += '-MarkBindings' }
    $worker = Start-Process powershell.exe -ArgumentList $arguments -PassThru
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        while (!(Test-Path "$session\capture-ready.txt") -and !$worker.HasExited -and $timer.Elapsed.TotalSeconds -lt 25) {
            Start-Sleep -Milliseconds 100
        }
        if ($worker.HasExited -or !(Test-Path "$session\capture-ready.txt")) { throw 'PresentMon failed to arm. Check hotkey availability and permissions.' }
        & "$repo\Run-Patrick-Test16.ps1" @launch
    } finally {
        Get-Process vodka -ErrorAction SilentlyContinue | Where-Object Path -eq "$runtime\vodka.exe" | Wait-Process -ErrorAction SilentlyContinue
        if (!$worker.HasExited -and (Test-Path $session)) { Set-Content "$session\capture-stop.txt" 'Stop' }
        if ($worker.WaitForExit(20000)) {
            if ($worker.ExitCode) { Write-Warning 'Recorder failed. Treat this run as incomplete.' }
            & "$PSScriptRoot\Report.ps1" -Run $run -Output $output
        } else { Write-Warning "Recorder still active. Run Report.ps1 -Run '$run' -Output '$output' after it exits." }
        $worker.Dispose()
    }
} finally {
    if ($taken) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
