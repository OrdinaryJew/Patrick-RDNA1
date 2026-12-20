# Test 15 engineering notes

[Setup and profile selection](../README-TEST15.md) · [Patch](../tools/patches/test15-fit.txt) · [Windows build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50694826750)

## What Test 14 established

All eight runs exceeded the current local memory budget at least once. The RX 5500 XT reports about 8 GiB of physical memory, but DXGI allowed closer to 6.2 GiB at several pressure peaks. Test 15 aims to keep at least 512 MiB free under that changing limit. Evaluate 20 FPS average in actual indoor and free-roam play, a 25 FPS full second indoors, and the worst sustained driving stretch separately. Require stable lighting, no missing surfaces and working map and phone transitions.

| Test 14 profile | Approximate FPS | Worst 30 s FPS | Minimum sampled headroom, MiB | Gain in room needed for +512 MiB |
|---|---:|---:|---:|---:|
| Async | 15.58 | 10.90 | −578 | 1,090 |
| Reserve | 15.55 | 10.70 | −605 | 1,117 |
| AsyncFine | 16.57 | 11.00 | −511 | 1,023 |
| Tight | 15.78 | 11.30 | −591 | 1,103 |
| Ring12 | 14.86 | 9.77 | −635 | 1,147 |
| Shared | 16.38 | 10.83 | −522 | 1,034 |
| Relief | 18.26 | 13.23 | −493 | 1,005 |
| Trace | 15.53 | 10.50 | −671 | 1,183 |

For each process, omit the first 120 seconds and last five seconds of presents. Divide 1,000 by mean MsBetweenPresents and count presents in rolling 30-second windows stepped by one second. Memory uses minimum LowMiB from the corresponding log. The runs differ in route duration, and the trimmed region can still include menus. The figures describe the captured workload. They cannot demonstrate a causal FPS gain. Trace adds instrumentation overhead.

In the Trace log the periodic sample at 6,971 MiB against 6,372 MiB included 1,215 MiB in alias pools, 1,226 MiB streamed, 1,198 MiB geometry, 1,005 MiB textures and 684 MiB copies. The worst interval was lower still. Count neither heap slack nor unattributed bytes as guaranteed savings. Mesh raster and compute grew substantially during the slow late section. GPU pass timings can overlap.

## Lighting investigation

