# Test 1 — automatic streaming budget baseline

**Date:** 2026-12-17 (local time)  
**Branch:** `patrick-lighting-vram-optimization`  
**Hardware:** Radeon RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB RAM  
**Driver:** `32.0.21045.35002`  
**Runtime:** Vodka Legacy v0.8.8, executable SHA-256 `A5D72048C3293586FCDD7BB4E99439471EBC625833FFC56059EF9581259D9684`  
**Profile:** Xbox Series S, full shadows (`ShadowMode=0`), automatic stream/card budgets

## Evidence

- Video: `2026-12-17 23-29-40.mp4`
- Runtime log: `larp-20261217-232406.log`
- Manifest: `patrick-rdna1-profile-20261217-232404.txt`
- Profile ran 23:24:04–23:35:22 local; exit code 0.

## Session-watch results

| World minute | FPS | GPU wait (ms/frame) | Dedicated VRAM (MiB) | DXGI budget (MiB) |
|---:|---:|---:|---:|---:|
| 3 | 18.8 | 0.9 | 6,583 | 6,665 |
| 4 | 16.9 | 0.6 | 6,489 | 6,674 |
| 5 | 16.9 | 0.1 | 6,464 | 6,674 |
| 6 | 16.9 | 0.0 | 6,322 | 6,630 |
| 7 | 16.0 | 0.0 | 6,293 | 6,560 |
| 8 | 18.1 | 0.3 | 7,138 | 6,636 |
| 9 | 10.7 | 1.8 | 6,998 | 6,663 |
| 10 | 8.8 | 0.5 | 7,321 | 6,636 |
| 11 | 8.4 | 1.3 | 7,297 | 6,669 |

Best reported world-minute result was 18.8 FPS; minutes 9–11 averaged about 9.3 FPS. Near the end, dedicated usage reached 7,321 MiB against a 6,636 MiB budget. Geometry pieces, streamed textures, texture objects and title memory copies were all substantial.

## Interpretation

This is the automatic-budget control for Test 2. It demonstrates progressive late-session performance decline and card-memory pressure, but does not prove a single root cause. Several slow samples had relatively low GPU wait. The startup title view-descriptor capacity warning is a separate correctness concern.

**Decision:** retain automatic budgets as the control condition; investigate streaming and memory categories without assuming that lowering the stream budget will cap total VRAM.

See also: [combined Tests 1–2 evidence and comparison](2026-12-17-rdna1-controlled-tests-01-02.md).
