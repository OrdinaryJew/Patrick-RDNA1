# Patrick Test 10 for RX 5500 XT 8 GB

Test 10 starts from Test 9 Indexed + Compact. The main test is whether reducing memory pressure improves real outdoor frame times while retaining the image you liked. A consistent 20 FPS requires 50 ms per frame. Hardware measurements are pending.

[Verified Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50552530912) · [Package identity](test10-artifact.json) · [Changes, source review and probe guide](docs/TEST-10-PERFORMANCE.md)

The candidate test job reported 3,396 passed, zero failures and 79 ignored. The 295-file archive passed integrity checks. The executable and all four patch digests matched the build report. All 292 shader pack files matched the pinned Test 9 package byte for byte. This verifies packaged assets, not visual parity in gameplay.

## 1. Get a separate copy and warm up once

Close the game and OBS. Keep your Test 9 folders. In Windows PowerShell with Git installed, paste the following.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test10"
if (Test-Path "$repo\.git") {
    git -C $repo switch patrick-test10
    if ($LASTEXITCODE -ne 0) { throw "Branch switch failed" }
    git -C $repo pull --ff-only origin patrick-test10
} else {
    git clone --depth 1 --single-branch --branch patrick-test10 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE -ne 0) { throw "Git update failed" }
Set-Location $repo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test10.ps1 Warmup
```

The launcher fetches the pinned package through nightly.link, verifies SHA-256 and checks the patch and executable hashes. It stages dependencies and a separate data copy from the current Test 9 runtime, falling back to Test 8 then VodkaNoMesh. It leaves previous installs available. Saves in separate copies can diverge. The default game path is the Desktop folder under `GTA VI Game Files\game_scarlett_master.exe`. If needed, append `-GameExe "D:\path\game_scarlett_master.exe"` to Warmup and Run.

Check for Indexed / Adaptive. Both mesh flags are managed by the launcher. Do not set them manually. Wait for pipeline work to finish, drive the route, and exit. Every Warmup creates another isolated folder in `%LOCALAPPDATA%\Patrick\Test10`. Use Run to reuse one.

## 2. Benchmark with OBS closed

From the same PowerShell window launch the game.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test10.ps1 Run
```

Open a second PowerShell window. When you enter gameplay, start the 600-second PresentMon capture. It collects frame times without recording video.

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-Test10"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test10.ps1 Capture
```

Use the same save, resolution, FSR and Series S settings. Keep full shadows and texture detail one level down. Leave frame generation off. Aim for one minute stationary, two laps of a four-minute outdoor drive, then another minute stationary at the starting point. Avoid pausing. Note any missing geometry, delayed textures, lighting changes or stutters. If starting from the prison sequence instead, repeat that route for both profiles.

## 3. Exit and collect before relaunching

After the capture finishes, exit the game. Even after a crash, run this in the second window.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test10.ps1 Collect
```

Review the Desktop file `Patrick-Test10-Results-*.zip` for personal paths before sharing. It contains the raw logs, profiles, settings and available reports. Capture timing is approximate. The VRAM summary separates each log so warmup does not get mixed into measured gameplay. Check the scope column and capture-validation.txt before comparing. Each Run archives the prior capture locally, so collect first.

## 4. Compare one change at a time

The recommended second run uses the same checkout and warmed cache. Use the same route and repeat Capture and Collect for each run. Each setting below applies only to that launch.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test10.ps1 Run -Tuning Control
```

| Run option | What it tests |
| --- | --- |
| No option | Adaptive memory management with Indexed + Compact |
| `-Tuning Control` | Test 9 style memory policy plus current probes and mesh initialization fix |
| `-Tuning GeometryFine` | Adaptive plus smaller geometry allocations. Check for more frequent stalls. |
| `-Tuning MeshDelta` | Adaptive plus fewer redundant mesh binding updates. Check for missing or flickering objects. |
| `-MeshMode Standard` | Turn off both indexing and compaction for a diagnostic launch if either pipeline causes problems. |

If the Test 10 executable or packaged patch hashes disagree, do not reuse that package. Keep prior caches and pull the current branch before another Warmup. The automatic package expires on January 18, 2027. After the first verified download the local cache is reused. The package contains no game data. The Windows test build workflow creates a different artifact. The Test 10 launcher selects the tested candidate automatically.
