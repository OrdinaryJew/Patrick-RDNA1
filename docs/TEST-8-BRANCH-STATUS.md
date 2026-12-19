# Test 8 branch status and operating decision

Updated: 2026-12-19

## Canonical path

The canonical experiment remains the pinned Vodka Legacy development candidate on the Test 8 line, based on Legacy commit `5df866d324069c4991508f8d14d1492eebae852e` and upstream Vodka 0.8.0 commit `7fc1ea06e380a0159d895c24743615d24f23bcdc`. Keep Test 6 as the performance/visual baseline. Test 7 remains a documented negative result; do not carry its allocator patch forward.

The working branch for the next run is `patrick-test8-preflight-hardened`. It is based directly on `patrick-test8` and adds two process safeguards:
- The launcher refuses to start unless the installed `vodka.exe` SHA-256 matches `ExeSHA256` in `test8-runtime-build.txt`, and `BUILD-ID.txt` matches the manifest.
- The results collector records CSV presence, byte size, header and data-row count, and labels duration validation as incomplete until the capture is independently checked. It can also copy the matching gameplay video.

## Branch disposition

- `patrick-test8`: original canonical implementation and historical reference. Keep until the hardened branch has been tested.
- `patrick-test8-render-memory-correctness`: ancestor of the canonical Test 8 branch (14 commits behind, no unique changes relative to its descendant). Historical checkpoint; safe to archive after confirming no local checkout or open PR depends on it.
- `patrick-test8-lumegx-rdna1`: independent runtime lineage, diverged from canonical Test 8. Preserve as a separate future experiment; do not merge its binary, memory budgets, shader cache assumptions, or runtime scripts into this test.
- `patrick-test7-memory-residency`: negative-result evidence. Keep for reproducibility.
- `patrick-lighting-vram-optimization` and `patrick-lighting-fix`: prior development checkpoints. Do not delete until the hardened Test 8 branch has passed its build and gameplay gates and their unique history has been checked.

## Test policy

1. Build from the pinned source and run the existing Rust test suites.
2. Install only after source, build and shader-pack checks pass.
3. Before launch, require runtime executable hash and build ID agreement.
4. Keep the primary profile fixed: Series S, automatic stream/card budgets, full shadows, Test 6 settings including texture detail one level down, FSR and resolution unchanged.
5. Keep GPU timestamp timing disabled for the primary run. Do not add Test 7 allocator changes, forced host-memory allocation, shader skips, global capability overrides, or speculative mip/stream overrides.
6. Capture 600 seconds with the first two minutes stationary and the next eight minutes on the repeatable Test 6 route. Capture gameplay video at matching scenes.
7. Collect logs, build/source manifests, settings, PresentMon CSV and video. Do not claim a valid 600-second comparison based only on CSV existence or row count; verify the actual timestamps and compare equivalent route segments.
8. Compare frame-time percentiles and hitch frequency, not just average FPS. Review dedicated and shared GPU memory, DXGI budget, residency waits, allocation failures and visual correctness together.

## Promotion gates

Do not call this branch release-ready or delete historical branches until:
- PowerShell scripts have been run successfully on the target Windows machine;
- pinned Rust tests, release build and shader verification pass;
- the launcher passes both a valid matching hash and a deliberately mismatched hash rejection test;
- the 600-second capture is verified and results archive contains the corresponding video;
- gameplay is reviewed on the RX 5500 XT for terrain, reflections/water, fog, hair shadows, indoor lighting and late-session memory/performance.

## Note on repository administration

Branch rename and branch deletion are separate GitHub administrative operations. Keep old refs intact until the promotion gates pass; use GitHub's branch settings/branch page to rename or delete them after review. This avoids destroying the only copy of a test lineage before the new process has been exercised.
