# Patrick 1.0.2 Test 5

The target is **20 rendered FPS while driving** at 1920×1080 output. The renderer still uses 1280×720 input with FSR and frame generation off. Test 4 Fusion averaged 13.88 FPS in one profiled five-minute drive. Test 5 needs hardware measurements.

## Before starting

Keep the installed 1.0.1 runtime and your existing launcher save. Close Patrick, the game and OBS. The runner copies your launcher save into a fresh folder for every run. Playing a test does not advance the original save.

Keep both original Test 4 driving ZIPs on the Desktop with their original names. The preloader recognizes the Replay and Fusion shader request lists by SHA-256. It reads identifiers directly from the archives. No game files or driver blobs are copied between profiles. Without the ZIPs the scanner still runs and learns from subsequent launches.

Use normal Windows PowerShell. Adjust the checkout path if necessary. If your game folder differs, add -GameExe with its quoted executable path to each Start command.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
if ((git branch --show-current) -ne 'prerelease-1.0.2') { throw 'Select the prerelease checkout first.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test5\Start.ps1 -PreloadAll
~~~

Wait for all three scans. The first run downloads the [pinned runtime](build.json). For a failed download, use the matching ZIP from the Actions run in the error with -CandidateZip. Keep the ZIP intact. Each scan displays progress, elapsed time and time since the last message. With both Test 4 lists and no later history, expect **2/2 inputs and 14,201 unique requests**. This counts requested variants including attempts that may have failed. A partial scan can still leave unsupported stages, failed translations or driver work for startup.

## Three drives in order

Run one command at a time. Use the same checkpoint, vehicle, route and camera when possible. Wait until you can drive, press **Ctrl+Shift+1** once and drive for five minutes. Wait for the double tone. Exit normally and wait for the finished Desktop ZIP before the next command.

### 1. Foundation

Use Fusion's rendering settings with the new probes and preloader.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test5\Start.ps1 -Trial Foundation
~~~

### 2. Compute

Test the balanced rematerialization profile on the five heaviest measured compute shaders. Four also gain selective arithmetic reuse. Watch for lighting, reflections or shadows changing during turns.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test5\Start.ps1 -Trial Compute
~~~

### 3. Combined

Add shared vertex checks, a whole-quad fallback for missing mesh variants and a focus experiment. This profile also suppresses recognized vignette and dark-edge passes throughout gameplay. Check for a change in the ordinary image as well as the focus overlay.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test5\Start.ps1 -Trial Combined
~~~

## Check focus after the timed drive

In Foundation and Combined, aim in the same location. Toggle focus several times. Press Ctrl+Shift+2 at activation. Look at the top and bottom of the screen for yellow or white blocks. Check that the ability still works and returns to normal. Open OBS only after the timed drive. For persistent corruption, repeat Combined with -Scene Aim, mark each activation and wait at least five seconds before exiting. This adds binding traces and stays separate from performance scoring.

| Ctrl+Shift plus top-row digit | Action |
|---|---|
| 1 | Start a five-minute segment |
| 0 | Cancel a manual segment |
| 2 | Mark focus |
| 3 | Mark a lighting jump |
| 4 | Mark a shadow problem |
| 5 | Mark missing or stretched geometry |
| 6 | Mark a hitch |

The automatic eight-minute window starts at first present and may overlap manual captures. The recorder warns if 5 or 6 is unavailable.

## Review

Send the three results ZIPs, route differences and any visual observations. Keep the unzipped Desktop result folders for local comparison.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test5\Compare.ps1
~~~

MsAbove50 estimates how many milliseconds each average frame still needs to save to meet 20 FPS. Results flagged for review stay out of the comparison. Check status.txt, workload-summary.csv, shader-summary.csv and gpu-summary.csv. The default runs include GPU timing overhead. Confirm a promising result by repeating Foundation and the winner with -Clean on both starts and on Compare. To check shader persistence, repeat a profile without clearing its cache. The report compares startup misses and driver creations against the previous valid startup on that build and profile. Run -PreloadAll again to include newly learned variants.

Preview Test 5 cache cleanup with the command below. Add -Delete for per-directory confirmation. Keep Packages to retain downloads.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test5\Clear-Caches.ps1
~~~
