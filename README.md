<img src="launcher/Patrick-Logo.png" width="80" alt="Patrick">

# Patrick 1.0.2 · Test 64

This test starts static geometry work on [Larp-Navi v17.6](https://github.com/kazin1898/Larp-Navi/tree/eefd504ae69929e47e9a705726d6ac64a4a0a27a). It targets the Radeon RX 5500 XT 8 GB. Patrick checks generated triangle indices in private memory and compares three marked views. All game draws still use Navi.

## Start on Windows

Close the game and previous launcher. Open PowerShell in the Patrick checkout.

~~~powershell
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test64.cmd
~~~

Check for **Test 64** and **877dcb8d46dc**. Keep the default **Series S · RDNA1 Optimized · 1920×1080 · FSR Native · frame generation off · borderless** for both drives. Close OBS and use the same save, route, camera and time of day. No submodule download, manual shader cleanup or source build is required to play.

1. **1 · Prepare** verifies the runtime, graphics libraries and PresentMon. If the download fails, use the signed-in GitHub link, save the original ZIP to Downloads and leave it zipped. Use **5 · Folders** if Patrick needs your game or source save location.
2. **6 · Preload** opens the game menu with disposable data. Leave it alone until Patrick exits the menu automatically. The first run uses a fresh Navi cache. Look for the result in the launcher. **Observed** means the known queue finished and passed the cache checks. New scenes can still compile shaders. An incomplete result is recorded in the next drive ZIP.
3. **2 · Diagnostic** records the first eight minutes automatically. Mark the three views below while stationary. Do this outside the timed driving segment. At your normal checkpoint, press **Ctrl+Shift+1** once and drive for three minutes. **Ctrl+Shift+0** cancels the manual segment. Wait for both captures to finish, exit normally and keep the launcher open until the Desktop ZIP appears.
4. **3 · Clean** repeats the drive with the same profile and cache, with geometry sampling disabled. Use the same checkpoint hotkey. Compare complete Clean segments for performance. Keep both Desktop ZIPs.

### Mark the views in Diagnostic

Stop where the road and guardrail are both easy to see. For each view, hold the camera steady for five seconds, press the shortcut, then hold for another five seconds. Leave at least ten seconds between markers. If practical, turn back and mark the same road and guardrail again during this drive.

| Shortcut | View |
|---|---|
| **Ctrl+Shift+7** | Center the road surface with little or no guardrail in frame. |
| **Ctrl+Shift+8** | Center one nearby guardrail section, with as little road as practical. |
| **Ctrl+Shift+9** | Turn away from both, toward a wall or other nearby scenery. |

The comparison view helps filter objects that appear from every angle. A repeated index order is one lead. It cannot prove that the object is visible or safe to replace.

## Other options and storage

- **4 · Recover** rebuilds reports after interruption. Unconfirmed exits cannot update the static history.
- **7 · FSR scale** switches between Native and Quality for the current launcher session. Quality requests 1280×720 input with 1920×1080 output. Keep the scale fixed across preload and both drives.
- **8 · Compare Navi** records a running standalone `larp.exe` at the same checkpoint. The external ZIP contains manual timings only. Check its settings yourself.
- **Ctrl+Shift+2** through **6** mark focus, lighting, shadows, geometry and stutter respectively. **0** exits the launcher menu.

Patrick defaults to `Desktop\GTA VI Game Files` and `%LOCALAPPDATA%\Patrick\UserData\data\7952987A`. Keep your own game files outside the checkout. Use option 5 to select the folder containing `game_scarlett_master.exe` and `MicrosoftGame.config`, then the profile containing `storage` or `saves`. Each drive copies the save to a new folder. **Progress stays in that copy.**

Under `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2`, Test64 holds runs and reports. Compatible tests share `SharedCache\Navi\eefd504ae699\v1`. Earlier Patrick and standalone Navi data stay separate. The reports exclude save files, GPU cache blobs and raw index buffers. Review logs for personal paths before sharing.

[Development log](docs/development-log.md) · [Windows runtime](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/52812152683) · [Build identity and expiry](launcher/build.json) · [Credits](THIRD-PARTY-NOTICES.md) · [Test 63](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/29c117df4b2d65d7613ca186772b458c7974115e)
