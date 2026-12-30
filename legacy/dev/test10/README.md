# Patrick 1.0.2 · Test 10

One profile, **Patrick Unified**, combines the Test 10 changes. All runs request native 1920×1080 from the first size query. Frame generation and upscaling stay off. Keep Patrick 1.0.1 installed with the usual save. Close the launcher, game and OBS. No older test cache or results archive is required.

## Run on Windows

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the branch and any local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Could not update the checkout.' }
.\Patrick-Test10.cmd
~~~

1. If needed, choose **G** to select the game executable. The default is Desktop\GTA VI Game Files\game_scarlett_master.exe.
2. Choose **1** once. Patrick verifies the Windows candidate and PresentMon 2.6.0 and builds shaders locally. The status row can show scanning or waiting before a percentage is available. Check any partial scan warnings. A failed preparation leaves the previous active generation selected.
3. Choose **2**. The first eight minutes record automatically from the first game present. At the usual checkpoint press **Ctrl+Shift+1** once. Drive the same route for **180 seconds**. Wait for the completion tones. **Ctrl+Shift+0** cancels only the current manual recording.
4. Mark issues with **Ctrl+Shift** and **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for a hitch. Inspect thin edges, bridges, traffic, shadows, texture arrival and focus in motion.
5. Exit normally and keep the Desktop ZIP. Check `status.txt` and `resolution.csv` for a clean exit, FirstQueryPin and Matched true, and all three sizes at 1920x1080. Send the partial ZIP if it crashes. A fresh copy of the launcher save is used for each run.
6. Optional **5** repeats the same profile without detailed GPU timing or hardware polling. **6** compares manual captures from this build in Desktop folders. Compare matching routes and measurement modes. **7** previews only Test 10 caches.

If the mirror fails, download the original Patrick-102-T10 archive from the [native build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51364568546) to Downloads. Leave the filename and ZIP intact. Retry **1**. The [manifest](build.json) records the expiration date and expected hashes.

## Evaluate the drive

- `test10-summary.csv` separates automatic and manual scoring by reporting manual results only. Compare the first three minutes of [Test 9](../../docs/development-log.md#test-9-results). A steady 60 ms corresponds to 16.67 FPS. The stricter peak target requires zero intervals over 60 ms, sufficient capture coverage and a verified native render size. MeanPresentMs measures time in the Present API. Use MeanFrameMs and PeakFrameMs for frame pacing.
- `test10-budget.csv` links 60 ms compliance to 128-face path usage, shape cache hits, split dispatches, memory pressure and queue activity. Candidate counts are submissions. An indirect cap does not report actual executed groups.
- `test10-pipeline.csv` records session-level priority demand. A check can repeat and a priority identifier may never be needed. Compare manual misses in `test10-evidence.csv` separately from startup. Shader compilation errors, shader cache misses and pipeline availability are different signals.
- The peak-windows.csv report sorts complete ten-second windows by worst frame and joins CPU submission, GPU stages, barriers and memory pressure. This provides context around a spike without isolating its exact cause.
- Use `gpu-hotspots.csv` for individual program costs, `slow-vs-fast.csv` for CPU and GPU trends and `bottleneck-windows.csv` for time alignment. CPU recording can overlap GPU execution. Missing samples are unknown.

## Optional AMD capture

Use **P** to review the driver, open [AMD's tools](https://gpuopen.com/rgp/), read the [Developer Panel manual](https://gpuopen.com/manuals/rdp_manual/) or launch an installed panel. Complete the normal benchmark first. For an independent reproduction, enable profiling for vodka.exe, start **5**, then collect one frame in traffic and one in a quiet location using the panel. Skip the manual FPS capture. Close profiling before regular runs. Hardware captures stay separate from the results ZIP. Review them before sharing.

Compare wave occupancy, register use and spills in costly compute programs, depth rejection and overdraw where available, memory stalls, queue overlap and barrier waits. A missing counter is inconclusive. Use a separate memory trace to investigate allocation lifetime and residency. Patrick does not install drivers or change developer settings automatically.
