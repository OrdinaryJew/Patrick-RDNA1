# Test 2 — explicit 2,200 MiB streaming budget

**Date:** 2026-12-17 (local time; log timestamps roll into 2026-12-18 UTC)  
**Branch:** `patrick-lighting-vram-optimization`  
**Hardware/driver/runtime:** same as Test 1; RX 5500 XT, driver `32.0.21045.35002`, Vodka Legacy v0.8.8  
**Profile:** Xbox Series S, full shadows, stream budget 2,200 MiB, card budget automatic

## Evidence

- Video: `2026-12-17 23-38-50.mp4`
- Archive: `Patrick-Test-2-Logs.zip`
- Runtime log: `larp-20261217-233714.log`
- Manifest: `patrick-rdna1-profile-20261217-233712.txt`
- Started 23:37:12 local; finished 23:46:16; exit code 0.
- Runtime executable SHA-256 matches Test 1.

The manifest confirms `StreamBudgetMiB=2200`, `CardBudgetMiB=automatic`, `ShadowMode=0`, and `UncappedViewsDiagnostic=False`. The runtime log confirms Xbox Series S; the separate “Series X 1.0.2.1” string is the game build label, not the selected emulation target.

## Session-watch results

| World minute | FPS | GPU wait (ms/frame) | Dedicated VRAM (MiB) | DXGI budget (MiB) |
|---:|---:|---:|---:|---:|
| 1 | loading/transition | — | 4,224 | 7,383 |
| 2 | 14.4 | 1.0 | 6,512 | 6,626 |
| 3 | 14.4 | 0.1 | 6,383 | 6,546 |
| 4 | 17.3 | 0.0 | 6,477 | 6,626 |
| 5 | 14.7 | 0.3 | 6,869 | 6,626 |
| 6 | 10.0 | 1.5 | 7,189 | 6,623 |
| 7 | 8.7 | 1.0 | 7,347 | 6,672 |
| 8 | 7.2 | 3.1 | 7,420 | 6,622 |

Best world-minute result was 17.3 FPS; minutes 6–8 averaged about 8.6 FPS. Final card use was about 7,351 MiB against a 6,626 MiB budget; shared GPU memory reached about 1,912 MiB.

## Interpretation

The explicit stream category target was active, but it did not cap total card memory. Streamed textures remained around 1.2 GiB while geometry, texture objects, title copies and other pools also consumed memory. The run performed worse in its late minutes than Test 1, but these were not repeated matched PresentMon captures, so the comparison is descriptive rather than a controlled FPS delta.

**Decision:** do not keep reducing the stream target as a presumed total-VRAM solution. Pivot to the separate card-budget policy for Test 3, then evaluate presentation and GPU execution evidence.

See also: [combined Tests 1–2 evidence and comparison](2026-12-17-rdna1-controlled-tests-01-02.md).
