# Patrick-RDNA1

Patrick is an experimental AMD RDNA1 compatibility project built on VODKA NoMesh / Vodka Legacy. **Our goal is to match Xbox Series S visual quality and gameplay performance on AMD RDNA1 hardware.** We aim for 30 rendered FPS during typical gameplay, with comparable image detail and smooth frame pacing during driving and combat. Patrick 1.0.1 has yet to reach that goal.

## 1.0.2 development

**Release 1.0.2 focuses on roads and guardrails.** Patrick must locate both asset types, generate PC-optimized assets locally and render them in the live scene. Each replacement must eliminate all associated mesh-emulation work. Track [coverage, visual accuracy and remaining workload](docs/development-log.md#roads-and-guardrails-for-102) separately for roads and guardrails.

Prerelease **1.0.3** will expand full static generation to other asset types once both replacements work.

**[Test 62 guide](dev/test62/README.md)** · [Windows menu](Patrick-Test62.cmd) · [Renderer changes](docs/development-log.md#test-62-implementation) · [Last measured drive](docs/development-log.md#test-60-driving-results)

Test 62 brings selected Larp-Navi changes into Patrick's existing renderer. Stock Series S with **1080p FSR Quality and frame generation off** is the default comparison. It keeps local asset generation and Test 61's original draw queries. Native 1080p remains available. We need matched drives before judging frame rate and screenshots before judging mesh quality.

Keep the installation, usual save and **SharedCache**. On `prerelease-1.0.2`, open `Patrick-Test62.cmd`. Run **1** to prepare AMD FSR and shaders, **2** for asset diagnostics and **3** for a clean performance drive. Use **Ctrl+Shift+1** at the same checkpoint for three minutes. Optional **8** records a separate drive in an already running Larp-Navi session.

| Branch area | Purpose |
|---|---|
| [Test 62](dev/test62/) and [test plan](dev/test62/README.md) | Current runtime changes, build identity, menu, cache selection, measurements and cache repair |
| [Shared harness](dev/test1/) | Windows staging, save isolation, shader worker and report packaging |
| [Development log](docs/development-log.md) | Decisions, prior measurements and known limitations |
| [Architecture](docs/architecture.md) and [mesh translation](docs/mesh-translation.md) | Background on the original implementation. See the [Test 62 renderer](dev/test62/runtime.patch) and [automatic discovery](dev/test62/Discovery.cs) |
| [Launcher](launcher/) and [release instructions](docs/RELEASE-1.0.1.md) | Published 1.0.1 baseline and save location |
| [Windows validation](.github/workflows/) | Native tests, shader compilation, packaging and isolated launch checks |

Previous guides for [61](dev/test61/README.md), [60](dev/test60/README.md), [59](dev/test59/README.md), [58](dev/test58/README.md), [57](dev/test57/README.md), [56](dev/test56/README.md), [55](dev/test55/README.md), [54](dev/test54/README.md), [53](dev/test53/README.md), [52](dev/test52/README.md), [51](dev/test51/README.md), [50](dev/test50/README.md), [49](dev/test49/README.md), [48](dev/test48/README.md), [47](dev/test47/README.md), [46](dev/test46/README.md), [45](dev/test45/README.md), [44](dev/test44/README.md), [43](dev/test43/README.md), [42](dev/test42/README.md), [41](dev/test41/README.md), [40](dev/test40/README.md), [39](dev/test39/README.md), [38](dev/test38/README.md), [37](dev/test37/README.md), [36](dev/test36/README.md), [35](dev/test35/README.md), [34](dev/test34/README.md), [33](dev/test33/README.md), [32](dev/test32/README.md), [31](dev/test31/README.md), [30](dev/test30/README.md), [29](dev/test29/README.md), [28](dev/test28/README.md), [27](dev/test27/README.md), [26](dev/test26/README.md), [25](dev/test25/README.md), [24](dev/test24/README.md), [23](dev/test23/README.md), [22](dev/test22/README.md), [21](dev/test21/README.md), [20](dev/test20/README.md), [19](dev/test19/README.md), [18](dev/test18/README.md), [17](dev/test17/README.md), [16](dev/test16/README.md), [15](dev/test15/README.md), [14](dev/test14/README.md), [13](dev/test13/README.md), [12](dev/test12/README.md), [11](dev/test11/README.md), [10](dev/test10/README.md), [9](dev/test9/README.md), [8](dev/test8/README.md), [7](dev/test7/README.md), [6](dev/test6/README.md), [5](dev/test5/README.md), [4](dev/test4/README.md), [3](dev/test3/README.md), [2](dev/test2/README.md) and [1](dev/test1/README.md) document the earlier experiments. The Windows build applies their versioned patches in sequence. The root Test16 helpers still supply the shared launcher and capture interfaces.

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

- [Larp-Navi](https://github.com/kazin1898/Larp-Navi/tree/eefd504ae69929e47e9a705726d6ac64a4a0a27a) by kazin1898 and contributors provided the Test 62 reference for mesh scheduling, larger outputs, probe lighting and FSR integration.
- [AMD FidelityFX SDK](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/releases/tag/v2.4.0) supplies the signed loader and upscaler that Test 62 verifies locally.
- [Intel PresentMon](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.0) supplies frame timing data for the Patrick test harness.
- [Vodka Legacy / VODKA NoMesh](https://github.com/cgz12345/vodka-legacy) — cgz12345 and contributors; direct legacy GPU compatibility foundation, mesh emulation and fallback rendering.
- [VODKA](https://github.com/skuza-oss/vodka) — skuza and contributors; performance and runtime improvements.
- [LARP](https://github.com/larpcity/larp) — LarpCity and contributors; compatibility and graphics foundation.
- [VIctory](https://github.com/Marvisak/VIctory) — Marvisak and contributors; original compatibility architecture.

Patrick contributes integration, launcher, packaging, RDNA1 experiments and separately documented patches. Upstream work remains credited to its authors. See [third-party notices](THIRD-PARTY-NOTICES.md) and [license](LICENSE).
