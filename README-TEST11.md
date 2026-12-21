# Patrick Test 11 for RX 5500 XT 8 GB

Start with Balanced. It retains Test 10 GeometryFine rendering and changes how VRAM is allocated and reclaimed. The main measures are fewer samples over budget, more headroom, and unchanged image quality. Keep an eye on 95th percentile frame time as well.

[Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50604626601) · [Package identity](test11-artifact.json) · [Changes, sources and probe guide](docs/TEST-11-PERFORMANCE.md)

The Windows candidate job reported 3,398 passing tests, zero failures and 79 ignored. The executable and patch hashes were checked. All 292 packaged shader files matched Test 10 byte for byte. Gameplay results on the RX 5500 XT are pending.

## 1. Get a separate copy and warm up once

Close the game and OBS. Keep your Test 10 folders. In Windows PowerShell with Git installed, paste the following.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test11"
if (Test-Path "$repo\.git") {
    git -C $repo switch patrick-test11
    if ($LASTEXITCODE -ne 0) { throw "Branch switch failed" }
    git -C $repo pull --ff-only origin patrick-test11
} else {
    git clone --depth 1 --single-branch --branch patrick-test11 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE -ne 0) { throw "Git update failed" }
Set-Location $repo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test11.ps1 Warmup
```

The launcher fetches the pinned package through nightly.link, verifies SHA-256 and checks the patch and executable hashes. It stages dependencies and a separate data copy from the current Test 10 runtime, falling back to Test 9, Test 8 and then VodkaNoMesh. It leaves previous installs available. Saves in separate copies can diverge. The default game path is the Desktop folder under `GTA VI Game Files\game_scarlett_master.exe`. If needed, append `-GameExe "D:\path\game_scarlett_master.exe"` to Warmup and Run.

Check for Indexed / Balanced. Both mesh flags are managed by the launcher. Do not set them manually. Wait for pipeline work to finish, drive the route, and exit. Every Warmup creates another isolated folder in `%LOCALAPPDATA%\Patrick\Test11`. Use Run to reuse one.

## 2. Benchmark with OBS closed

From the same PowerShell window launch the game.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test11.ps1 Run
```

Open a second PowerShell window. When you enter gameplay, start the 600-second PresentMon capture. It collects frame times without recording video.

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-Test11"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test11.ps1 Capture
```

Use the same save, resolution, FSR and Series S settings. Keep your GeometryFine settings, including full shadows and the existing texture detail. Leave frame generation off. Aim for one minute stationary, two laps of a four-minute outdoor drive, then another minute stationary at the starting point. Avoid pausing. Note any missing geometry, delayed textures, lighting changes or stutters. If starting from the prison sequence instead, repeat that route for both profiles.

## 3. Exit and collect before relaunching

After the capture finishes, exit the game. Even after a crash, run this in the second window.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test11.ps1 Collect
```

Review the Desktop file `Patrick-Test11-Results-*.zip` for personal paths before sharing. It contains the raw logs, profiles, settings and available reports. Capture timing is approximate. The VRAM summary separates each log so warmup does not get mixed into measured gameplay. Check the scope column and capture-validation.txt before comparing. Each Run archives the prior capture locally, so collect first.

## 4. Compare with GeometryFine

Keep the same staged runtime. After collection, run the following and repeat Capture and Collect from the second window. Use the same route. Control uses the Test 10 GeometryFine memory settings with the new telemetry.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test11.ps1 Run -Tuning Control
```

Only try the diagnostic runs when needed. Each option applies to the current launch.

| Run option | Purpose |
| --- | --- |
| Balanced (default) | Adaptive headroom, early idle cleanup, small copy reuse, alias packing and 16 MiB texture blocks |
| Control | Previous adaptive policy, standard cleanup, previous allocation order, original packing and 32 MiB texture blocks |
| -Tuning NoPack | Balanced with the original alias layout if rendering changes or loading fails |
| -Tuning Blocks32 | Balanced with 32 MiB texture blocks if texture streaming stutters |
| -Tuning NoReuse | Balanced with original small copy routing if objects flicker or frame times regress |

If launch fails, collect logs before trying another profile. If a hash check fails, keep the old install and get the current branch. The separate Windows test build workflow produces a different artifact. The launcher selects the verified candidate and caches it locally. The package excludes game files.

The automatic download is scheduled to expire on 2027-01-19. The verified local cache can still be reused.
