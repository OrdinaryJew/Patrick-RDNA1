# Patrick 1.0.2 · Test 1

The development branch is **prerelease-1.0.2**. This is a Windows test runner for an existing Patrick 1.0.1 installation. It does not update the launcher or publish a release.

## First run

Use normal Windows PowerShell. Install Git and run [Patrick 1.0.1](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.1) once. Confirm the intended save loads, quit the game and close Patrick. Keep the 1.0.1 installation in place. Use a separate checkout to avoid mixing older local test files into this branch.

~~~powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-102"
if (!(Test-Path "$repo\.git")) {
    git clone --single-branch --branch prerelease-1.0.2 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
    if ($LASTEXITCODE) { throw 'Clone failed' }
}
Set-Location $repo
if ((git branch --show-current) -ne 'prerelease-1.0.2') { throw 'Wrong branch' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed' }
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test1\Start.ps1 -Trial Baseline -Scene Driving -ProfileGpu
~~~

The default file is Desktop\GTA VI Game Files\game_scarlett_master.exe. If you moved it, append -GameExe with the quoted full path. The runner checks the package SHA-256 and executable, takes runtime dependencies from the existing 1.0.1 installation and uses a separate directory for each invocation. For a manual download, use the [native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50771782973) and pass -CandidateZip with the unopened ZIP path. Preserve the verified ZIP privately before the artifact expires. The original launcher is still the way to play normally.

The runner copies the current launcher title directory under %LOCALAPPDATA%\Patrick\UserData\data\7952987A and checks each copied file. The game chooses its usual slot within that copy. If necessary, select the same slot manually. Close the launcher before each test and do not advance your live save between comparisons. Each invocation starts fresh. Keep playing within one invocation to test successive missions. Never move test saves back automatically.

## Record a run

1. Allow shaders to finish. The first eight minutes of presents are captured automatically. The folder called Opening is a timer label even when you load directly into free roam.
2. Once in the world, go to a reproducible starting point. Press **Ctrl+Shift+1** and drive for five minutes. **Ctrl+Shift+0** cancels the active manual sample. Start another sample after completion or cancellation.
3. Press **Ctrl+Shift+2** when the focus image breaks, **Ctrl+Shift+3** for a lighting jump or **Ctrl+Shift+4** for a shadow fault. These markers work independently of manual segments. Avoid rapid repeated presses. Capture a matching screenshot or short clip separately if possible.
4. Quit normally. Wait for the console to print the Desktop ZIP path. Check status.txt and the duration in each scene summary. Share the ZIP privately with route, weather, camera movement, mission and marker order. Logs may contain local paths. No video is recorded automatically. Do not upload the full Runs folder, which contains save copies.

## Controlled comparisons

Use the command above with the chosen trial and scene. Reserve -ProfileGpu for diagnostic passes. Compare performance with it omitted on both sides. For a separate shader preparation run append -Preload, then repeat without it. Caches are private to a native revision and trial. Warm each trial before scoring. Keep the same camera, time of day and route. Prefer paired repeats in reversed order.

| Trial | Scene | What to compare |
|---|---|---|
| Baseline | Driving | 1664 × 936 Release settings with probes. First profile this, then repeat without GPU zones for FPS. |
| Scale | Driving | 1280 × 720 output only. Texture, draw-scale, ambient and memory switches stay with Release. Check actual image quality. |
| Mesh | Driving | Ordered index generation uses shift/mask for power-of-two primitive counts. CPU batches indexed statistics and reuses identical graphics bindings across compatible pipeline changes. Reject missing geometry, flicker or unstable vehicles. |
| Light | Camera | Turn slowly left/right and repeat with a fast pan. Dampen brightness changes during turns and discard invalid or discontinuous lighting history. Look for trails or delayed exposure. |
| Shadow | Camera | Flush before and after square depth-only mesh work, preserving all draws. Repeat the same view and check shadow boundaries. This diagnostic can be slower. |
| Focus | Aim | Compare normal aim, focus on, focus off and repeat, against Baseline on the same view. Isolate the existing aim/speed vignette and related exposure changes. Check logs for unsupported builds. |
| Depth | Aim | Test depth of field separately if Focus still glitches. Record the surrounding seconds even if it fails. |

For mission or cinematic runs use -Scene Mission or -Scene Cinematic. Scene labels annotate results and do not teleport, identify game state or select a mission. Focus and Depth are diagnostic workarounds. Neither is a confirmed repair.

## Evidence and limits

- **continuous.csv** contains PresentMon frames. Check the main swapchain, manual window completeness, average FPS, sustained lows and pacing. Do not promote menu FPS as driving results.
- **native.csv** has per-present intervals, UTC timestamps, memory samples, waits and cumulative diagnostic counters. Compare deltas over equal durations. The depth counter uses a square depth-only heuristic. A missed ambient role means the fallback did not record, with several possible reasons. Camera availability refers to that ambient path. Descriptor refusals do not identify a specific missing texture.
- **native.cpu.csv** contains cumulative CPU phase counters across threads. **native.phases.csv** with -ProfileGpu contains per-window GPU timestamps by zone and pipeline. Mesh and ambient passes have labels. Other passes may appear under shader identifiers. Queues can overlap. Do not sum them as a frame duration.
- **events.csv** records QPC and UTC. **event-windows.csv** reports counter changes and worst frame interval within two seconds either side of a marker. Markers identify correlation only. Retain raw data for short captures and review warnings if the renderer exits early.
- If automatic collection fails after exit, use Report.ps1 -Run with the timestamped run directory and -Output with a fresh directory path. The export omits title storage. Do not replay collection while PresentMon is running.

## Clean up

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test1\Clear-Caches.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test1\Clear-Caches.ps1 -Delete
~~~

The first command previews paths and sizes. The second prompts per cache. Add -IncludeLegacy to either command for recognized Test 8–16 runtime caches. Removing Packages requires the candidate and PresentMon to be retrieved again. Save the candidate ZIP first. Unmarked paths, junctions and links are excluded or refused. This does not clear global AMD caches, the 1.0.1 cache, reports or saves. Each run under %LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test1\Runs retains a private runtime and save copy, including preload runs. Review those separately before removing old runs.

## Development and release

Keep all new development on this branch. The [source patch](runtime.patch) applies after the pinned original recipe at 5806dd79. [Build.ps1](Build.ps1) uses a separate clean checkout of that revision and a fresh SourceRoot. Windows Actions supplies the toolchain. No legacy modules are restored to main. The native workflow tests and builds in parallel and only uploads a test candidate after the tests pass. GitHub Actions artifacts on a public repository may be accessible to other signed-in users. Never include user captures or game data.

For a new candidate update build.json with the successful workflow run, source commit, artifact ID, ZIP digest, EXE hash and expiry. Re-run the Windows harness. Compare repeated non-profiled driving and mission segments with visual evidence and memory headroom. Do not promote a trial solely on average FPS. The existing root Build-Patrick.ps1 still packages **1.0.1**. Promote only verified changes, update the runtime pin, version and installer identity together, and test clean installation, upgrade, shader preparation and save preservation before release.

## Prepare all Test 1 profiles

From the updated prerelease checkout with the game closed, run the following command once to queue every profile in this generation. It shows scan progress, elapsed time and a summary per profile. Existing caches are retained. Older builds require their pinned ZIP or a cached copy.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test1\Start.ps1 -PreloadAll
~~~
