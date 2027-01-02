<img src="launcher/Patrick-Logo.png" width="80" alt="Patrick">

# Patrick 1.0.3 · Test 1

This Windows test targets lighting that appears abruptly on the road, flicker after camera changes and uneven driving on the RX 5500 XT 8 GB. It uses [Larp-Navi v17.7](https://github.com/kazin1898/Larp-Navi/releases/tag/v17.7) and starts the Patrick SharedCache geometry experiment on that runtime. **Performance and image quality still need a hardware comparison.**

[What changed](docs/development-log.md) · [Runtime build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/53277637696) · [Package identity and expiration](launcher/build.json) · [Stable 1.0.2](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.2)

## Start on Windows

Close Patrick and the game. For a separate test checkout, run these commands in PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub"
git clone --single-branch --branch prerelease-1.0.3 https://github.com/OrdinaryJew/Patrick-RDNA1.git Patrick-103
Set-Location .\Patrick-103
.\Patrick-Test1.cmd
~~~

On subsequent runs, open PowerShell in **Patrick-103** and run the following.

~~~powershell
git pull --ff-only origin prerelease-1.0.3
.\Patrick-Test1.cmd
~~~

Check for **1.0.3 Test 1** and **cdd186403dd2**. The starting profile uses Series S RDNA1 settings, 1920 × 1080 output, FSR Native AA, frame generation off and a borderless window. Leave the 1.0.2 caches intact. The launcher downloads the verified runtime, so playing requires no build or submodule checkout.

## Run a comparison

1. **1 · Prepare** checks the runtime, graphics libraries and PresentMon. If automatic download fails, sign in to GitHub, download the [original runtime ZIP](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/53277637696/artifacts/18457268754) and leave it zipped in Downloads. This Actions download expires February 1, 2027. **5 · Folders** selects the game folder and source save if needed.
2. **6 · Preload** checks known shaders and pipelines. The first run may open a temporary menu. Let Patrick close it. An unchanged, verified cache can skip this step on later launches. New scenes can still require new pipelines.
3. Close OBS and choose **2 · Diagnostic**. The opening capture runs for eight minutes from the first observed frame and ends silently. Watch the transition from Play to the artwork. Drive past the bus and under the bridge, then turn back. Open and close the phone. Mark visual problems with the shortcuts below.
4. After those eight minutes, press **Ctrl+Shift+1** once at the usual checkpoint and drive for three minutes. One beep signals the start and two signal the finish. Exit normally and leave the launcher open until the ZIP appears on the Desktop.
5. Choose **3 · Clean** to repeat both captures with geometry sampling disabled. Use the same save, route, camera and time of day. Press **Ctrl+Shift+1** again at the same checkpoint. Keep both ZIPs. Record any video on a separate pass.

| Shortcut | What it records |
|---|---|
| Ctrl+Shift+1 / 0 | Start / cancel the three-minute segment |
| Ctrl+Shift+2 / 3 / 4 | Focus / lighting / shadows |
| Ctrl+Shift+5 / 6 | Geometry / stutter |
| Ctrl+Shift+7 / 8 / 9 | Road / guardrail / control view in Diagnostic |

For optional SharedCache evidence, stop outside the timed drive. Center the road, then the guardrail, then a wall away from both. Hold each view steady for five seconds before and after its shortcut. A second Diagnostic drive checks for repeats across runs. All visible draws still use the live renderer.

Use **7 · FSR scale** to try Quality on a separate pass. Quality requests 1280 × 720 input with 1080p output. Preload again and repeat the Clean route. **4 · Recover** rebuilds interrupted reports. **8 · External test** times an already running standalone runtime with unverified settings.

## Requirements and data

- Windows 11 x64, an x86-64-v3 CPU, a Direct3D 12 driver, the [Visual C++ x64 Redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe), internet access for initial downloads and SSD space for caches. The reference system has a Ryzen 5 3600, RX 5500 XT 8 GB and 32 GB RAM.
- Supply your own game folder containing `game_scarlett_master.exe` and `MicrosoftGame.config` outside the checkout. Patrick includes no game files or saves.
- The default game folder is **Desktop\GTA VI Game Files**. On first use Patrick looks in **%LOCALAPPDATA%\1.0.2\UserData\Navi\data\7952987A**, then checks earlier Patrick profiles. Saved folder choices take priority. If Patrick warns about inaccessible settings or a missing save, use **5 · Folders** and select a profile with populated storage or saves. You can prepare and preload without a save. **Each drive uses a fresh copy. Progress stays in that copy.**
- Open **%LOCALAPPDATA%\Patrick\Prerelease-1.0.3** to find Test1 runs, reports and downloads. SharedCache\Patrick\42194f76da9e\v1 holds compatible runtime data and separate Native and Quality geometry histories. Reports exclude save files, GPU cache blobs and raw index buffers. Check logs for personal paths before sharing.

## Credits

Thanks to **kazin1898 and the [Larp-Navi contributors](https://github.com/kazin1898/Larp-Navi/blob/42194f76da9ec8dca052d6ba727d13f708944803/CREDITS.md)**, LarpCity and the LARP contributors, Marvisak and the VIctory contributors, skuza and the VODKA contributors, and cgz12345 and the Vodka Legacy contributors. AMD provides FidelityFX and ADLX. Intel and the [PresentMon contributors](https://github.com/GameTechDev/PresentMon) provide frame timing tools.

[Build and validation guide](docs/release.md) · [Third-party notices](THIRD-PARTY-NOTICES.md) · [Previous test workflow](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/prerelease-1.0.2)
