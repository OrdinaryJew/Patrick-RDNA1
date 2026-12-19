# Patrick Test 9 | RX 5500 XT 8 GB

**Goal** — sustain real frames at or below 50 ms through the transition to the outdoor route. No generated frames count toward the target. Hardware results are pending. [Changes, sources and Test 8 baseline](docs/TEST-9-PERFORMANCE.md).

[Verified Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50523091121) — 3,391 test passes, 79 ignored, zero failures in the test job. Automatic setup pins that build. The subsequent patch filename change keeps its bytes identical. New CI runs do not silently change the benchmark binary.

## Set up a separate checkout

Close Patrick before staging. Use Windows PowerShell with Git installed. Keep the existing Test 8 runtime, settings and game files. The scripts automatically fetch a verified build and PresentMon. No manual compilation or ZIP handling is needed.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test9"
if (Test-Path "$repo\.git") {
    git -C $repo pull --ff-only origin patrick-test9
} else {
    git clone --single-branch --branch patrick-test9 --depth 1 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE -ne 0) { throw "Git update failed" }
Set-Location $repo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test9.ps1 Warmup
```

Warmup creates a new runtime under `%LOCALAPPDATA%\Patrick\Test9`. It uses the staged Test 8 dependencies and data if present, otherwise the installed VodkaNoMesh baseline. It copies data into a separate folder. Progress made there may stay separate. The default executable is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. Add `-GameExe "D:\path\game_scarlett_master.exe"` on each launch if needed.

Let shader and pipeline work finish, enter the world and drive the intended route once. Expect a first-launch translation rebuild. Exit the game. Use Run for all further launches of this copy. Warmup creates a fresh folder each time.

## Benchmark a warm launch

In the same window run

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test9.ps1 Run
```

Open a second PowerShell window and start the capture at the same point in gameplay each time.

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-Test9"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test9.ps1 Capture
```

Keep Series S, FSR, full shadows, texture detail one level down, the same resolution and the same save as Test 8. Leave frame generation off. Avoid menus during capture. Reproduce the prison-to-robbery transition and outdoor drive where possible. If using a later save, log two stationary minutes followed by eight on the same outdoor route and report it as a separate comparison. Keep the game running until the 600-second capture finishes. Then exit the game.

## Collect even after a crash

In that second window run

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test9.ps1 Collect
```

The Desktop ZIP named `Patrick-Test9-Results-*.zip` includes logs, settings and build information. With a valid PresentMon capture, `frame-summary.csv` reports the dominant swap chain by minute and across the capture. The last minute may be partial. `Within50msPercent` measures consistency. `gpu-samples.csv` keeps separate timestamped memory and timing samples per log. Blank cells indicate unavailable measurements. Inspect personal paths before sharing. Collect before launching again.

## Optional second run

Only after collecting the standard run, use `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test9.ps1 Warmup -MeshMode Indexed` for a separate copy with Legacy's ordered indexed unpack. Repeat Run, Capture and Collect. The saved mode persists for that copy. Check geometry and compare mesh raster cost. To return to the standard profile, stage a new Warmup without the switch. Test 8 remains available through its own Run command.

## Package and build

[Download metadata](test9-artifact.json) identifies the exact CI commit, archive digest, runtime digest and retention deadline. The downloader checks the cache, Downloads and then the public nightly.link mirror of the GitHub Actions archive, verifying the pinned SHA-256 before extraction. PresentMon 2.6.0 x64 comes from its official GitHub release. Keep the cached ZIP after artifact expiry. A fresh CI build must be verified and pinned before automatic setup can use it.

The default local `Build-Patrick-Test9.ps1` runs all selected tests and a release build. CI uses parallel test and release jobs, 16 release codegen units and LTO off, as for Test 8. The candidate workflow requires passing tests and shader verification before uploading. The general Windows workflow builds a different package.
