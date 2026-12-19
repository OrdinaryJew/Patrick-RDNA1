# Patrick Test 8 — quick start

Test 8 is the single canonical development build on branch `patrick-test8`, based on the newer Vodka Legacy `vodka-dev` / upstream Vodka 0.8.0 integration candidate. The separate LumeGX reference branch was reviewed but deliberately not merged because it is a different runtime lineage and test profile. It is built separately from the installed runtime and only replaces the runtime after the complete unit-test, release-build and shader-pack verification gates pass.

## 1. Pull Test 8

From PowerShell:

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-RDNA1"
git fetch origin
git switch patrick-test8
git pull --ff-only origin patrick-test8
```

## 2. Build and install

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Build-Patrick-Test8Runtime.ps1"
```

The first build downloads the pinned Legacy and upstream source, reconstructs the candidate, prepares FidelityFX, runs the Rust test suites for `larp`, `larp-game`, `larp-gpu`, `larp-shader` and `larp-hle`, builds release, verifies the replacement shader pack and installs with a pre-install backup. It does **not** launch the game or edit `settings.ini`.

If any source check, test, build or shader verification fails, installation does not proceed. If installation itself fails, the previous runtime and metadata are restored.

## 3. Verify the installed runtime

```powershell
$Runtime = "$env:LOCALAPPDATA\Patrick\Runtimes\VodkaNoMesh"
Get-Item "$Runtime\vodka.exe" | Select-Object FullName, Length, LastWriteTime
Get-FileHash "$Runtime\vodka.exe" -Algorithm SHA256
Get-Content "$Runtime\test8-runtime-build.txt"
```

## 4. Run the primary 10-minute benchmark

Start the game using the Test 8 diagnostic profile:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-Test8.ps1"
```

After the game loads, open a second PowerShell window and run:

```powershell
$PresentMon = "$env:USERPROFILE\Downloads\PresentMon-2.6.0-x64.exe"
$Output = "$env:USERPROFILE\Desktop\Patrick-Test8-PresentMon.csv"
& $PresentMon --process_name vodka.exe --output_file $Output --timed 600
```

For the 600-second capture:
- First 2 minutes: remain in the same location with minimal movement.
- Next 8 minutes: repeat the same route/save/location used in Test 6 as closely as possible.
- Keep Series S, FSR, full shadows, the Test 6 texture-detail setting (one level down), resolution and other graphics settings unchanged.
- Do not change settings or open the F10 menu during capture.
- Record a video at the same scene/camera/lighting as Test 6 where possible. Include a beach/terrain pass, an indoor bright-window scene, water/reflections, night lighting and close texture detail if practical.

The runner records `LARP_HAIR_TILE_SHADOWS=on` for the selected visual fix; texture mip bias is left unchanged from Test 6. The primary run deliberately leaves `LARP_GPU_TIMING` unset: GPU timestamp collection can add synchronization overhead and contaminate the performance comparison. The default runner enables supported low-overhead host, card-memory and hitch diagnostics. A separate optional diagnostic pass can use `-GpuTiming` after the primary benchmark if deeper GPU phase timings are needed; do not compare its FPS directly with the primary run.

## 5. Collect results

After PresentMon finishes and the game exits:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Collect-Patrick-Test8Results.ps1"
```

Upload the generated `Patrick-Test8-Results-*.zip` and the matching gameplay video.

## 6. Restore the previous runtime if needed

The build script records a backup path in `test8-runtime-build.txt`. Do not delete that backup. If Test 8 fails to launch or causes a regression, report the issue first; the Test 6 runtime can be restored from the recorded backup without rebuilding.

## Important

- Test 6 is the baseline. Test 7 is a negative result, not the baseline.
- The Test 8 source is a development candidate, not a stable release.
- No gameplay performance or RDNA1 visual fix is claimed until it is verified on the RX 5500 XT.
- Do not enable shader skips, global capability overrides, forced texture mip reductions, or other quality-reducing workarounds.
