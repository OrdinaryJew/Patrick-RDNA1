# Patrick 1.0.2 · Test 20

This build measures how much generated code reaches the GPU on the RX 5500 XT. It keeps native 1920×1080, the launcher save, full pipeline replay and the Test 19 shader catalogue. Compare Clean against **88.36 ms per frame** on the usual drive. [Test 19 results and Test 20 changes](../../docs/development-log.md#test-19-driving-results) · [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51810904023) · [Pinned files](build.json)

## Update

Close Patrick, the game, OBS and Radeon Developer Panel. Keep the same driver, Patrick 1.0.1 installation and Test 19 cache. **Option 1 removes the entire migrated Test 19 folder in Local AppData, including local run copies, runtime and packages.** Keep any local-only files you want beforehand. The Desktop ZIPs and the launcher save live outside this folder. Recover any interrupted Test 19 run with option 5 in its own menu first.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check your branch and local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test20.cmd
```

Look for **TEST 20** and **8523f2102581**. The menu uses `Desktop\GTA VI Game Files\game_scarlett_master.exe`. For another folder, use `.\dev\test20\Start.ps1 -GameExe 'FULL_PATH_TO_EXE' -Preload`. Keep the same path for subsequent commands, omitting `-Preload` for Diagnostic or replacing it with `-Clean` for Clean.

## Prepare once

Choose **1** once. Allow the automatic download. If the mirror fails, follow the download prompt and leave the unopened ZIP in Downloads.

- A complete matching Test 19 cache gets one integrity pass and a directory move. Look for **Moved the complete generation** and **Removed Test 19**. A deferred cleanup warning means Patrick could not safely remove the previous folder. Keep it in place. Resolve the warning before retrying option 1.
- If required entries are damaged, missing or incompatible, Patrick can reuse matching files and run the scan to find missing work. Scan progress counts inspected containers. Check the translated and reused totals for actual compiler activity. A partial preparation warning for unsupported variants is possible. Stop on a failed verification.
- An unchanged Test 20 inventory returns to the menu without restaging or recompiling. Playback still creates live graphics objects using the driver cache. Let it finish before entering the world. Never clear the cache between comparison drives.

## Run in order

1. **2 · Diagnostic.** Enter the world and drive to the usual checkpoint. Press **Ctrl+Shift+1** once, then drive the same route for three minutes. **Ctrl+Shift+0** cancels the manual segment. The separate eight-minute capture starts automatically with game presentation. Wait for both captures, quit normally and leave both windows open until the Desktop ZIP is ready.
2. **3 · Clean.** Repeat the checkpoint, camera and route with the same settings. Each launch starts with an isolated copy of your launcher save. This is the main performance result.
3. **4 · AMD Profile.** Leave AMD Developer Tools installed. Patrick finds the CLI and starts recording automatically. Sustained mesh activity triggers a five-minute sensor window. Use the same manual hotkey at the same checkpoint. **Keep driving past the manual end until the three low tones or the five-minute completion message.** Allow the opening recording to finish too. The RGP trace targets one frame at ordinal 6,400. The trace and PresentMon can count frames differently.

Send the three **T20 Diagnostic, Clean and AMD Profile ZIPs** from the Desktop. Mention any detour, stutter, lighting issue or missing geometry. Review the AMD ZIP for paths and the raw trace before sharing. Keep shaders, game files and saves local. Use **5** to recover a run if its report was interrupted. **8** exits.

## Is Patrick Assets working?

After a manual drive, read the console and `test20-draws.csv` in the ZIP. The menu file count only measures preparation.

| Question | Evidence |
|---|---|
| Did Patrick select local code for recorded mesh commands? | `WithGenerated` and `WithGeneratedPct` count each command once. `Paired` counts commands using both a generated compute variant and a local raster reader. |
| Did the GPU complete timed regions using those paths? | Look for **Generated commands and completed GPU spans observed** in Diagnostic or AMD Profile. Check `GpuComputeSpans` and `GpuReaderSpans` separately. Clean leaves timing off. |
| Is geometry safe to reuse? | `StableBindingPct` tracks recurring bindings. A stable address can hold changing data. Geometry replay stays off until contents, writes, lifetime and invalidation can be verified. |
| Did it make the drive faster? | Compare `test20-summary.csv` and `test20-budget.csv` across matched routes. `test20-program-comparison.csv` compares GPU times to Test 19. `test20-execution.csv` reports grouped indexing and pipeline activity. |

A timed region can include multiple commands and synchronization. Indirect commands can produce zero geometry. These counts cannot establish how many objects appeared onscreen or how much VRAM was freed. Missing or inconsistent counters get a status instead of a coverage estimate.

For the strongest performance evidence, also drive **7** and **6** with the same checkpoint and hotkey. Compare **7 vs 6** for generated layouts and readers with triangle reuse off, then **3 vs 7** for triangle reuse. A repeat Clean drive helps estimate traffic variation. If time is limited, prioritize the first three ZIPs.
