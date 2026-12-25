# Patrick 1.0.2 · Test 19

Measure a three-minute manual drive at native 1920×1080. Clean is the performance benchmark. Diagnostic and AMD Profile explain where the time goes. The [development log](../../docs/development-log.md#test-18-driving-results) has the Test 18 reference measurements and the reasons for each change.

## Update in Windows PowerShell

Keep the working Patrick 1.0.1 installation, launcher save and Test 18 cache. Close Patrick, the game, OBS and Radeon Developer Panel before starting. Leave the current AMD driver in place for the comparison.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check your local branch and changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test19.cmd
```

Look for **TEST 19** and **9a21601ea512**. The [build manifest](build.json) pins the Windows archive, executable and AMD helper. The default game path is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. For a different location use `.\dev\test19\Start.ps1 -GameExe 'FULL_PATH_TO_EXE' -Preload`. Keep the same path on each run. Omit `-Preload` for Diagnostic or replace it with `-Clean` for Clean.

## Run in order

1. **Choose 1 once.** Allow the automatic download and verification. If the mirror fails, follow the GitHub download prompt and leave the ZIP unopened in Downloads. The launcher searches Patrick-owned caches before compilation. A new translator can change many shader keys. The first scan and first in-game pipeline replay may still take time. A complete verified cache returns to the menu. Unsupported variants can produce a skips warning. Stop on a failed verification and retain the error text.
2. **Choose 2 for Diagnostic.** Let startup replay finish, enter the world and drive to the usual checkpoint. Press **Ctrl+Shift+1** once. Drive the usual route for three minutes with consistent traffic, weather and camera where possible. **Ctrl+Shift+0** cancels a manual recording. A separate eight-minute recording starts at the first game present. Let both finish and quit normally.
3. Wait for the **Desktop ZIP** and the menu. **Choose 3 for Clean** and repeat the route and hotkey. Leave the game settings and cache alone between runs. Each drive gets a fresh copy of the launcher save. Close the game before starting another drive.
4. **Choose 4 for AMD Profile.** Leave the installed AMD Developer Tools in place. Patrick finds RadeonDeveloperPanelCLI.exe and starts its own helpers. Play normally. Five successive frames with at least 500 indexed mesh draws each trigger the five-minute window, starting at the first qualifying frame. Press **Ctrl+Shift+1** at the same checkpoint. Wait for the manual drive, the five-minute message and the opening recording to finish, then exit. Leave the terminals open through report packaging.

Send the **T19 Diagnostic, Clean and AMD Profile ZIPs** from the Desktop. Include any detour, heavy traffic, visual change, loading delay or stutter. The AMD ZIP can be large. Review it for local paths and the raw trace before sharing. Keep generated shaders, game files and saves local.

## How to interpret the capture

- The recorder buffers continuous PresentMon and AMD ADLX data. It shifts the five-minute selection later if the first uncancelled drive starts over two minutes after the trigger. If detection fails, the first manual start anchors the window. Early exit, missing data and gaps over 2.5 seconds are reported. Check `Complete` and `ManualCovered` for the correct adapter in `amd-profile-window.csv`. Raw streams are kept when available.
- The [AMD CLI](https://gpuopen.com/manuals/rdp_manual/radeon_developer_panel_cli/) records a separate GPU snapshot targeting **frame 6,400**. Look for `Patrick T19 - AMD Profile.rgp` in the ZIP. PresentMon and the driver can count frames differently. The estimated timing in the CSV cannot prove the actual trace location. Only the helpers Patrick launched are stopped when the game exits.
- `test19-summary.csv` and `test19-budget.csv` contain the manual result. Check `test19-execution.csv` for grouped indexing, pipeline readiness and asset reads. `test19-program-comparison.csv` compares profiled drives with the matching Test 18 capture mode. The Test 18 Diagnostic route was different. Positive timing deltas mean slower. Compiler counts describe generated code, not dynamic work saved.
- For visible problems mark **Ctrl+Shift** plus **2** for focus, **3** for lighting, **4** for shadows, **5** for geometry or **6** for stutter. Menu **5** recovers surviving files from an interrupted run. Recovered archives are incomplete. **6** and **7** are optional comparisons, unnecessary for the first pass. **8** exits.

## Cache and fallback

Option 1 checks the active inventory and native content, looks for compatible Test 19 entries and the pinned Test 18 cache, and retries recoverable preparation failures once. The launcher uses the game input inventory, driver fingerprint and runtime revision. Across translator versions it accepts shaders and layouts only for known destination keys. Compatible pipeline history can migrate before the first scan. Immutable entries use same-volume hard links where supported. Old names are removed only for verified replacements. Unmatched files stay in place. Switching back to Test 18 may require repair.

New observations can change the next explicit preparation. Local priority IDs alone do not force a rescan. Keep the same prepared cache throughout the three drives. If grouped indexing causes a reproducible visual regression, run one separate Diagnostic from PowerShell with `$env:PATRICK_GROUP19='0'` before starting the menu. Remove the override afterwards with `Remove-Item Env:PATRICK_GROUP19` and label the comparison. The renderer also falls back automatically when a batch cannot use grouped indexing.