The [Patrick lighting branch](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/99a7fdc3deb9e49fed1990b6c64465945a91a7e5) describes the Legacy preview package. Compare [initial ambient integration](https://github.com/cgz12345/vodka-legacy/commit/25b6df0a8cd3c1e96ceb41faf3a3ff6ac0b883e2), [reprojection and exposure safeguards](https://github.com/cgz12345/vodka-legacy/commit/3690842ab96594d12ec5bb6c57e008e0e2398fd7) and [the pinned overlay](https://github.com/cgz12345/vodka-legacy/tree/5df866d324069c4991508f8d14d1492eebae852e/tools/vodka080_candidate). The original visual repair also carries hair tile shadows and AMD-specific fallback dispatch. The onset after a visual fix is worth isolating. It cannot identify which resource changed.

The pinned ambient pass creates one cell buffer and one probe buffer. Their combined requested payload was 4,041,888 bytes. Snapshot and history each reserved a float4 per 320 × 180 depth sample while using only the first component. Test 15 packs four adjacent full-precision samples per float4 with one writer. Each full dispatch now uses 10 × 23 groups instead of 40 × 23. History lookup uses the matching component. Combined requested payload is 2,659,488 bytes, down 1,382,400 bytes or about 1.32 MiB. Committed alignment and residency can change the measured difference. This accounting excludes driver allocations, pipelines, render targets and indirect effects. History dispatch only runs when that path is active.

Fit also requests the existing 64-wide probe grid, coherent gathering, eight AO taps and fast resolve. These affect lighting work and image quality. They do not shrink every allocated buffer. The launcher temporarily requests low sun-shadow, local-shadow, volumetric, volumetric-lighting and reflection quality on the staged copy before initialization. Full shadow mesh draws and hair tile fix remain. Check effective-*.ini and the profile manifest to see which keys were recognized. StockLight omits the five settings changes. NoAmbient turns off the diffuse and specular fallbacks while retaining Fit settings. Neither run reverses the whole historical integration.

## How memory and rendering change

1. **Lower the initial working set.** Fit requests a two-level texture drop from launch, before pressure reaches emergency level. Lower draw scale reduces object and grass distance and increases small-object culling. Lower output size reduces resolution-dependent surfaces. Resources that stay fixed size may see no change. The visible costs can include softer textures and late scenery.
2. **Use packed depth-only mesh output where supported.** Select the existing position-only shader path with LARP_MESH_PRUNE_OUTPUTS=2. Only eligible depth passes with smaller layouts and validated shader interfaces qualify. Preserve fallback, indexed unpack, dispatch bounds and normal ring capacity. Check logs for “mesh depth packing enabled for pipeline”. No mesh pass is deliberately dropped.
3. **Reversible pool fitting.** Automatic emulated mesh with a native pool between 3,072 and 4,608 MiB can step its fitting budget down 16 MiB under pressure, leaving at least 128 MiB above usage when possible and a 2,624 MiB floor. A request that would exceed a reduced budget restores the native allowance under the pager lock before rejection, with a 120-tick cooldown. Recovery steps are 32 MiB when comfortably below target. Explicit pool requests and the older hard-cap mode bypass the new controller. This is a host streaming signal. It cannot guarantee local residency or free live allocations.
4. **Bound shared uploads.** Eligible ordinary uploaded copies up to 256 KiB can use existing system-memory placement. The cumulative admission ceiling is 384 MiB in Fit or 512 MiB in Lean. Require at least 6 GiB available physical memory and commit room, no shared pressure and the existing RAM safety gate. Failed allocations return their credit and fall through to local placement. PCIe activity can increase. Check actual local and nonlocal usage and frame times. The ceiling does not predict savings.

## Repository review and validation

GitHub discovery used eight searches across Vodka, LARP, NoMesh, Legacy, AMD, RDNA1 and VRAM forks. The union contained 810 names including launchers and unrelated matches. Grouped commit searches covered those names for VRAM, mesh emulation and ambient changes, followed by focused upstream and fork queries. Results are limited by GitHub indexing and result caps. Private, deleted or unindexed work cannot be ruled out.

- [Depth packing experiment](https://github.com/ihateturtles41sigma/larp-rdna1/commit/1831b3874611c94cdcefe9fc576d224db0e4d58d) and [ordered indexing](https://github.com/ihateturtles41sigma/larp-rdna1/commit/ae93972677e87fd3e48a712c3a1ace60fa04d1ba) informed the path selection. The pinned overlay already includes these options.
- [Category protection](https://github.com/ihateturtles41sigma/larp-rdna1/commit/31e909dfc5139a83be64fb06cad9c3867423e80c) and [streaming loans](https://github.com/ihateturtles41sigma/larp-rdna1/commit/1ffa3e5a78f027be070920a9a29224722a30dcac) informed the conservative fallback on a blocked load.
- [Smaller heap blocks](https://github.com/ihateturtles41sigma/larp-rdna1/commit/57bbba918805dec2c06d9f6023f12f9ce8352db7) overlap with the 8 MiB texture blocks already selected. [Alias isolation](https://github.com/bokko1/larp-unified/commit/2a405c09dafb2132ba6d418c902d2f7d17687a51) addresses a specific color-history case. Without a matching corruption trace, changing overlap rules risks visual regressions.

Use session-memory.csv to compare sampled seconds, minimum headroom, time-independent frame counts at budget and peak usage. A zero over-budget percentage can still miss the 512 MiB target. Review incomplete records, nonlocal growth, shader compilation and hitches. The automated checks use synthetic data and a mock launcher. Real GPU performance, image quality and resident memory remain unverified until the first hardware capture.
