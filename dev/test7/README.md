# Patrick 1.0.2 Test 7

Test 7 asks how much native 1080p costs on the RX 5500 XT and whether the new mesh and rendering paths recover that cost without losing scene detail. **This is a hardware experiment.** The targets are 20 FPS driving, 30 FPS in a quiet area and at least 1,024 MiB of spare local budget throughout each capture. Prefer 2,048 MiB. Series S visual parity needs matched reference footage.

All profiles use one [pinned Windows build](build.json), 1920×1080 output, requested 1/1 internal scale, the title's own AA, no frame generation, the previous texture reduction, shadow submissions and the Combined focus workaround. That workaround suppresses certain edge effects globally. Test it again by aiming, entering focus, turning the camera and exiting focus.

## 1. Update and run NativeControl

The native startup revision requests matching render and resolve sizes on the first 1920×1080 query. Two earlier attempts exited with an access violation during initialization. The first exception appeared before the log confirmed the scale change. The crash cause remains under investigation on hardware.

If Test 7 is already preloaded, keep its caches. The revised executable uses the same profile directories and shader history. Update the branch and run NativeControl once. No full preload is required for an existing Test 7 install.

Close Patrick, the game and OBS. Keep the working 1.0.1 installation and launcher save. Each launch copies that save to an isolated test folder. Game progress there does not update your main save. Keep the original Test 5 and 6 Driving ZIPs or extracted result folders on your Desktop if available. Old shader caches are optional and separate.

From Windows PowerShell, adjust the checkout path if necessary. The default game path is Desktop\GTA VI Game Files\game_scarlett_master.exe. For another location append `-GameExe "D:\your folder\game_scarlett_master.exe"` to every Start command.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102" -ErrorAction Stop
if ((git branch --show-current) -ne 'prerelease-1.0.2') { throw 'Select the prerelease checkout first.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
$build = Get-Content .\dev\test7\build.json -Raw | ConvertFrom-Json
if ($build.commit -eq 'ed31f6b162c132532c6952c7eb41cce95a0d36ce') { throw 'This is still the original Test 7 build.' }
~~~

For an existing Test 7 installation, go straight to the NativeControl command in step 2. New installations can prepare all three profiles first.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -PreloadAll
~~~

Wait for all three profiles. If download fails, get the matching artifact ZIP from the [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51305972564) while signed in and pass its full path with `-CandidateZip`. Keep it intact for verification.

On a fresh cache, all six known reports should give **6/6 inputs and 13,504 unique requests**. Three Test 5 reports alone give 13,493. The importer checks inventory hashes and reads shader identifiers only. Missing reports still allow a local scan. Repeat preload after driving to include newly learned identifiers. A shader match can still need pipeline compilation at launch or in the world.

## If NativeControl exits during startup

Keep the preload and share the new NativeControl ZIP before retrying. If you already completed StartupCheck, skip this diagnostic. Otherwise, run this once to isolate the display changes using the same candidate and NativeControl cache.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -Trial NativeControl -StartupCheck
~~~

This requests the Test 6 FSR defaults at 1920×1080 output. The original StartupCheck log showed FSR was absent and the title used 1280×720 internally. Exit normally once the save loads. Share the StartupCheck ZIP even if it fails. No manual drive is needed. Hold the remaining profiles pending diagnosis. A successful check alone cannot identify which setting caused the failure.

## 2. Run the three drives in order

Run one command at a time. The first eight minutes record automatically, including loading. At the same checkpoint press **Ctrl+Shift+1** once and drive for five minutes. Keep the vehicle, camera, route, weather and traffic as similar as possible. Include a busy intersection and the highway. Wait for the double tone before opening OBS. Exit normally and wait for the Desktop report folder and ZIP.

**NativeControl** measures the previous Continuity path at the new resolution. Check `resolution.csv` before continuing. FirstInternal, Internal and Output should all be 1920x1080. FirstQueryPin and Matched should both be True. Stop and share the ZIP if either dimension differs, the report flags mixed sizes or a launch fails.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -Trial NativeControl
~~~

**PatrickMesh** tests ordered triangle expansion, adaptive scratch allocation and pipeline scheduling. Watch vehicles, signs, guardrails and distant objects during fast turns.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -Trial PatrickMesh
~~~

**PatrickRender** includes Patrick Mesh and adds shadow atlas handling, ambient lighting changes, compute tuning and streaming pressure controls. Check dark edges, underpasses, contact shadows and exposure when panning back across the same view.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -Trial PatrickRender
~~~

Ctrl+Shift+0 cancels the manual segment. Ctrl+Shift with 2, 3, 4, 5 or 6 marks focus, lighting, shadow, geometry or stutter respectively. Send the three ZIPs and any separate video with the profile and location. Use a separate recording session if possible.

## 3. Validate a promising result

The first drives collect GPU timings. Repeat the control and the best visually intact profile with `-Clean` for performance comparisons. Only then run a separate five-minute manual segment in a quiet area with the same camera. Substitute the winning profile below.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -Trial NativeControl -Clean
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -Trial PatrickRender -Clean
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Start.ps1 -Trial PatrickRender -Clean -Scene Quiet
~~~

Review `test7-summary.csv` even for flagged results. Check average, slowest 30 seconds, 1% low, P99 frame time, slow ten-second windows, minimum budget headroom, clipping and mesh losses. The automated threshold requires at least 29 complete ten-second windows, 270 sampled seconds, valid diagnostics and a clean capture. Inspect pacing and visuals separately. GPU timing overlap can invalidate individual costs. The optional comparison filters by build, resolution, recording mode and workload checks, so it can be empty.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Compare.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Compare.ps1 -Clean
~~~

For cleanup after testing, preview with `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test7\Clear-Caches.ps1`. Add `-Delete` and confirm only when ready to rebuild those caches.

See the [development log](../../docs/development-log.md#test-7) for the evidence, engineering choices and limitations.
