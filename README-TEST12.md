# Patrick Test 12 for RX 5500 XT 8 GB

**Development build for hardware testing.** Start with Combined and compare Control. The release targets are 20–30 FPS indoors, 15–20 FPS in free roam and demanding areas, and positive local VRAM headroom. These targets still require measurement.

[Windows build and tests](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50614013185) · [Package identity](test12-artifact.json) · [Implementation and probe guide](docs/TEST-12-PERFORMANCE.md)

Windows reported 3,401 tests passed, zero failures and 79 ignored. The executable and patch hashes were checked. All 292 packaged shader files matched Test 11. Check visuals during gameplay because memory placement and synchronization changed.

## 1. Get a separate copy and warm up once

Close the game and OBS. Keep your Test 11 folders. In Windows PowerShell with Git installed, paste the following.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test12"
if (Test-Path "$repo\.git") {
    git -C $repo switch patrick-test12
    if ($LASTEXITCODE -ne 0) { throw "Branch switch failed" }
    git -C $repo pull --ff-only origin patrick-test12
} else {
    git clone --depth 1 --single-branch --branch patrick-test12 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE -ne 0) { throw "Git update failed" }
Set-Location $repo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test12.ps1 Warmup
```

The launcher fetches the pinned package through nightly.link, verifies SHA-256 and checks the patch and executable hashes. It stages dependencies and a separate data copy from the current Test 11 runtime, falling back to Test 10, Test 9, Test 8 and then VodkaNoMesh. It leaves previous installs available. Saves in separate copies can diverge. The default game path is the Desktop folder under `GTA VI Game Files\game_scarlett_master.exe`. If needed, append `-GameExe "D:\path\game_scarlett_master.exe"` to Warmup and Run.

Check for Indexed / Combined. Wait for pipelines to finish, enter the world, drive the route and exit normally. Run Warmup once. Repeating it creates another isolated runtime. The next commands reuse the current cache.

## 2. Measure the default Combined profile

Run in the same PowerShell window.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test12.ps1 Run
```

Start from the same save in an interior. Keep Test 11's resolution, FSR, lighting, texture detail and shadow settings. Disable frame generation and leave OBS closed. In a second PowerShell window, paste the following once gameplay has started.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test12"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test12.ps1 Capture -Route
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
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test12.ps1 Collect
```

Review the Desktop archive Patrick-Test12-Results-*.zip for personal paths before sharing. Inspect route-summary.csv for coverage and performance-windows.csv for sustained dips. Check the scope and log name in vram-summary.csv. The archive includes warmup and previous log files with launch timestamps.

## 4. Compare only what you need

For a baseline, use the following in the first window and repeat Capture and Collect. Each profile applies only to the current launch. Do not run Warmup again between profiles.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test12.ps1 Run -Tuning Control
```

| Tuning | Purpose |
| --- | --- |
| Combined | Default. Memory changes, smaller scratch, binding reuse, scoped barriers and reduced GPU instrumentation |
| Control | Test 11 Balanced settings with new probes and detailed card timings |
| Memory | Memory changes and smaller scratch with Test 11 synchronization and timings |
| Speed | Test 11 memory policy with new binding, barrier and timing settings |
| Wide | Combined with the previous 16-slot scratch pool on this adapter |
| Trace | Combined with detailed GPU timing restored |
| Async | Combined with the runtime's experimental private texture upload optimization |

Compare Control to Memory to isolate the memory group. Compare Combined to Wide to isolate the scratch ring. Compare Trace to Combined to estimate timing overhead. If Combined has rendering errors, try Memory and report when and where the issue occurred. The original Test 11 runtime remains separate.

The automatic download is pinned to the verified candidate. The generic Windows test build is a different artifact. The package excludes game data.

The initial download is scheduled to expire on 2027-01-19. The verified local package cache can still be reused.
