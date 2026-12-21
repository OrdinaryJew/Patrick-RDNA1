# Patrick 1.0.1 — experimental RDNA1 release

Patrick 1.0.1 improves the experimental RDNA1 compatibility path while retaining lighting and rendering quality as far as practical. Our long-term goal is Xbox Series X-equivalent visual quality on RDNA1; this release does not yet achieve that goal.

## What's new

- Indexed/compact mesh processing, finer geometry placement, allocation reuse and pressure-sensitive cleanup developed through Tests 9–14.
- Packed ambient history and depth-only mesh improvements retained; ambient lighting and reflection fallbacks remain enabled.
- Earlier fence/reference-safe resource retirement, adaptive predicted headroom target of 1024 MiB bounded by budget/6, slower recovery hysteresis and bounded shared uploads (768 MiB ceiling), with system-memory/commit guards.
- Release preset at 1664 × 936 and optional Performance preset at 1280 × 720. Series S recommended; Series X experimental.
- Refined launcher, persistent preferences and save data, versioned runtime/cache, background shader preparation with live status and retained diagnostic output, compact update controls and GitHub shortcut. The maintainer confirmed the final launcher works, including the last launcher-only changes.
- Embedded pinned runtime, integrity verification, clean staging, backup of replaced executable on update and self-contained Windows launcher.
- Optional PresentMon benchmark in Settings: automatic first eight minutes, Ctrl+Shift+1 for five-minute manual samples and Ctrl+Shift+0 to cancel the active manual sample. Benchmark logs export to Desktop as `Patrick v1.0.1 - yyyy-MM-dd HH-mm-ss-fff log.zip`.
- Consolidated documentation and development history; obsolete bootstrapper and test utilities retired.

## Final Test 16 / Patrick 1.0.1 benchmarks

**Test system:** AMD Radeon RX 5500 XT (8 GB VRAM), Ryzen 5 3600, 32 GB DDR4, Windows 11, AMD driver 32.0.21045.35002. Both runs used the final release runtime (5806dd79), Series S profile, Indexed mesh, Release preset at **1664 × 936**. The second run loaded a restored save and the maintainer drove around in free roam.

**In-game driving experience: approximately 12–13 FPS on the maintainer's system**, as observed during driving. PresentMon's measured later five-minute average was 14.60 FPS; this includes variable workloads and is not a driving-only average.

### Frame rate and frame pacing

| Metric | Opening scenes | Free roam — driving from restored save |
|---|---:|---:|
| Observed average FPS while driving (maintainer estimate) | Not applicable | **~12–13 FPS** |
| Average FPS (later 5 minutes) | **18.51** | **14.60** |
| Worst sustained FPS (30-second average) | 13.53 | 13.03 |
| Best sustained FPS (30-second average) | 25.37 | 16.07 |
| High-demand FPS (GPU-heavy windows) | 18.01 | 14.52 |
| Lowest / highest one-second FPS (later 5 minutes) | 10 / 30 | 7 / 30 |
| Whole 8-minute average, including low-activity startup | 22.53 | 19.80 |
| 95th-percentile frame time (later 5 minutes; lower is better) | 77.54 ms | 86.05 ms |
| 99th-percentile frame time (later 5 minutes) | 93.55 ms | 94.69 ms |
| Frames taking over 100 ms (whole capture) | 45 | 30 |
| Capture duration | 479.74 s | 479.49 s |

The first three minutes had low GPU activity and inflated the whole-capture FPS; use the later five-minute figures for a representative gameplay proxy and the observed driving figure for the maintainer's driving experience. Worst/best sustained FPS use rolling 30-second present counts in the later five minutes, not instantaneous FPS. High-demand FPS is the average in complete 10-second windows with GPU busy above 80% (28 opening windows; 29 free-roam windows), not a separately timed demanding scene. Scene boundaries are inferred from telemetry; no matching video/scene markers were supplied.

### VRAM and system memory

