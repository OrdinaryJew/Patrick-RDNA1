# Patrick 1.0.2 Test 35

Test 35 trades some visual accuracy for less GPU work at native 1920 × 1080. It measures the two changes independently within one drive. [Test 34 results](../../docs/development-log.md#test-34-driving-results) · [Implementation](../../docs/development-log.md#test-35-implementation) · [Build identity](build.json)

**Experimental build.** Check for flicker, stale lighting, ghosting, broken reflections and missing shadows. If the image breaks, exit normally and use **4** for full effects. Do not clear the shader cache to correct a visual change.

## Start

Keep the installed Patrick 1.0.1 launcher, game files, save and SharedCache. Close older menus, the game and OBS. Run in PowerShell.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test35.cmd
```

1. Choose **1** once to check the shared cache and prepare missing or changed entries. The existing formats, pipeline history and recorded-shader receipt carry over. Changes to game files, driver or inventory can require work. Keep the console output if repair fails.
2. Choose **2** for a diagnostic. Load the usual save and drive to the checkpoint. Press **Ctrl+Shift+1** once. Drive normally for three minutes without pausing, entering menus or changing cameras. **Ctrl+Shift+0** cancels the manual capture. The automatic eight-minute startup capture is separate.
3. Wait for the three low tones at the end of the five-minute diagnostic window. Exit the game normally. Leave both windows open until the Desktop ZIP is ready and the menu returns.
4. Choose **2** again for a fresh game launch. Repeat the route and timing from the same save, direction and camera. The prior archive loads at launch. A second segment in the same process cannot test this handoff. No preparation or object hotkey is needed between drives.
5. Send both diagnostic ZIPs and note any visual problems with approximate times after the hotkey. Leave the geometry archive on the PC. Option **5** recovers an interrupted run. Option **6** exits.

## What changes during the drive

Each 30 seconds contains three ten-second modes. Their order changes across the six blocks. The recorded mode depends on the runtime detecting the demanding scene. Diagnostic mode uses full effects outside the manual interval.

| Mode | GPU work | What to watch |
|---|---|---|
| Reference | Full update rate and normal shadows | Baseline image and pacing |
| Compute | Selected effects may retain the previous image between refreshes | Trails, flicker and lighting changes while turning |
| Combined | Compute changes plus fewer selected depth-only mesh draws | Shadow loss, popping or missing depth |

The same local layouts and geometry support remain available in all three modes. The old direct vertex trial is disabled throughout. This reference is an internal Test 35 control. It does not reproduce every Test 34 setting.

## Read the results

- `test35-speed.csv` reports frame-weighted means, actual held dispatches, omitted shadow draws, eligible comparison blocks and wins. A positive `MedianSavedMs` means lower frame time than Reference within those blocks. Missing comparisons are inconclusive. A whole-drive FPS average mixes all three modes.
- `test35-speed-windows.csv` and `test35-speed-blocks.csv` show transitions, fallback and exclusions. Driving through different traffic can still change the result.
- `test35-asset-proof.csv` separates an archive check from an exact prior match. A positive `MatchedDepthDraws` confirms the GPU drew stored geometry matching the live result into a separate depth target. This still requires live mesh processing. It earns no credit for reducing gameplay work.

If one mode wins consistently, use **3** for a continuous Combined drive and **4** for a full-effects control. Repeat the same three-minute hotkey and route, wait for the two rising tones, exit and send both clean ZIPs. These runs omit diagnostic GPU profiling. Use them to confirm performance before drawing conclusions about a release.
