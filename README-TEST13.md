# Patrick Test 13 for RX 5500 XT 8 GB

Start with Core, then compare Speed over the same route. The goal is consistent 20–30 FPS indoors, 15–20 FPS outdoors and in demanding areas, and positive local memory headroom. The build is ready for hardware testing. These targets have yet to be demonstrated.

[Candidate Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50625194570) · [Package identity](test13-artifact.json) · [Implementation and diagnostic guide](docs/TEST-13-PERFORMANCE.md)

The Windows suite reported 3,404 passed, zero failed and 79 ignored. All 292 packaged shader files matched Test 12. The executable, ZIP and seven patch hashes were checked. Confirm rendering in gameplay, especially if testing Recompute.

## 1. Get a separate copy and warm up once

Close the game and OBS. Keep your Test 12 folders. In Windows PowerShell with Git installed, paste the following.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test13"
if (Test-Path "$repo\.git") {
    git -C $repo switch patrick-test13
    if ($LASTEXITCODE -ne 0) { throw "Branch switch failed" }
    git -C $repo pull --ff-only origin patrick-test13
} else {
    git clone --depth 1 --single-branch --branch patrick-test13 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE -ne 0) { throw "Git update failed" }
Set-Location $repo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test13.ps1 Warmup
```

The launcher fetches the pinned package through nightly.link, verifies SHA-256 and checks the patch and executable hashes. It stages dependencies and a separate data copy from the current Test 12 runtime, falling back to Test 11, Test 10, Test 9, Test 8 and then VodkaNoMesh. It leaves previous installs available. Saves in separate copies can diverge. The default game path is the Desktop folder under `GTA VI Game Files\game_scarlett_master.exe`. If needed, append `-GameExe "D:\path\game_scarlett_master.exe"` to Warmup and Run.

Check for Indexed / Core. Wait for pipelines to finish, enter the world, drive the route and exit normally. Run Warmup once. Repeating it creates another isolated runtime. The next commands reuse the current cache.

## 2. Measure the default Core profile

Run in the same PowerShell window.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test13.ps1 Run
```

Start from the same save in an interior. Keep Test 12's resolution, FSR, lighting, texture detail and shadow settings. Disable frame generation and leave OBS closed. In a second PowerShell window, paste the following once gameplay has started.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test13"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test13.ps1 Capture -Route
```

Follow the schedule using elapsed time after capture starts. PresentMon collects frame intervals without recording video. The first run may fetch PresentMon before the clock starts.

| Elapsed time | Planned location |
| --- | --- |
| 0–2 minutes | Move around indoors |
| 2–4 minutes | Enter free roam and drive the same route |
| 4–6 minutes | Drive through a busy, demanding area |

The labels are assigned by elapsed time. If you cannot follow the schedule, note any transitions or pauses when sharing results. For an unscheduled 10-minute capture, omit -Route.

## 3. Collect before another launch

Once capture ends, quit the game. If the game crashes, collect the available logs anyway. From the second window run the following.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test13.ps1 Collect
```

Review the Desktop archive Patrick-Test13-Results-*.zip for personal paths before sharing. Inspect route-summary.csv for coverage and performance-windows.csv for sustained dips. Check the scope and log name in vram-summary.csv. The archive includes warmup and previous log files with launch timestamps.

## 4. Run one matched comparison

From the first window, after collecting Core, run the following and repeat Capture -Route and Collect. Use the same settings and save. Compare at least two runs before relying on small differences. Keep the same runtime for the comparison.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test13.ps1 Run -Tuning Speed
```

Each tuning option applies to that launch. Speed uses the Test 12 Speed switches with Test 13 telemetry. The others are optional.

| Tuning | Purpose |
| --- | --- |
| Core | Default. Responsive waits, bounded geometry placement, streamlined binding checks, pressure-sensitive cache cleanup and 16 slots on the target card |
| Speed | Baseline with the original pager waits, first-fit placement and Test 12 Speed settings |
| NoWake | Core with the previous retry policy. Try if new pauses occur. |
| FirstFit | Core with the original geometry placement. Try if geometry memory climbs. |
| Async | Core with asynchronous private texture uploads. Check for missing textures. |
| Fine | Core with the Test 12 residency policy including 512 KiB sparse chunks on the tight path and additional alias trials |
| Trace | Core with detailed GPU timing. Use for diagnosis when FPS drops without memory refusals. |
| Recompute | Experimental alternative indexed vertex processing on supported draws. Test last and check visual correctness. Return to Core on rendering problems. |

The launcher uses a verified local cache after the initial download. The package excludes game data. The generic Windows test build is separate from the pinned candidate. If the game exits or stalls, collect the available logs before relaunching.

The initial automatic download is scheduled to expire on 2027-01-19. Verified local packages can still be reused.
