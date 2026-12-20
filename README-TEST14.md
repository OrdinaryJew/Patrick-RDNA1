# Patrick Test 14 for the RX 5500 XT 8 GB

Start with **Reserve**. Compare **Async** under the same conditions. These builds need real gameplay validation on the target GPU. The targets are 20 average and 25 peak indoors, 20 average in free roam and at least 512 MiB of local headroom throughout measured gameplay.

[Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50634623527) · [Package identity](test14-artifact.json) · [Design, probes and repository review](docs/TEST-14-MEMORY.md)

The Windows candidate reported 3,408 tests passed, zero failed and 79 ignored. All 292 packaged shader files match Test 13. The automatic download uses a GitHub Actions artifact scheduled to expire January 19, 2027. Keep the verified local package after installation.

**Already warmed up?** [Follow the route](#2-use-the-same-route) and [choose one command](#3-run-one-profile-at-a-time). Automatic runs need one PowerShell window. Leave it open until the ZIP is ready.

## Already using Test 14?

Close the game, collect any outstanding captures, then run the following in PowerShell. The executable and shader pack are unchanged. Skip Warmup if Test 14 is already staged.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
git switch patrick-test14
if ($LASTEXITCODE) { throw 'Branch switch failed' }
git pull --ff-only origin patrick-test14
if ($LASTEXITCODE) { throw 'Update failed' }
```

Continue with step 2.

## 1. Install and warm up once

Close the game and OBS. Leave Test 13 installed. In Windows PowerShell with Git installed, run the following.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
if (Test-Path "$repo\.git") {
    git -C $repo switch patrick-test14
    if ($LASTEXITCODE) { throw "Branch switch failed" }
    git -C $repo pull --ff-only origin patrick-test14
} else {
    git clone --depth 1 --single-branch --branch patrick-test14 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE) { throw "Git update failed" }
Set-Location $repo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Warmup
```

Warmup downloads and checks the pinned build through nightly.link. Dependencies and data come from your current Test 13 copy, with fallback through Tests 12–8 and VodkaNoMesh. Keep the existing FSR mode and texture detail one level down. The default game executable is GTA VI Game Files\game_scarlett_master.exe on your Desktop. Append -GameExe "D:\path\game_scarlett_master.exe" to Warmup and Run for a custom path. Let pipeline preparation finish, enter the world, walk and drive for about five minutes, then exit normally. Repeating Warmup creates a fresh runtime. Saves in separate runtimes can diverge.

## 2. Use the same route

Close other `vodka.exe` instances. Keep the same save, vehicle, route, weather and camera where possible. Keep the previous FSR mode and texture detail one level down. Turn off frame generation, OBS and the AMD performance overlay. Leave Series S and full shadows at launcher defaults. Keep graphics settings fixed across profiles, including when Relief requests its own resolution.

Allow loading to finish, then follow this approximate route. **No timer, hotkeys, second window or in-game monitoring required.**

| Phase | Approximate time | Activity |
|---|---:|---|
| Indoor | 2 min | Walk around the same interior and rotate the camera. |
| Outdoor | 2 min | Walk through a populated area. |
| Driving | 3 min | Drive through the city at normal speed. |
| Stress | 2 min | Drive quickly through a demanding area. |
| Recovery | 1 min | Stop moving and let the game settle. |

Aim for about ten minutes of play per run. For Trace, about five minutes covering the same demanding areas is enough. Automatic capture has no preset time limit. Allow roughly 90–120 minutes for all eight including loading and saving. If time is limited, prioritize the first four.

## 3. Run one profile at a time

If you reopened PowerShell, return to the repository first.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
```

Copy **one** command. The launcher verifies PresentMon and waits for its trace session before starting the game. Play normally, quit and wait for the Desktop ZIP path. Rename the ZIP using the suggested name before continuing. Plain `Run` selects Reserve.

### 1. Reserve

Default candidate with earlier memory pressure response, smaller blocks and Fine geometry. Check texture detail. Save as `Reserve.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Reserve
```

### 2. Async

Control using Test 13’s asynchronous upload policy with Test 14 telemetry. Save as `Async.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Async
```

### 3. AsyncFine

Async plus Fine geometry and alias packing. Check geometry pop-in. Save as `AsyncFine.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning AsyncFine
```

### 4. Tight

Reserve with a 1,024 MiB category scaling input. Watch for missing or late textures. Save as `Tight.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Tight
```

### 5. Ring12

Smaller concurrent mesh ring. Watch for stutters while driving. Save as `Ring12.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Ring12
```

### 6. Shared

Tests up to 128 MiB of small uploads in system RAM. Watch for transfer stalls. Save as `Shared.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Shared
```

### 7. Relief

Requests 1664 × 936 for this run. Check sharpness and the actual resolution. Save as `Relief.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Relief
```

### 8. Trace

GPU pass timing adds overhead. Use for diagnosis and keep separate from FPS rankings. Save as `Trace.zip`.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Trace
```

## 4. Save and check results

The launcher saves `Patrick-Test14-Results-*.zip` on the Desktop. Keep each ZIP intact. For repeats, add a suffix such as `Reserve-2.zip`. Share the ZIPs for analysis along with any crashes, missing surfaces, pop-in or unusual pauses you noticed. No video is recorded.

| File in the ZIP | What to check |
|---|---|
| `active-profile.txt` | Confirms tuning if you forgot to rename a ZIP. |
| `capture-clock.txt`, `capture-validation.txt`, `presentmon-stderr.txt` | Startup, exit, missing frames and recorder diagnostics. |
| `Patrick-Test14-PresentMon.csv` | Raw application presents including menus and loading. |
| `frame-summary.csv`, `per-second.csv` | Frame times and present counts for the busiest swap chain. |
| `performance-windows.csv`, `vram-probes.csv` | Ten-second performance windows and available memory samples. Timing alignment is approximate. |

A partial run may only contain diagnostics. Automatic capture leaves scenes unlabeled. Use the timeline to investigate stalls. The overall average includes menus and loading. Confirm scene-specific targets with labeled runs if needed. Check for crashes and visual regressions alongside FPS. Missing memory samples cannot establish that the 512 MiB goal was met.

### If a run fails

- **PresentMon fails to start.** Check the error, close any other game instances and retry the same command from an administrator PowerShell window.
- **Game crashes.** Leave PowerShell open to let it finish saving. Keep even a short capture and note where it crashed.
- **No ZIP after the launcher finishes.** Once the game and recorder have exited, run the following in the repository **before another launch or warmup**. This packages available files and cannot recreate missing frames.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Collect
```

[Windows setup check with a mock launcher](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50684109462) · [Windows staging and analysis checks with synthetic frames](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50684243521). These checks do not measure gameplay on the RX 5500 XT.

## Optional manual scene scoring only

For labeled scenes, launch with Run -ManualCapture and follow the manual procedure below. Skip this section for automatic runs.

### Start PresentMon once per game launch

Open a second Windows PowerShell window after loading into gameplay.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Capture -Marked
```

Wait for Ready. Leave that window open and return to the game. Use the number row above the letters. Each segment lasts 120 seconds and starts immediately on the keypress.

| Shortcut | Start when |
|---|---|
| Ctrl+Shift+1 | Inside the loaded interior |
| Ctrl+Shift+2 | Outdoors and ready for your free-roam drive |
| Ctrl+Shift+3 | In the demanding area |
| Ctrl+Shift+0 | Cancel the active sample if interrupted, then start that scene again |

One beep means the sample started. Two higher tones mark completion. A low tone means cancellation or an unavailable selection. Console messages also show status. Wait for completion before leaving each scene. Travel and menus between samples stay in the raw CSV and are excluded from scores. Each scene can finish once per run. You can skip a scene. The capture ends on game exit or after 30 minutes. Leave the recorder open until it finishes. For a shorter test add -Seconds 60 to the capture command.

The recorder registers only the four shortcuts during the capture and uses Windows performance counter ticks to match them to PresentMon 2.6. The ZIP includes continuous.csv and markers.csv. Empty or partial captures retain diagnostics. If a shortcut conflicts with another app, close it and retry. The separate -Scene Indoor, -Scene FreeRoam and -Scene Demanding commands remain available as a fallback on a fresh launch. The older -Route schedule only guesses the locations by elapsed time.

### Collect before the next launch

After the captures finish, exit the game and run the following, even after a crash.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Collect
```

The Desktop Patrick-Test14-Results-*.zip contains the raw logs and per-scene results. Look in all-scenes.csv for the manually labeled summary. Upload the ZIP for analysis. If a capture failed, send the archive with the raw logs. A new launch archives the previous scene folders in the runtime.

For an optional local comparison, give the control ZIP first. Replace these two filenames with your actual captures.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Compare-Patrick-Test14.ps1 -Baseline "C:\path\Async.zip" -Candidate "C:\path\Reserve.zip"
```

The comparison warns on greater than 5% lower average FPS or greater than 10% higher P95 frame time. It requires one complete matched capture per scene and leaves the memory verdict blank when either run has less than 90% telemetry coverage. Repeat the route before attributing small differences to the build.
