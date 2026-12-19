# Patrick Test 8 — RX 5500 XT build and benchmark

**Active branch:** `patrick-test8`  
**Target:** AMD Radeon RX 5500 XT 8 GB (RDNA1)  
**Comparison baseline:** Test 6  
**Status:** development candidate; hardware validation still required

Test 8 combines the pinned Vodka Legacy 0.8.0 candidate with the selected rendering-correctness patch and the Test 8 reliability repair. It is intended to improve stability, reduce avoidable memory pressure and address visual defects without globally lowering image quality. It does not guarantee 20 FPS; that target must be evaluated using repeatable PresentMon captures on the RX 5500 XT.

## 1. Update the branch

Open PowerShell:

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-RDNA1"
git fetch origin
git switch patrick-test8
git pull --ff-only origin patrick-test8
git status --short --branch
```

The last command should show `patrick-test8`. Do not switch to or merge `patrick-lighting-fix`; that branch remains separate.

## 2. Build-only validation first

Do not install or launch Test 8 yet. First run the dedicated verified build-only script:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Build-Patrick-Test8-Verified.ps1"
```

This script:
- reconstructs the candidate from the pinned Legacy and upstream commits;
- checks every prepared source file against the generated source ledger before patching, refusing to patch a reused or modified candidate;
- checks and applies the visual-quality and Test 8 reliability patches;
- includes the exact FidelityFX-library scanner exception, without weakening the rest of the vendor-policy test;
- fetches and hash-verifies the pinned FidelityFX SDK, clears any inherited `LARP_FFX_DIR` override during Cargo, and runs the Rust suites for `larp`, `larp-game`, `larp-gpu`, `larp-shader` and `larp-hle`;
- builds the release executable and verifies the shader replacement pack.

It writes `test8-build-only-result.txt` under the source root. It never installs a runtime, edits game settings or launches GTA VI. If any source hash, patch check, test, build or shader verification fails, it stops.

The [Patrick Test 8 candidate workflow](.github/workflows/patrick-test8-candidate.yml) runs this same build-only path on Windows for pushes to this branch. Do not run the older `Build-Patrick-Test8Runtime.ps1` installer until the verified build-only path has passed and we have reviewed its report.

## 3. Verify the build-only result

```powershell
$Source = "$env:USERPROFILE\Documents\GitHub\Patrick-Vodka-Test8"
Get-Content "$Source\test8-build-only-result.txt"
Get-FileHash "$Source\vodka-candidate-test8\target\release\vodka.exe" -Algorithm SHA256
```

Keep the candidate source ledger, result report, executable and shader pack together. A successful compile and test run is not proof of RX 5500 XT gameplay compatibility. Installation and gameplay validation are deliberately separate steps.

## 4. Run the primary 10-minute test

Use the same game executable and save/location as Test 6:

```powershell
$Game = "$env:USERPROFILE\Desktop\GTA VI Game Files\game_scarlett_master.exe"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-Test8.ps1" -GameExe $Game
```

The default profile is:
- Series S title profile;
- full shadows (`ShadowMode=0`);
- automatic stream and card-memory budgets;
- Test 6 settings retained, including texture detail one level down;
- `LARP_HAIR_TILE_SHADOWS=on`;
- `LARP_PS_KEEP_WATERFALL=1` for the RDNA1 pixel-shader path;
- no GPU timestamp timing in the primary run.

The waterfall option preserves bounded pixel-shader resource-index behavior on the RDNA1 path. It is a translation workaround, not a visual-quality preset. Its value is part of the shader-cache fingerprint. If you later compare it off, use a separate run and a separate shader cache.

**Cache protocol:** make one first launch to let changed shaders and pipelines compile, record any startup errors/hitches, then exit cleanly. Relaunch the same build for the 600-second PresentMon comparison so the primary capture reflects warm-cache gameplay. Do not delete the existing Test 6 cache.

## 5. Capture PresentMon

After the game reaches the world, open a **second PowerShell window** and run:

```powershell
$PresentMon = "$env:USERPROFILE\Downloads\PresentMon-2.6.0-x64.exe"
$Output = "$env:USERPROFILE\Desktop\Patrick-Test8-PresentMon.csv"
& $PresentMon --process_name vodka.exe --output_file $Output --timed 600
```

For the 600-second capture:
- first 2 minutes: stay in one location with minimal movement;
- next 8 minutes: repeat the same Test 6 route/save as closely as possible;
- do not open the F10 menu or change settings during capture;
- record a gameplay video covering the same route and scenes.

Include beach/terrain, water/reflections, bright indoor windows, night lighting, hair and close texture detail where practical. Keep the camera and route repeatable.

The primary run leaves `LARP_GPU_TIMING` off because GPU timestamp instrumentation can add synchronization overhead. Use `-GpuTiming` only for a separate diagnostic pass, not the headline FPS comparison.

## 6. Collect the logs and benchmark

After PresentMon finishes and the game exits:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Collect-Patrick-Test8Results.ps1" -PresentMonCsv "$env:USERPROFILE\Desktop\Patrick-Test8-PresentMon.csv"
```

To include the gameplay video, add `-GameplayVideo "FULL_PATH_TO_VIDEO.mp4"`. The collector creates a timestamped results folder and ZIP on your Desktop containing runtime logs, build/source manifests, settings and PresentMon CSV.

The collector currently records CSV header, bytes and row count; independently verify that the capture spans the full 600 seconds before treating it as a valid comparison. Upload the ZIP and matching gameplay video here.

## 7. What we will evaluate

Do not judge the run by average FPS alone. We will compare:
- median, P95 and P99 frame time and hitch frequency;
- whether the game sustains roughly 20 FPS through the full route, not just in a quiet scene;
- dedicated and shared GPU memory, budget pressure and residency events;
- terrain, water/reflections, fog, indoor lighting, hair shadows, geometry and texture detail;
- cold-cache startup separately from warm-cache steady-state performance.

No RT, shader-skip, forced system-memory, global capability override or blanket texture-quality reduction is enabled. If the test misses 20 FPS, we will use the frame-time and memory logs to identify the limiting stage before changing quality settings.

## 8. Restore the previous runtime

If Test 8 fails to launch or causes a regression, use the backup path recorded in `test8-runtime-build.txt`. Do not delete that backup until the test is complete.

**Important:** a successful Rust test/build/install is not proof of RX 5500 XT gameplay compatibility. The visual fixes and 20 FPS target remain unverified until we review your real hardware logs and video.
