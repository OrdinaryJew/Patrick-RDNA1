<img src="launcher/Patrick-Logo.png" width="80" alt="Patrick">

# Patrick 1.0.2 · Test 63

Patrick now builds its Windows runtime from [Larp-Navi v17.6](https://github.com/kazin1898/Larp-Navi/tree/eefd504ae69929e47e9a705726d6ac64a4a0a27a). This prerelease targets the **Radeon RX 5500 XT 8 GB**. Both test modes use **RDNA1 Optimized · Series S · 1920×1080 · FSR Native · frame generation off · borderless fullscreen**. The title controls the frame cap.

## Run Test 63

Close the previous launcher and game. Open PowerShell in the existing Patrick checkout and run

~~~powershell
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test63.cmd
~~~

Check for **Test 63** and **5d23c940e3df**. You can keep your current release, standalone Navi installation, saves and previous caches. No source build or submodule download is needed to play. Patrick requires your own game files outside the checkout.

1. Choose **1 · Prepare**. Patrick verifies the runtime, the graphics libraries from the v17.6 package and PresentMon. If automatic download fails, follow the signed-in GitHub link and save the original ZIP to Downloads. Leave it zipped.
2. Choose **2 · Diagnostic**. Load your usual save and drive the same route. Patrick automatically records eight minutes from the first observed frame. Press **Ctrl+Shift+1** once at the usual checkpoint for a three-minute segment. **Ctrl+Shift+0** cancels that segment. Let both captures finish, exit normally and wait for the Desktop ZIP.
3. Choose **3 · Clean**. Repeat the drive with the same view, weather and checkpoint. This turns off geometry sampling and keeps the picture settings. Close OBS for both runs. Use a repeat Clean drive for warm-cache comparisons.

The first run starts a fresh Navi cache and may stutter. **6 · Warm pipelines** opens the menu and exits after processing startup and previously recorded pipelines. It cannot precompile every future encounter.

| Option | When to use it |
|---|---|
| **4 · Recover** | Rebuild reports after an interrupted drive. Partial timings remain marked incomplete. |
| **5 · Folders** | Select the folder with `game_scarlett_master.exe` and `MicrosoftGame.config`, then the profile containing `storage` or `saves`. |
| **8 · Compare Navi** | Start standalone Navi with matching settings, then choose 8. Wait for the recorder, press **Ctrl+Shift+1** at the same checkpoint, and exit Navi after the end tones. The separate ZIP contains manual timing data. Its settings are unverified. |
| **0 · Exit** | Close the test menu. |

During a Patrick drive, use **Ctrl+Shift** with **2** for focus, **3** for lighting, **4** for shadow, **5** for geometry, **6** for stutter, **7** for road, **8** for guardrail or **9** for a reference view. The launcher lists available shortcuts.

## Save files and results

The default game folder is `Desktop\GTA VI Game Files`. Each Patrick drive takes a fresh copy of `storage` and `saves` from `%LOCALAPPDATA%\Patrick\UserData\data\7952987A` or the profile you choose. **Progress stays in that run's copy.** Test data lives under `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test63`. The original save and prior SharedCache stay untouched.

Desktop reports include frame times, runtime logs, settings and available memory and GPU samples. Review logs for local paths before sharing. Save files and shader caches stay local. Look for `Complete=True` in the manual `scene-summary.csv` and compare `resolution.json` with the requested settings. Actual RX 5500 XT image quality and speed still need a drive.

[Development log](docs/development-log.md) · [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52801623664) · [Build identity and expiry](launcher/build.json) · [Credits](THIRD-PARTY-NOTICES.md) · [Earlier tests](legacy/docs/development-log.md)
