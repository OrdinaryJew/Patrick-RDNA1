<img src="launcher/Patrick-Logo.png" width="80" alt="Patrick">

# Patrick 1.0.2

Patrick is a Windows compatibility launcher for AMD RDNA1 graphics cards. This release candidate moves the desktop launcher to [Larp-Navi v17.6](https://github.com/kazin1898/Larp-Navi/tree/eefd504ae69929e47e9a705726d6ac64a4a0a27a). The project aims for Xbox Series S image quality and 30 rendered FPS. Neither is a measured result for this candidate.

[Published releases](https://github.com/OrdinaryJew/Patrick-RDNA1/releases) · [Build and verification](docs/release.md) · [Development log](docs/development-log.md) · [Credits](THIRD-PARTY-NOTICES.md)

## Start playing

1. For a published version, download **Patrick.exe** from Releases. For the candidate, download the **Patrick-1.0.2-win-x64** artifact from the matching [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/workflows/package.yml) and unzip it. Run Patrick.exe.
2. Browse to the folder containing both **game_scarlett_master.exe** and **MicrosoftGame.config**. Keep your own game files outside the source checkout.
3. In **Settings**, select a graphics profile and FSR mode. Start with **RDNA1 Optimized · Series S**, **Native AA** and a borderless window on the RX 5500 XT.
4. Choose **Preload shaders and pipelines** to prepare in advance, or **Launch Game** to do the same check automatically. A first run may open a temporary game menu. Wait for it to close on its own. Keep Patrick running until you exit the game.

The launcher includes the Patrick runtime. The first session downloads the pinned Navi archive and checks its SHA-256 before extracting selected graphics libraries. PresentMon downloads separately when recording a benchmark. No game files or saves are bundled.

## Graphics profiles

| Settings choice | Console | What changes |
|---|---|---|
| RDNA1 Optimized · Series S | Series S | Tuned graphics settings, dynamic detail, 15% crowds and 20% traffic. Patrick keeps the full sun-shadow range. |
| Xbox Series S Native | Series S | Default console detail, crowds and traffic. |
| Xbox Series X Native | Series X | Stock Series X graphics. This may exceed the memory budget on an 8 GB GPU. |

The profile controls game settings. FSR is a separate choice. Both modes output 1920 × 1080 with frame generation off. Quality requests a 1280 × 720 input. Patrick reapplies the selected preset on launch. In-game graphics changes last for that session.

## Cache and saves

A matching verified cache skips the separate generation run. The actual play process still loads the known pipelines through the graphics driver and waits for both the menu and world queues. Previously unseen scenes can request additional pipelines. A driver change, new pipeline records or a changed profile may require another preparation pass. There is no need to clear old caches.

- Each graphics profile has its own cache in `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\SharedCache\Navi`. The optimized preset reuses compatible Test 64 data.
- First play copies existing Patrick saves from `%LOCALAPPDATA%\Patrick\UserData\data\7952987A` into `%LOCALAPPDATA%\Patrick\UserData\Navi\data\7952987A`. The original files stay intact. All three profiles share the new saves. Preload uses temporary data.
- Logs are in `%LOCALAPPDATA%\Patrick\UserData\Logs`. Optional benchmarks save a ZIP on the Desktop. Check logs for personal paths before sharing.

## Requirements

Windows 11 x64, an x86-64-v3 CPU, a compatible Direct3D 12 driver, the [Visual C++ x64 redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe), SSD space for the caches, and your own game files. The reference machine is a Ryzen 5 3600, RX 5500 XT 8 GB and 32 GB RAM. Minimum hardware has not been established.

[Performance and test history](docs/development-log.md) includes the Test 64 driving measurements. Those measurements predate the lighting and pipeline changes.
