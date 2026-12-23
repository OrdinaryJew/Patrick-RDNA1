# Patrick 1.0.2 Test 6

The target is **20 rendered FPS while driving**. Test 5 Combined averaged 14.37 FPS on the reference drive. Every Test 6 profile keeps its focus workaround, shadow submissions, memory settings, 1920×1080 output, 1280×720 FSR input and disabled frame generation. All three run the same [Windows build](build.json) with different options.

## 1. Prepare all three profiles

Close Patrick, the game and OBS. Keep 1.0.1 installed and leave the original Test 5 driving ZIPs or extracted report folders on your Desktop. The runner makes a fresh copy of the launcher's save for each start. The original save stays in Patrick. Test 6 has its own cache for each profile. Deleting Test 5 caches is optional.

In Windows PowerShell, run the following from the prerelease checkout. If necessary, add `-GameExe "D:\your folder\game_scarlett_master.exe"` to each Start command.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
if ((git branch --show-current) -ne 'prerelease-1.0.2') { throw 'Select the prerelease checkout first.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test6\Start.ps1 -PreloadAll
~~~

The runner verifies the download against the manifest. If the automatic download fails, download the matching ZIP from the Actions link in the error. Put the intact ZIP in Downloads under the original name and retry.

Check for **3/3 inputs and 13,493 unique requests** on a fresh preload with all three Test 5 reports. The importer checks the exact shader request lists by SHA-256, deduplicates them and reads only identifiers. A missing archive reduces coverage. With no reports, the regular scan still runs and later scans can use learned Test 6 requests. A progress message appears every ten seconds. Wait for all three profiles to finish.

The coverage line reports requested variants whose containers were found, unseen requests and optional depth translations. Matching a container does not establish driver pipeline readiness. The world can still require additional preparation when it loads.

## 2. Drive the same route three times

Run **one command at a time**. At the usual checkpoint, press **Ctrl+Shift+1** once, then drive for five minutes. Use the same vehicle, direction and camera when possible. Include the busy intersection and highway. Wait for the double tone before opening OBS. Exit normally and wait for the completed Desktop ZIP before starting the next profile.

### Continuity

Use this Test 5 Combined control to establish frame pacing, mesh defects and shader wait time with the new instrumentation.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test6\Start.ps1 -Trial Continuity
~~~

### Geometry

Check vehicles, signs, building edges, shadows and disappearing objects during turns. This profile requests eligible mesh pipelines at bind time. If a requested pipeline is actively compiling, it can poll once per frame for up to 200 microseconds before checking for the exact completed pipeline.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test6\Start.ps1 -Trial Geometry
~~~

### Performance

This adds scalar vertex validation and three targeted compute optimizations to Geometry. Watch for changes in lighting, mesh edges and frame pacing. After the timed drive, aim, activate focus and release it several times while turning. Mark any corruption.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test6\Start.ps1 -Trial Performance
~~~

## 3. Review results

PresentMon automatically captures the first eight minutes from first present, including loading. A manual segment can overlap this window. Use the manual segments for the driving comparison.

| Ctrl+Shift and top-row key | Action |
|---|---|
| 1 | Start a five-minute capture |
| 0 | Cancel the current manual capture |
| 2 | Mark focus activation |
| 3 | Mark lighting change |
| 4 | Mark shadow problem |
| 5 | Mark missing or stretched geometry |
| 6 | Mark hitch |

Share the three Desktop ZIPs and note any unusual route, collision, focus issue or background recording. Keep the extracted report folders for local comparison.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test6\Compare.ps1
~~~

The comparison filters incomplete or flagged captures. Review status.txt, shader-summary.csv, workload-summary.csv and gpu-summary.csv when a drive is missing. A missed mesh draw can lower GPU cost and bias a result. Check the mesh counters even if FPS improved.

For a warm repeat, leave caches intact. Use `-Clean` on both the control and the best candidate, then on Compare, to measure without detailed GPU timing. This switch preserves caches. Use `-Scene Quiet` on Start and Compare for separate stationary runs. For a visual regression use `-Scene Aim`, mark focus activation and wait five seconds before exiting. Aim traces stay out of the driving results.

## Cache maintenance

To preview only Test 6 caches, use the following command. Add `-Delete` to review deletion prompts after testing. Keep the ZIPs.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test6\Clear-Caches.ps1
~~~
