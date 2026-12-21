# Patrick 1.0.1 — experimental RDNA1 release

Patrick 1.0.1 improves the experimental RDNA1 compatibility path while retaining lighting and rendering quality as far as practical. Our long-term goal is Xbox Series X-equivalent visual quality on RDNA1; this release does not yet achieve that goal.

## What's new

- Indexed/compact mesh processing, finer geometry placement, allocation reuse and pressure-sensitive cleanup developed through Tests 9–14.
- Packed ambient history and depth-only mesh improvements retained; ambient lighting and reflection fallbacks remain enabled.
- Earlier fence/reference-safe resource retirement, adaptive predicted headroom target of 1024 MiB bounded by budget/6, slower recovery hysteresis and bounded shared uploads (768 MiB ceiling), with system-memory/commit guards.
- Release preset at 1664 × 936 and optional Performance preset at 1280 × 720. Series S recommended; Series X experimental.
- Refined launcher, persistent preferences and save data, versioned runtime/cache, background shader preparation with live status and retained diagnostic output, compact update controls and GitHub shortcut. Maintainer reports the previous 1.0.1 launcher build works; the last launcher-only changes require a fresh smoke test.
- Embedded pinned runtime, integrity verification, clean staging, backup of replaced executable on update and self-contained Windows launcher.
- Optional PresentMon benchmark in Settings: automatic first eight minutes, Ctrl+Shift+1 for five-minute manual samples and Ctrl+Shift+0 to cancel the active manual sample. Benchmark logs export to Desktop as `Patrick v1.0.1 - yyyy-MM-dd HH-mm-ss-fff log.zip`.
- Consolidated documentation and development history; obsolete bootstrapper and test utilities retired.

## Benchmarks

RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB DDR4; Release preset, 1664 × 936. Whole capture includes startup/low GPU activity; GPU-heavy FPS is a proxy, not matched scene FPS.

| Metric | Opening sequence | Restored-save free roam |
|---|---:|---:|
| Gameplay proxy (minutes 4–8) | 18.51 | 14.60 |
| Whole capture FPS (includes low-activity startup) | 22.53 | 19.80 |
| GPU-heavy FPS | 18.01 | 14.52 |
| Worst 30s FPS | 13.53 | 13.03 |
| P95 frame time | 72.21 ms | 82.62 ms |
| Minimum sampled headroom | -244 MiB | +334 MiB |
| At/over budget | 5.83% | 0% |
| Below 512 MiB headroom | 21.27% | 6.41% |

Both captures approximately eight minutes, no runtime errors or device loss recorded. Free roam is a different workload, not a direct A/B comparison. Sustained free-roam minute averages range from 13.59 to 15.60 FPS. The first three minutes contain low GPU activity and inflate the whole-capture average. Use 14.60 FPS as the representative sustained free-roam proxy, not 19.80 FPS. Scene boundaries are inferred from telemetry, not independently video-verified.

## Download

Download only **Patrick.exe** from this release. The launcher is self-contained and installs the verified runtime on first launch. GitHub provides the asset SHA-256 for integrity verification; there is no separate checksum file or installer required. Source archives are for developers, not installation.

## Requirements

Windows 11 x64, Direct3D 12-capable GPU, [AMD drivers](https://www.amd.com/en/support/download/drivers.html), [Visual C++ x64 redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe), sufficient SSD cache space and legally obtained game files. Reference hardware is not a validated minimum. Source builds require [Git](https://git-scm.com/download/win) and [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0).

## Known limitations

Experimental release: 512 MiB headroom and demanding-scene FPS targets not consistently met; descriptor, ambient, indirect execution and ray-tracing capability warnings remain. Shader status is a preparation receipt, not exhaustive cache validation. Long soak and other GPU validation outstanding. Inherited Victory Clippy CI remains failing; [final desktop package validation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50742435917) and [profile/source policy checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50742436032) passed; final interactive shader and log-export smoke testing remains with the maintainer. No game assets included.

## Credits

cgz12345 and Vodka Legacy / VODKA NoMesh contributors (legacy GPU compatibility and mesh/fallback rendering); skuza and VODKA contributors (runtime/performance); LarpCity and LARP contributors (compatibility foundation); Marvisak and VIctory contributors (original architecture). Patrick integration, launcher, packaging and RDNA1 experiments build on this work. See [third-party notices](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/THIRD-PARTY-NOTICES.md) and [license](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/LICENSE).

[Full development log](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/docs/development-log.md) · [Build instructions](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/docs/RELEASE-1.0.1.md)
