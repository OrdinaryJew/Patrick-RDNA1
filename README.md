# Patrick-RDNA1

Patrick is an experimental AMD RDNA1 compatibility project built on VODKA NoMesh / Vodka Legacy. **Our goal is to match Xbox Series S visual quality and gameplay performance on AMD RDNA1 hardware.** We aim for 30 rendered FPS during typical gameplay, with comparable image detail and smooth frame pacing during driving and combat. Patrick 1.0.1 has yet to reach that goal.

## 1.0.2 development

All 1.0.2 experiments live on **prerelease-1.0.2**. Start with the [Test 2 guide](dev/test2/README.md). The standard output is 1920×1080, with a 1664×936 reference run. It covers the saved-game baseline, controlled rendering trials, diagnostic hotkeys and cache cleanup. The test runner requires a working 1.0.1 installation. It starts each trial from a private copy of the launcher save. Experimental progress stays in that copy.

The figures below describe the published version. See [Test 1 hardware results](docs/development-log.md#test-1-hardware-findings-december-21) and the [previous run guide](dev/test1/README.md). The first Test 2 capture is documented in the development log.

## Patrick 1.0.1

Final Test 16 results on an RX 5500 XT 8 GB, Ryzen 5 3600 and 32 GB RAM, Release preset at 1664 × 936 (Patrick’s Series S profile). The maintainer observed **approximately 12–13 FPS while driving in free roam**. The measured later five-minute windows and memory results are below.

| Benchmark | Opening scenes | Free roam (driving) |
|---|---:|---:|
| Average FPS (later 5 minutes) | 18.51 | 14.60 |
| Worst / best sustained FPS (30 seconds) | 13.53 / 25.37 | 13.03 / 16.07 |
| High-demand FPS (GPU-heavy windows) | 18.01 | 14.52 |
| Peak local VRAM | 6,433 MiB | 5,628 MiB |
| Worst VRAM budget headroom | −244 MiB | +334 MiB |
| At/over VRAM budget (whole capture) | 5.83% | 0% |

Startup activity inflates whole-capture FPS; the measured later-window average is a proxy, not an exact driving-only average. These separate workloads are not a controlled A/B comparison or a performance guarantee. The [full release benchmarks](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.1) include the full memory and frame-time breakdown, and the [development log](docs/development-log.md) documents methodology.

[Releases](https://github.com/OrdinaryJew/Patrick-RDNA1/releases) · [Build and release instructions](docs/RELEASE-1.0.1.md)

For a published release, download **Patrick.exe** only. It includes the launcher and verified runtime; GitHub's asset digest provides the SHA-256. Source archives and a separate checksum file are not needed to install.

## Requirements

- Windows 11 x64 and a Direct3D 12-capable GPU with current [AMD drivers](https://www.amd.com/en/support/download/drivers.html).
- Reference test hardware: RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB RAM (not validated minimum requirements).
- [Visual C++ x64 redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe).
- Legally obtained game files and sufficient SSD space for caches. No game files are included.
- Source builds additionally require [Git](https://git-scm.com/download/win) and [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0).

## Development log

[**Latest development log — all experiments, results and decisions**](docs/development-log.md)

This is the canonical record for future testing. Raw captures stay outside Git; new experiments record source hashes, hardware, settings, scene, FPS, frame pacing, memory pressure and visual regressions.

## Build from source

Run `powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Patrick.ps1` from the repository root. See the release instructions for pinned candidate retrieval and verification.

## Credits

- [Vodka Legacy / VODKA NoMesh](https://github.com/cgz12345/vodka-legacy) — cgz12345 and contributors; direct legacy GPU compatibility foundation, mesh emulation and fallback rendering.
- [VODKA](https://github.com/skuza-oss/vodka) — skuza and contributors; performance and runtime improvements.
- [LARP](https://github.com/larpcity/larp) — LarpCity and contributors; compatibility and graphics foundation.
- [VIctory](https://github.com/Marvisak/VIctory) — Marvisak and contributors; original compatibility architecture.

Patrick contributes integration, launcher, packaging, RDNA1 experiments and separately documented patches. Upstream work remains credited to its authors. See [third-party notices](THIRD-PARTY-NOTICES.md) and [license](LICENSE).
