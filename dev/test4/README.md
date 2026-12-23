# Patrick 1.0.2 · Test 4

Run **Replay**, then **Fusion**. Two five-minute drives provide the first comparison. Both use the same Test 4 binary, 1920×1080 output with FSR, full shadow mesh draws, frame generation off and a fresh private copy of the installed Patrick 1.0.1 save. The analyzer checks for 1280×720 input at that output. Your launcher save stays separate. Each profile has its own persistent cache.

| Trial | What changes |
|---|---|
| Replay | Test 3 Anchor rendering settings with Test 4 safety checks, preload and counters |
| Fusion | Adds spare-slot reuse, adaptive indirect splitting, guarded compute and graphics binding reuse, specialized mesh indexing, same-frame ambient recovery and depth boundary handling |

## Start here

Close the game, Patrick and OBS. Use normal Windows PowerShell. If the checkout is elsewhere, use that folder. If the game is elsewhere, add -GameExe and its quoted full path to each Start command.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
if ((git branch --show-current) -ne 'prerelease-1.0.2') { throw 'Select the prerelease checkout first.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test4\Start.ps1 -PreloadAll
~~~

Wait for both scans to finish. The first run downloads and checks the [pinned build](build.json). If the download service fails, download the matching ZIP from the Actions run shown in the error and pass -CandidateZip with the ZIP path. Keep it zipped. There is no need to clean older caches, replace the released EXE or build locally.

During preparation the console shows the trial, files scanned, discovered programs, counts when available, elapsed time and seconds since output. The denominator becomes known after discovery. The console also prints a heartbeat every ten seconds during long waits. An idle driver may produce no output for a while. Failed scans stop the queue. To retry just one use -Trial Fusion -Preload or -Trial Replay -Preload.

### Drive 1

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test4\Start.ps1 -Trial Replay -Scene Driving
~~~

Let the world settle at the usual checkpoint. Press **Ctrl+Shift+1** and drive the same five-minute route. Keep the vehicle, camera and weather as similar as possible. Wait for the double tone. If convenient, turn around the same building, inspect shadows and try Jason's focus ability after the tone. Record any visible problem using the keys below. Exit normally and wait for the completed Desktop ZIP.

### Drive 2

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test4\Start.ps1 -Trial Fusion -Scene Driving
~~~

Repeat the same procedure. Send both ZIPs, identify visible differences and mention any change in route. Keep the extracted Desktop folders for local comparisons.

| Ctrl+Shift plus top-row number | Action |
|---|---|
| 1 | Start a five-minute segment |
| 0 | Cancel the current manual segment |
| 2 | Mark focus activation |
| 3 | Mark a lighting jump |
| 4 | Mark a shadow issue |
| 5 | Mark missing, stretched or flickering geometry |
| 6 | Mark a hitch |

The first eight minutes from first present are automatic and may include loading. The manual segment may overlap them. Defect markers remain available until exit. If 5 or 6 is occupied the recorder warns and keeps keys 0 through 4.

## Results for Test 5

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test4\Compare.ps1
~~~

The default pair records GPU timestamps and individual pipeline labels. TimedFPS includes that overhead. Compare only matching timing modes, builds and scenes. If timing is incomplete, check status.txt first. Use -CoarseGpu on both starts only if labels overflow. Use -Clean on both starts and on Compare for an optional check without GPU timestamps. Clean retains native counters. Avoid recording with OBS during either timed drive. The reports sample whether it is open. Opening it afterward is fine.

- **shader-summary.csv** separates preparation, shader cache hits and misses, driver blob reuse, startup queue counts and repeated variant requests. The driver can still create device objects at launch. A queued pipeline does not imply a missing shader. Unsupported hardware mesh checks are reported separately on RDNA1.
- **shader-misses.csv** contains requested container hashes and variant codes when the runtime encounters misses. Codes 0 through 3 mean base, quad mask, unpromoted base and unpromoted quad respectively. The next preload retries recorded variants for matching containers. The history is capped at 200,000 unique hash and variant pairs. An extra preload and launch of the same profile is useful only if misses persist. A first drive on another profile cannot establish recurrence.
- **workload-summary.csv**, **workload-windows.csv** and **cpu-phases.csv** cover batching, changes to graphics root arguments, barriers, descriptor range errors, memory, CPU load and frame times. Layout counts describe queued items. They cannot establish actual GPU triangle counts. Descriptor requests past the host limit warrant inspection alongside footage.
- **gpu-summary.csv**, **mesh-pipelines.csv** and **compute-pipelines.csv** separate mesh preparation, compute, indexing, raster and other shader costs. Avoid summing overlapping work across queues. Use status.txt to check timestamp coverage, dropped draws and missing data.
- **event-windows.csv** and **marker-pipelines.csv** correlate marked defects with nearby activity. For a persistent glitch, repeat the affected profile with -Scene Aim, Camera, Mixed or Mission to enable the heavier binding trace. Mark the issue and leave at least five seconds before exiting. Capture a short video separately with the same camera. Binding traces stay out of the driving comparison.

## Preload for other tests

Use -PreloadAll on the Start.ps1 entry point of Test 1, 2, 3 or 4. It queues that generation's trials sequentially. Test 3's separate diagnostic build uses -ProfileGpu -PreloadAll. Older tests require their matching archives or a cached copy. Tests 4 and 5 support native variant learning. Preparing every historical test can consume significant disk space.

Preview Test 4 cache locations, including stamped directories from retired builds, with the following command. Keep your Replay and Fusion results ZIPs on the Desktop for Test 5. Decline Packages to retain the downloaded runtime. Adding -Delete prompts for confirmation and also removes the selected cache's learned history.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test4\Clear-Caches.ps1
~~~
