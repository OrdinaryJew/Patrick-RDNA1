# Patrick-RDNA1

Patrick is an experimental AMD RDNA1 compatibility project built on VODKA NoMesh / Vodka Legacy. Our long-term goal is Xbox Series X-equivalent visual quality on RDNA1 hardware, with improved rendering accuracy, performance and memory efficiency. This goal has not yet been achieved.

## Patrick 1.0.1

Patrick 1.0.1 measured 18.51 FPS in the later opening-sequence window and 14.60 FPS in the sustained restored-save free-roam window (minutes 4–8, 1664 × 936, RX 5500 XT). These are gameplay proxies, not a general performance guarantee. See the development log for complete capture and memory metrics.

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

Run `powershell -NoProfile -ExecutionPolicy Bypass -File .\\Build-Patrick.ps1` from the repository root. See the release instructions for pinned candidate retrieval and verification.

## Credits

- [Vodka Legacy / VODKA NoMesh](https://github.com/cgz12345/vodka-legacy) — cgz12345 and contributors; direct legacy GPU compatibility foundation, mesh emulation and fallback rendering.
- [VODKA](https://github.com/skuza-oss/vodka) — skuza and contributors; performance and runtime improvements.
- [LARP](https://github.com/larpcity/larp) — LarpCity and contributors; compatibility and graphics foundation.
- [VIctory](https://github.com/Marvisak/VIctory) — Marvisak and contributors; original compatibility architecture.

Patrick contributes integration, launcher, packaging, RDNA1 experiments and separately documented patches. Upstream work remains credited to its authors. See [third-party notices](THIRD-PARTY-NOTICES.md) and [license](LICENSE).
