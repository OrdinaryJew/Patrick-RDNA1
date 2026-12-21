# Test 15 on the RX 5500 XT 8 GB

**Start with Fit.** The goal is at least 512 MiB of local headroom throughout sampled play and smoother driving. Test 15 is experimental. Start with a single normal run to see whether the image and frame rate justify testing other profiles.

[Technical notes and Test 14 evidence](docs/TEST-15-MEMORY.md) · [Package record](test15-artifact.json) · [Windows candidate build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50694826750)

The Windows build verified 292 shader files, including 210 DXIL containers. The selected Rust suites passed with zero failures and 79 ignored tests. Hardware results are pending. The candidate is pinned to its original SHA-256. The installer checks the persistent release URL first, then nightly.link, then the authenticated GitHub API if GitHub CLI is available. The original [GitHub Actions candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50694826750#artifacts) is available to signed-in GitHub users until January 19, 2027. Keep the local package cache. If automated release publication is blocked or nightly.link returns HTTP 500, use the manual download below.

## First launch

Close any running copy of the game. Keep Test 14 installed. Use Windows PowerShell with Git installed. For the standard Desktop game location, run this block once.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test15"
if (Test-Path "$repo\.git") {
    git -C $repo switch patrick-test15
    if ($LASTEXITCODE) { throw 'Could not select Test 15' }
    git -C $repo pull --ff-only origin patrick-test15
} else {
    git clone --depth 1 --single-branch --branch patrick-test15 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE) { throw 'Git setup failed' }
Set-Location $repo
.\Play-Test15.cmd
```

On first use the shortcut calls Warmup. The installer verifies the candidate and copies the prior runtime dependencies and data into a new Test 15 folder. Test 14 is preferred, with fallback through Tests 13 to 8 and VodkaNoMesh. Keep the existing settings file with texture detail one level down. Let shader preparation finish, enter the world for several minutes, exit and dismiss the completion prompt. Warmup does not record. Repeating Warmup creates a fresh copy. Saves in the two runtimes can diverge.

## Recover a failed candidate download

1. Sign into GitHub and open the [original candidate archive](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/artifacts/17394565518).
2. Save the ZIP in Downloads. Do not extract it. The full commit name and the short prefix `Patrick-Test15-Candidate-fa6a0397` are both accepted.
3. Update the branch using the first-launch commands above and rerun Play-Test15.cmd. It will check Downloads and verify the SHA-256 before using the archive.
4. If the file has a different name, pass its full path to `Test15.ps1 Warmup -Zip` instead.

No change to the original candidate, tuning profiles, or archive hash is needed. The release publishing workflow can be retried by a maintainer with release publishing access.

## Record one run

Double-click **Play-Test15.cmd** again, or run the following from PowerShell.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test15"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test15.ps1 Run
```

Close other vodka.exe instances and leave the launch window open. PresentMon arms before the game starts. There is no timer, in-game shortcut, second console or manual collection step. No video is recorded. Keep OBS off. Avoid changing graphics settings during a benchmark. Fit temporarily lowers several settings in the staged copy and restores its settings file on exit. Changes made through the game menu in that session can be lost.

Use the same save, route, vehicle and weather where possible. Spend about two minutes indoors, two walking outdoors, three driving normally, two driving quickly through a demanding area and one stopped. Timing can be approximate. Check the map and phone, nearby texture clarity, distant pop-in, shadows, reflections and whether light changes abruptly when turning. Quit and wait for the Desktop ZIP path before closing PowerShell.

Send the whole **Patrick-Test15-Results-...-Fit.zip** and a brief note about any visual issues. The profile name is automatic. The launcher reports sampled headroom after exiting. Raw logs can contain local file paths and settings. Review them before sharing publicly.

## Optional follow-ups

Use only the comparison needed. Each profile starts one measured run. Fit keeps the indirect lighting and reflection fallbacks active and requests 1280 × 720 output, FSR at roughly two thirds linear scale, 60% draw scale, and a two-level texture drop. The image may look softer and objects may appear later. These settings intentionally trade visual detail for memory and GPU time.

| Profile | What to compare with Fit |
|---|---|
| StockLight | Same Fit path with the original staged shadow, reflection and volumetric quality settings. Estimates the effect of those five settings together. |
| Quality | 1664 × 936 and 80% draw distance, with the rest of Fit retained. Try if Fit has spare memory. |
| Lean | 720p with 50% internal scale, 40% draw scale and up to 512 MiB of eligible shared uploads. Try if Fit still exceeds budget. |
| Safe | 720p, 60% draw scale and a two-level texture drop with baseline mesh, lighting settings, pool and upload placement. Try after instability. |
| Control | Test 14 Relief-style settings on the Test 15 binary. 936p with the prior draw and upscaler scale settings, one-level texture drop and baseline allocation policy. |
| Trace | Fit with extra GPU timing overhead. Use to diagnose persistently slow sections. |
| NoAmbient | Fit with both ambient fallbacks disabled. Diagnostic only. Indoor lighting and reflections may be missing. Compare only against Fit on the same route. |

From the repository folder, replace StockLight with the profile name you want.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test15.ps1 Run -Tuning StockLight
```

## Results and recovery

- Check session-memory.csv for the lowest interval headroom, sampled seconds, peak usage and percentage at budget. Compare against the changing DXGI local budget. Missing telemetry cannot count as a pass.
- Check per-second.csv, performance-windows.csv, frame-summary.csv and capture-validation.txt. The session includes startup and menus. The launcher cannot identify the current scene. For location-specific scores use the optional manual procedure below.
- If the game crashes, leave PowerShell open for automatic collection. If no ZIP appears after exit, run the recovery command before relaunching. It can only collect available data.
- If trace setup fails, retry from administrator PowerShell. If a download fails, keep the local verified cache. A downloaded matching ZIP can be passed to Warmup with -Zip. The Actions artifact has limited retention.
- The default executable is GTA VI Game Files\\game_scarlett_master.exe on the Desktop. For a different location use the PowerShell commands with -GameExe "D:\\path\\game_scarlett_master.exe" on both Warmup and Run. Use Test 14's own launcher to return to its previous runtime.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test15.ps1 Collect
```

## Optional manual scene scoring

Skip for automatic runs. Start with `Test15.ps1 Run -ManualCapture` and use a second PowerShell window in the same folder to run `Test15.ps1 Capture -Marked` after loading. Ctrl+Shift+1, 2 and 3 start 120-second Indoor, FreeRoam and Demanding segments respectively. Ctrl+Shift+0 cancels the active segment. This optional mode ends on exit or after 30 minutes. Run Collect after exit. Compare-Patrick-Test15.ps1 accepts two complete matched scene packages via -Baseline and -Candidate. Automatic sessions have no all-scenes.csv.
