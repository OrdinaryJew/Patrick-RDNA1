# Test 8 branch status and operating decision

Updated: 2026-12-19

## Canonical path

The canonical development candidate is on `patrick-test8`. It reconstructs the pinned Vodka Legacy development candidate from Legacy commit `5df866d324069c4991508f8d14d1492eebae852e` and upstream Vodka 0.8.0 commit `7fc1ea06e380a0159d895c24743615d24f23bcdc`. Test 6 remains the performance and visual comparison baseline. Test 7 remains a documented negative result; do not carry its allocator patch forward.

## Active branch policy

The verified rebuild now lives on `patrick-test8`. Keep `main` and the separate lighting investigation unchanged. [Use the verified package](../README-TEST8.md) to compare against Test 6.

The [Windows build for c1ac9d6b](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140) passed on December 19, 2026. The logs recorded 3,384 passes, 0 failures and 79 ignored tests. Shader verification passed. This optimized build uses 16 code generation units and disables link-time optimization. RX 5500 XT gameplay, FPS and VRAM results remain pending.

## Test policy

1. Reconstruct the pinned source and verify source/tree integrity.
2. Apply the selected visual-quality patch and Test 8 repair patch to the freshly reconstructed candidate.
3. Run the existing Rust test suites, release build and shader validation before installation.
4. Verify the installed executable hash and build ID before launch.
5. Keep the primary profile fixed: Series S, automatic stream/card budgets, full shadows, Test 6 settings including texture detail one level down, FSR and resolution unchanged.
6. Enable `LARP_PS_KEEP_WATERFALL=1` for the RDNA1 primary profile. This setting is supported by the pinned shader translator and participates in shader-cache fingerprinting. Compare with it disabled only as a separate controlled run.
7. Keep GPU timestamp timing disabled for the primary run. Do not add Test 7 allocator changes, forced host-memory allocation, shader skips, global capability overrides or speculative mip/stream overrides.
8. Capture 600 seconds with the first two minutes stationary and the next eight minutes on the repeatable Test 6 route. Record matching gameplay video.
9. Review frame-time percentiles, hitch frequency, dedicated/shared GPU memory, budget pressure and rendering correctness together. A CSV file's existence or row count alone does not validate a 600-second capture.

## Promotion gates

Do not call Test 8 release-ready until:
- the target Windows machine completes the build, Rust tests, release build and shader checks;
- the launcher accepts a matching runtime hash and rejects a mismatched hash;
- a valid 600-second PresentMon capture is reviewed;
- gameplay is reviewed on the RX 5500 XT for terrain, reflections/water, fog, hair shadows, indoor lighting and late-session memory/performance;
- the target is evaluated over the complete repeatable route, not a short FPS peak.

## Known limitations

- The source candidate is based on the pinned 0.8.0 integration; it is not the latest Vodka Legacy head.
- The visual patch is selective and does not claim to resolve every temporal-reflection or indoor-lighting artifact.
- Hardware validation remains separate from the passing Windows test suites.
- No RX 5500 XT gameplay result is available yet. Consistent 20 FPS and reduced VRAM use remain test goals, not established results.
