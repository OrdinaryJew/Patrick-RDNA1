<img src="launcher/Patrick-Logo.png" width="80" alt="Patrick">

# Patrick 1.0.2

Patrick is a Windows launcher for AMD RDNA1 graphics cards. Version 1.0.2 uses Larp-Navi v17.6, adds three graphics profiles and restores distant sun shadows on the optimized profile. It also fixes a startup failure after shader preparation. When a shader cannot support an optional mask, Patrick uses the original rendering path.

**[Download Patrick.exe for Windows x64](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/download/v1.0.2/Patrick.exe)** · [Release notes](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.2) · [Build from source](docs/release.md) · [Development log](docs/development-log.md)

## Requirements

- Windows 11 x64, an x86-64-v3 CPU, a compatible Direct3D 12 driver and the [Visual C++ x64 Redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe).
- SSD space for the runtime and shader caches. The first launch needs internet access to retrieve any missing graphics libraries.
- Your own game folder containing `game_scarlett_master.exe` and `MicrosoftGame.config`. Patrick includes no game files or saves.

The reference PC has a Ryzen 5 3600, an RX 5500 XT 8 GB and 32 GB of RAM. Minimum hardware has yet to be established. Xbox Series S image quality and 30 rendered FPS remain goals. The [Test 64 driving results](docs/development-log.md) predate this release's lighting and pipeline changes.

## Start playing

1. Run **Patrick.exe** and choose your game folder. If an earlier copy already shows 1.0.2, close it and replace it with the download above. The updater skips versions with the same number.
2. Open **Settings**. For an RX 5500 XT 8 GB, start with **RDNA1 Optimized · Series S**, **Native AA** and a borderless window.
3. Select **Launch Game**. Patrick checks the cache automatically. If a temporary menu opens, let it close on its own. Keep Patrick running until you exit the game.

To do the first check ahead of time, select **Preload shaders and pipelines**. A verified cache skips the separate preparation run. The game still loads known pipelines at the menu and during world loading. New scenes can require additional shaders.

## Graphics profiles

| Profile | Graphics and memory |
|---|---|
| RDNA1 Optimized · Series S | Dynamic detail, 15% crowds, 20% traffic and the full sun-shadow range. |
| Xbox Series S Native | Default Series S detail, crowds and traffic. |
| Xbox Series X Native | Default Series X graphics. This profile can exceed 8 GB of VRAM. |

FSR Native AA and Quality both output 1920 × 1080 with frame generation off. Quality requests a 1280 × 720 input. Patrick reapplies the selected profile at launch. Changes made inside the game last for that session.

## Files and upgrades

Enter **`%LOCALAPPDATA%\1.0.2`** in File Explorer to open the release folder. The launcher can run from any location.

| Folder or file | Contents |
|---|---|
| `UserData\Navi\data\7952987A` | Saves shared by all three profiles. |
| `UserData\settings.json` | Launcher preferences. |
| `SharedCache\Navi` | Separate caches for each graphics profile. |
| `UserData\Logs` | Launcher logs. |
| `Release-rdna1\Runs` and `Release-rdna1\Reports` | Preparation logs and gameplay reports for the optimized profile. The stock profiles use `Release-stock_s` and `Release-stock_x`. |
| `Runtimes` and `Packages` | Bundled runtime and verified downloads. |

On first play, Patrick copies existing Navi saves if available, then falls back to older Patrick saves. It leaves the originals intact. Shader preparation uses temporary data. Patrick moves a compatible Navi cache into the new folder when the destination is empty and checks it again. You can keep your existing caches.

## Benchmarks

Enable **Record performance benchmark** in Settings for an automatic eight-minute capture. Press **Ctrl+Shift+1** for a three-minute sample or **Ctrl+Shift+0** to cancel. PresentMon downloads when needed. Exit normally and wait for the ZIP on your Desktop. Check logs for personal paths before sharing.

## Credits

- **kazin1898 and the [Larp-Navi contributors](https://github.com/kazin1898/Larp-Navi/blob/eefd504ae69929e47e9a705726d6ac64a4a0a27a/CREDITS.md)** developed the runtime and RDNA1 preset used by Patrick 1.0.2.
- **LarpCity and the LARP contributors** provided the foundation for Navi. **Marvisak and the VIctory contributors**, **skuza and the VODKA contributors**, and **cgz12345 and the Vodka Legacy contributors** contributed to the earlier projects behind Patrick.
- **AMD** provides FidelityFX and ADLX. **Intel and the [PresentMon contributors](https://github.com/GameTechDev/PresentMon)** provide the frame timing tools.

See [third-party notices](THIRD-PARTY-NOTICES.md) for source revisions, individual credits and licenses. Patrick is independent of the upstream projects and hardware vendors.
