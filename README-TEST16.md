# Patrick Test 16 — final experimental release-candidate set

Do not treat a passing Windows build as proof of hardware performance. The candidate is ready to test only once test16-artifact.json is pinned to the successful candidate artifact. Keep Test 15 and Test 14 installed.

## Goal

At 1664 x 936 output (Test 14 Relief), retain the original draw distance, internal scaler and one-level texture setting, with lighting enabled. Aim for >= 21 FPS gameplay and >= 15 FPS demanding 30-second windows, zero over-budget samples and at least 512 MiB local budget headroom. No video is recorded; no local save or game files are included in result archives.

## Profiles

| Profile | Resolution | Changes |
|---|---|---|
| Release | 1664x936 | Test 15 packed lighting/depth mesh path + soft pool, early reserve/retirement and bounded 768 MiB shared upload experiment |
| Reserve | 1664x936 | Release without shared uploads |
| Spill | 1664x936 | Shared uploads without Test 16 early reserve or soft pool |
| Control | 1664x936 | Test 14 Relief-style control policy on the same source build; packed ambient history is still present |
| Performance | 1280x720 | Test 15 StockLight-like optional fallback |
| Trace | 1664x936 | Release settings with extra card timing diagnostics |

All 936p profiles leave original shadow/reflection/volumetric settings unchanged. Resource pressure can still invoke upstream adaptive behavior; check for missing textures, objects, pop-in and lighting regressions.

## Install and use a local save

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test16"
if (!(Test-Path "$repo\.git")) { git clone --depth 1 --branch patrick-test16 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo }
else { git -C $repo pull --ff-only origin patrick-test16 }
if ($LASTEXITCODE) { throw 'Git setup failed' }
Set-Location $repo
.\Play-Test16.cmd
```

Warmup stages a new isolated runtime, preferring the latest Test 15 data and saves, then older runtimes. If the desired save is in a different installed runtime, use `Test16.ps1 Warmup -BaselineRuntime "C:\path\to\runtime"`. Original runtime data is not modified. Verify your selected save in the newly staged copy. If you have a candidate ZIP, keep it zipped in Downloads or use Warmup -Zip with its full path; SHA-256 is checked. GitHub-authenticated download is supported when nightly.link is unavailable.

## Benchmark from the local save

After warmup, run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test16.ps1 Run -Tuning Release -SaveBenchmark
```

A second console starts PresentMon automatically for the staged process. Load the same local save and navigate to the desired test location. Press Ctrl+Shift+1 for Indoor, Ctrl+Shift+2 for FreeRoam, Ctrl+Shift+3 for Demanding, Ctrl+Shift+0 to cancel the current segment. Each segment lasts 120 seconds, beginning at the hotkey; the helper emits tones. No scoring of loading/menu time before the hotkey. Use the same save/location/route for each profile, with OBS off. Exit normally; the launcher collects the raw PresentMon CSV, marker boundaries, per-scene summaries, and current-run telemetry into a Desktop ZIP. If the helper is still running when the main launcher exits, wait for its console to close then use Collect. A partial or missing segment is not a pass. For unrestricted session capture omit -SaveBenchmark.

Test Control, Release, Reserve and Spill first. Trace is diagnostic only; Performance is optional. Use -Seconds to adjust the per-scene duration (30–600), keeping it consistent. Save differences between runs can affect results; reload the same local save before each benchmark.

**Release gate:** inspect complete matched segments, confirm lighting and textures, and complete at least one 20–30 minute soak. Do not publish as stable until hardware testing passes.
