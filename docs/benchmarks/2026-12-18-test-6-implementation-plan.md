# Test 6 implementation — early, distance-aware VRAM pressure

**Branch:** `patrick-lighting-vram-optimization`  
**Target hardware:** Radeon RX 5500 XT 8 GB / Ryzen 5 3600 / 32 GB RAM  
**Pinned baseline:** Patrick's Vodka Legacy v0.8.8 runtime, upstream Vodka commit `0f331e0875b1fec4acfb663a098a4d4bd7bc0fdc`  
**Status:** historical implementation record. The first patch revision failed two existing unit tests; the regression was corrected in the guarded patcher. The subsequent Test 6 candidate was built, passed its targeted card-memory tests, and installed successfully on the user's PC. Gameplay results and limitations are recorded in [the Test 6 baseline report](2026-12-19-test-6-baseline-for-test-8.md).

## The key discovery from Tests 1–5

Every supplied full runtime log (Tests 1, 2, 3 and 5) reports:

```
card memory: streamed textures 2
```

That means the player's/base texture-detail request is already **two mip levels below the title's choice**. The pinned adaptive policy's maximum drop is also two levels:

| Pressure level | Far bands 0–1 | Middle band 2 | Nearest band 3 |
|---:|---:|---:|---:|
| 0 | 0 | 0 | 0 |
| 1 | 1 | 0 | 0 |
| 2 | 1 | 1 | 0 |
| 3 | 2 | 1 | 1 |
| 4 | 2 | 2 | 2 |

The current implementation combines the player's request and adaptive request with `max(requested, adaptive_drop)`. With the player's request already at 2, all pressure levels resolve to 2 for every band. **The adaptive pressure mechanism can report levels 1–4 but cannot shed any additional streamed mip detail in these tests.** That is the most important actionable finding in this review.

Test 5's memory summaries support focusing on streamed residency rather than the kept-mip cache:
- `kept mip textures (of the streamed) 0`
- `slab_live_mb=0`
- At the later samples, `AliasPool` stayed around 1,397 MiB while `Geometry` rose to about 1,204 MiB, `Streamed` to about 1,237 MiB, `Textures` to about 1,003 MiB, and `Copies` to about 739 MiB.
- Dedicated use reached 7,175 MiB against a 6,630 MiB effective budget; shared GPU use reached 2,056 MiB.
- Runtime FPS declined from 19.5 at its best sampled minute to 11.9 by minute 7.

Reducing `LARP_KEPT_MIPS_MB` is not the next move when kept mips are already zero. Repeating lower `--card-budget` values is also not the next move: Test 3 demonstrated that card-budget policy is not a hard cap and can increase relocation pressure.

## Proposed Test 6 policy

Use a **higher-quality baseline with earlier, distance-aware pressure**:

1. Change the base `texture_detail` from `2` to `1` level down. This restores one level of detail compared with Tests 1–5.
2. Add `LARP_STREAM_PRESSURE_MARGIN_PCT=5` to the runtime source. At 95% of the effective VRAM budget (or the normal target if that is lower), card pressure may rise to level 3. At the actual budget it may rise to level 4.
3. At level 3 with the base request at one level down, thin the middle band one extra mip level as well as the far bands, while leaving the nearest band at the player's selected one-level-down detail. At level 4 all bands may be thinned two levels.
4. Keep stream budget and card budget automatic, keep Series S, and keep `ShadowMode=0` (full shadows). Do not enable uncapped views. Keep the same resolution, FSR mode, route and other graphics settings as the Test 5 comparison.

This is not a hard VRAM cap. It is an earlier, distance-aware request to the title's streaming system. The intended result is to shed less important distant texture residency before the GPU is already over budget, while retaining better near-camera texture detail than the fixed two-level drop used in Tests 1–5.

### Why 5%

The upstream community report for Vodka issue #1236 describes the same broad failure pattern: card use approaches its budget, performance collapses, and an opt-in 5% early streaming-pressure margin kept a different GPU's long session from collapsing. The change was implemented as a small, opt-in source patch and kept the default behavior unchanged. This is external evidence, not a performance guarantee for this RX 5500 XT.