| Metric | Opening scenes | Free roam — driving from restored save |
|---|---:|---:|
| Average local VRAM usage (later 5 minutes; sampled estimate) | 5,779 MiB (5.64 GiB) | 5,317 MiB (5.19 GiB) |
| Peak local VRAM usage (whole capture) | 6,433 MiB (6.28 GiB) | 5,628 MiB (5.50 GiB) |
| Reported local VRAM budget range | 6,185–7,383 MiB | 5,962–7,383 MiB |
| Worst VRAM budget headroom (negative = over budget) | **−244 MiB** | **+334 MiB** |
| VRAM at/over budget (whole capture) | 5.83% | **0%** |
| VRAM at/over budget (later 5 minutes) | 11.29% | **0%** |
| Below 512 MiB VRAM headroom (whole capture) | 21.27% | 6.41% |
| Below 512 MiB VRAM headroom (later 5 minutes) | 40.89% | 13.26% |
| Peak reported non-local GPU memory | 1,668 MiB | 1,529 MiB |
| Minimum available system RAM | 9,726 MiB | 7,790 MiB |
| Estimated peak system-wide RAM in use | 22.43 GiB | 24.32 GiB |
| Minimum system commit headroom | 8,512 MiB | 7,798 MiB |
| Memory telemetry coverage | 476.37 s / 10,680 ticks | 476.38 s / 9,420 ticks |
| Logged runtime errors / panic or device loss | 0 / 0 | 0 / 0 |

Memory values are from complete sampled intervals within the capture. The later-window VRAM averages are duration-weighted estimates from interval-end local-usage samples, not full per-frame VRAM measurements. Budget can change during play; peak usage and minimum budget need not occur together. Headroom is the interval minimum rather than an endpoint; percentages use telemetry ticks, not elapsed time. Non-local GPU memory is not dedicated VRAM; available system RAM and commit room are system-wide figures, not the game's private RAM usage. Estimated peak RAM in use subtracts minimum available RAM from the reported total physical RAM (32,693 MiB).

The free-roam run stayed under the reported GPU budget, but opening scenes still exceeded it and neither workload consistently met the 512 MiB headroom target. The scenes differ, so these are not a controlled A/B performance or memory comparison. Compatibility warnings remain despite no recorded fatal errors. Results are specific to this hardware and build; there is no FPS or stability guarantee.

## Download

Download only **Patrick.exe** from this release. The launcher is self-contained and installs the verified runtime on first launch. GitHub provides the asset SHA-256 for integrity verification; there is no separate checksum file or installer required. Source archives are for developers, not installation.

## Requirements

Windows 11 x64, Direct3D 12-capable GPU, [AMD drivers](https://www.amd.com/en/support/download/drivers.html), [Visual C++ x64 redistributable](https://aka.ms/vs/17/release/vc_redist.x64.exe), sufficient SSD cache space and legally obtained game files. Reference hardware is not a validated minimum. Source builds require [Git](https://git-scm.com/download/win) and [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0).

## Known limitations

Experimental release: 512 MiB headroom and demanding-scene FPS targets not consistently met; descriptor, ambient, indirect execution and ray-tracing capability warnings remain. Shader status is a preparation receipt, not exhaustive cache validation. Long soak and other GPU validation outstanding. Inherited Victory Clippy CI remains failing; [final desktop package validation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50742435917) and [profile/source policy checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50742436032) passed; the maintainer reports that the final interactive launcher checks work. No game assets included.

## Credits

cgz12345 and Vodka Legacy / VODKA NoMesh contributors (legacy GPU compatibility and mesh/fallback rendering); skuza and VODKA contributors (runtime/performance); LarpCity and LARP contributors (compatibility foundation); Marvisak and VIctory contributors (original architecture). Patrick integration, launcher, packaging and RDNA1 experiments build on this work. See [third-party notices](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/THIRD-PARTY-NOTICES.md) and [license](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/LICENSE).

[Full development log](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/docs/development-log.md) · [Build instructions](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/main/docs/RELEASE-1.0.1.md)
