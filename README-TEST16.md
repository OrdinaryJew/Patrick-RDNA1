# Patrick Test 16 — second release — final validation candidate (final 1.0.1 runtime)

Do not treat a passing Windows build as proof of hardware performance. final 1.0.1 runtime is ready to test only after test16-artifact.json pins the successful new candidate. Keep all previous runtimes and ZIPs. Source may be integrated into main as pre-release 1.0.1; do not publish or tag a stable release until the release gate passes.

## Goal

At 1664 x 936 output (Test 14 Relief), retain the original draw distance, internal scaler and one-level texture setting, with lighting enabled. Aim for >= 21 FPS gameplay and >= 15 FPS demanding 30-second windows, zero over-budget samples and at least 512 MiB local budget headroom. No video is recorded; no local save or game files are included in result archives.

## Profiles

| Profile | Resolution | Changes |
|---|---|---|
| Release | 1664x936 | final 1.0.1 runtime: 1024 MiB predicted headroom goal, bounded to budget/6; earlier retirement and slower recovery, same shared-upload cap and graphics as tested Release |
| Reference | 1664x936 | Exact prior Test 16 Release memory-policy switches (768 MiB predicted headroom goal, original hysteresis) |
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

Warmup stages a new isolated runtime, preferring the current Test 16 data and saves, then Test 15 and older runtimes. If the desired save is in a different installed runtime, use `Test16.ps1 Warmup -BaselineRuntime "C:\path\to\runtime"`. Original runtime data is not modified. Verify your selected save in the newly staged copy. If you have a candidate ZIP, keep it zipped in Downloads or use Warmup -Zip with its full path; SHA-256 is checked. GitHub-authenticated download is supported when nightly.link is unavailable.

## Opening benchmark and optional manual segments

After pulling final 1.0.1 runtime, download the new pinned candidate ZIP into Downloads (do not extract). Stage the new executable and warm it once even if initial 1.0.1 candidate already exists:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test16.ps1 Warmup
```

The prior Test 16 runtime is preferred as the data baseline and is preserved. Close the warmup after shaders finish, then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Test16.ps1 Run -Tuning Release -SaveBenchmark
```

PresentMon arms before the runtime launches. The first 480 seconds from the first game present are automatically scored as Opening, including the normal opening sequence. Play through the same opening scenes as previous tests; no hotkey is required. The eight-minute window includes any menus/loading pauses after the first present.

- Ctrl+Shift+1 starts a five-minute manual sample (Manual01, Manual02, etc.). Repeat after the previous sample finishes. The helper beeps at the start and end.
- Ctrl+Shift+0 cancels only the active manual sample. The opening benchmark is unaffected. Cancelled sample numbers are not reused.
- Manual samples can overlap the opening benchmark; they are independently scored. For a clean separate scene, wait until the first eight minutes have elapsed and navigate to the scene of interest.
- To benchmark a local save, load it and use the same manual shortcut. Such a run's Opening segment is not comparable to an opening-sequence run; tell us which run and which manual scene number you tested.

Exit normally; the launcher collects raw PresentMon data, segment boundaries, per-scene FPS and memory telemetry into one Desktop ZIP. If the helper has not closed, wait, then use Collect. Partial samples are not complete scores. For final validation test Release first, then Reference on a matched route if memory or frame pacing regresses. Control, Reserve and Spill are diagnostic profiles. Trace is diagnostic only; Performance is optional. Run automatically enables this capture mode, and -SaveBenchmark remains an alias for compatibility. Use -ManualCapture to disable automatic collection. Keep OBS off; match the opening route and manual routes across profiles. The default manual duration is 300 seconds; -Seconds changes only that duration, not Opening.

**Release gate:** inspect complete matched segments, compare GPU-heavy FPS and worst sustained 30-second FPS, verify 512 MiB minimum headroom and zero over-budget ticks (or explicitly document an experimental-release exception), confirm lighting/textures, and complete a 20–30 minute soak. Do not publish as stable until hardware testing passes. See [final 1.0.1 runtime review](docs/development-log.md).