References:
- [Vodka issue #1236 — early streaming pressure near VRAM budget](https://github.com/skuza-oss/vodka/issues/1236)
- [Original implementation commit 210198e](https://github.com/hodenbaer/vodka/commit/210198e26103994b05b4f9b96ccccbd283842b1e)

The exact upstream commit is not blindly cherry-picked because Patrick's pinned v0.8.8 source has a different pressure-sampling path. The Patrick patch now preserves the pinned `Figures::pressure_floor` unchanged and adds the optional margin as an additive floor in `pressure_tick`; the middle-band behavior is applied in `band_drop`. Unit tests cover both the unchanged legacy floor and the opt-in policy. The first patch incorrectly replaced the legacy floor, causing two existing card-memory tests to fail; that regression has been corrected in the patcher, but the revised patch still requires a fresh local build/test run.

## Build and install

The new files are:
- `tools/patch-vodka-test6-stream-pressure.py` — guarded source patcher. It checks all expected source anchors and refuses to modify an unexpected source layout.
- `Build-Patrick-Test6Runtime.ps1` — reconstructs the pinned v0.8.8 source candidate, applies the patch, runs the cardmem unit tests, builds `vodka.exe`, verifies shader deployment and installs it only after a successful build. It saves a full pre-Test-6 runtime backup.
- `Restore-Patrick-Test6Runtime.ps1` — restores the previous runtime and shader-replacement folder.
- `Prepare-Patrick-Test6Settings.ps1` — backs up the active settings file and changes `texture_detail=2` to `texture_detail=1`.
- `Restore-Patrick-Test6Settings.ps1` — restores a selected settings backup.
- `Run-Patrick-RDNA1-Experimental.ps1` — now accepts `-StreamPressureMarginPct`, records it in the profile, and refuses a nonzero margin unless the patched runtime marker is installed.

Historical validation note: the user later confirmed that the Test 6 build completed, the targeted tests passed, and installation succeeded. The exact-source guards remain important for reproducing that historical build; if they fail on a new checkout, stop rather than bypassing them. Test 6's successful build/install does not imply a durable gameplay VRAM fix. The build script uses the Windows Python launcher (`py -3`) when available, falls back to `python`, archives any stale Test 6 candidate instead of stopping on it, and installs only after the source checks, unit tests, release build, and shader-deployment verification all succeed.

## Test 6 run

From a fresh PowerShell window, first update the local checkout, then run the build/install script. It automatically prefers `py -3`, so the Windows Store `python.exe` alias is not required. Do not add a `-BuildOnly` argument:

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-RDNA1"
git pull origin patrick-lighting-vram-optimization
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Build-Patrick-Test6Runtime.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Prepare-Patrick-Test6Settings.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1" -Console series-s -StreamBudget 0 -CardBudget 0 -StreamPressureMarginPct 5
```

Capture PresentMon concurrently, then play the same repeatable route for at least 8–10 minutes. Include the outdoor transition and keep the camera/route comparable. Avoid menus/loading/shutdown in the gameplay comparison. Do not change any other graphics settings.

### Success criteria

- Average in-world FPS at or above 20 where the scene permits; no sustained collapse below 17 after the outdoor transition.
- Dedicated use stops climbing persistently above the DXGI budget; shared GPU use and copy relocation do not simply absorb the same pressure.
- `Streamed` pool stabilizes or falls when the 95% threshold is reached.
- Near-camera texture quality remains at the one-level-down baseline; distant/middle texture softening is acceptable only while pressure is active.
- Full shadows remain enabled; no missing geometry, lighting loss, device removal or crash.

Compare average and per-minute FPS, P50/P95/P99 frame time, GPU busy/time/wait, card use/budget, shared GPU use, Streamed/Geometry/Copies pools, `moved_mb`, `no_room`, and pressure-level transitions. Do not judge success by VRAM alone.

## Rollback

Runtime:
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Restore-Patrick-Test6Runtime.ps1"
```

Settings: use the exact `Backup:` path printed by `Prepare-Patrick-Test6Settings.ps1`:
```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Restore-Patrick-Test6Settings.ps1" -BackupPath "FULL-PATH-TO-THE-PRINTED-BACKUP"
```

The previous runtime and shader-replacement folder are retained in `%LOCALAPPDATA%\Patrick\Runtimes\VodkaNoMesh\backups\test6-baseline-*`.

## What this does not claim

This does not patch geometry allocation, AliasPool, Copies relocation, swapchain pacing, or RDNA1 shader execution. It does not guarantee 20 FPS. It targets the strongest actionable gap found in the existing memory-pressure policy: the adaptive system was already at its maximum player-requested mip drop before it could react. If Test 6 still exceeds budget after streamed residency stabilizes, the next source investigation should isolate Geometry and Copies lifetime/retirement, not lower visual quality blindly.
