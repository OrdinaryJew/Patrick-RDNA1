# Patrick-RDNA1

Patrick is an experimental AMD RDNA1 compatibility project built on VODKA NoMesh / Vodka Legacy. **Our goal is to match Xbox Series S visual quality and gameplay performance on AMD RDNA1 hardware.** We aim for 30 rendered FPS during typical gameplay, with comparable image detail and smooth frame pacing during driving and combat. Patrick 1.0.1 has yet to reach that goal.

## 1.0.2 development

**[Test 16 guide](dev/test16/README.md)** · [Windows menu](Patrick-Test16.cmd) · [Test 15 measurements](docs/development-log.md#test-15-results) · [Implementation](docs/development-log.md#test-16-implementation)

On `prerelease-1.0.2`, launch `Patrick-Test16.cmd` with Patrick 1.0.1 installed. **1** prepares shaders and generates local mesh layouts. Run it once for the [revised Patrick Assets build](docs/development-log.md#test-16-asset-revision), even if the earlier build finished. It checks 882 recorded mesh and pixel pairs and reports why individual variants were accepted or skipped. Use **2** for Diagnostic, **3** for Clean and **4** for AMD Profile. Each run uses an isolated copy of the same save, one Patrick Unified profile and native 1920×1080. If the Clean report shows accepted layouts, **8** repeats Clean with all generated assets disabled. **6** can recover surviving logs from an interrupted run.

The first eight minutes record automatically. Press **Ctrl+Shift+1** at the checkpoint for a three-minute drive and **Ctrl+Shift+0** to cancel a manual recording. Keep the console windows open until the Desktop ZIP is ready.

Test 15 Clean averaged **89.17 ms (11.21 FPS)**, with a 160.52 ms peak and 46 MiB minimum local memory margin. Test 16 changes mesh preparation, shader translation, lighting and shared allocations. It measures progress toward the 60 ms intermediate target and the longer-term 16.67 ms research goal. Native hardware results are pending.

| Branch area | Purpose |
|---|---|
| [Test 16](dev/test16/) and [investigation plan](docs/development-log.md#test-16-redesign-decisions) | Current runtime changes, build identity, menu, cache selection, measurements and shader cleanup |
| [Shared harness](dev/test1/) | Windows staging, save isolation, shader worker and report packaging |
| [Development log](docs/development-log.md) | Decisions, prior measurements and known limitations |
| [Architecture](docs/architecture.md) and [mesh translation](docs/mesh-translation.md) | Background on the original implementation. See the Test 16 patch for current Patrick changes |
| [Launcher](launcher/) and [release instructions](docs/RELEASE-1.0.1.md) | Published 1.0.1 baseline and save location |
| [Windows validation](.github/workflows/) | Native tests, shader compilation, packaging and isolated launch checks |

Previous guides for [15](dev/test15/README.md), [14](dev/test14/README.md), [13](dev/test13/README.md), [12](dev/test12/README.md), [11](dev/test11/README.md), [10](dev/test10/README.md), [9](dev/test9/README.md), [8](dev/test8/README.md), [7](dev/test7/README.md), [6](dev/test6/README.md), [5](dev/test5/README.md), [4](dev/test4/README.md), [3](dev/test3/README.md), [2](dev/test2/README.md) and [1](dev/test1/README.md) document the earlier experiments. The Windows build applies their versioned patches in sequence. The root Test16 helpers still supply the shared launcher and capture interfaces.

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

- [Intel PresentMon](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.0) supplies frame timing data for the Patrick test harness.
- [Vodka Legacy / VODKA NoMesh](https://github.com/cgz12345/vodka-legacy) — cgz12345 and contributors; direct legacy GPU compatibility foundation, mesh emulation and fallback rendering.
- [VODKA](https://github.com/skuza-oss/vodka) — skuza and contributors; performance and runtime improvements.
- [LARP](https://github.com/larpcity/larp) — LarpCity and contributors; compatibility and graphics foundation.
- [VIctory](https://github.com/Marvisak/VIctory) — Marvisak and contributors; original compatibility architecture.

Patrick contributes integration, launcher, packaging, RDNA1 experiments and separately documented patches. Upstream work remains credited to its authors. See [third-party notices](THIRD-PARTY-NOTICES.md) and [license](LICENSE).
