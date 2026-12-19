# Development Workflow

## Branch and baseline policy

- `main` is the stable repository integration branch.
- `patrick-lighting-vram-optimization` is the historical Test 6 baseline branch. Do not rewrite it; use it as the reference for controlled comparisons.
- `patrick-test8` is the single canonical active Test 8 candidate.
- `patrick-test8-render-memory-correctness` is a preserved pre-consolidation snapshot.
- `patrick-test8-lumegx-rdna1` is a separate alternative runtime research branch, not part of the Vodka Test 8 binary.
- `patrick-test7-memory-residency` is a retained negative experiment.
- Keep experiments on descriptive branches. Do not delete historical branches or rewrite shared history without an explicit decision.

## Experiment lifecycle

1. **Define:** write a hypothesis, target symptom, one principal variable, fixed controls, success criteria and rollback.
2. **Inspect:** review the exact source version, upstream patch history, license, call sites and existing tests. Do not stack allocator changes based on titles or PR descriptions alone.
3. **Baseline:** identify the last known-good branch, runtime hash, driver, game build, save/route, cache state and settings.
4. **Implement:** make a narrow change. Keep diagnostics separate from behavior changes. Preserve full visual quality unless the experiment explicitly tests a quality setting.
5. **Validate source:** run patch applicability checks, focused unit tests, relevant workspace tests, release build and artifact/shader verification. Record exact commands and counts.
6. **Install safely:** back up the prior runtime and settings. Verify installed file size/hash and retain rollback instructions.
7. **Gameplay validate:** launch on the target RX 5500 XT. Capture logs, manifest, PresentMon and matching video. A successful build or install does not count as gameplay validation.
8. **Analyze:** compare matched time windows and scenes; report performance, memory, rendering quality, regressions and confounders.
9. **Decide:** Keep / Revert / Investigate / Pending. Update the individual test report, benchmark index and development log.
10. **Integrate:** only merge a candidate after source review and target-hardware validation. Keep a reproducible branch/commit reference.

## Controlled benchmark requirements

Record at minimum:

- Patrick branch and commit; upstream source pins; runtime executable size and SHA-256.
- GPU, driver, CPU, RAM, Windows and game build.
- Effective console profile, output resolution, FSR mode/sharpness, texture detail, shadows and other relevant graphics settings.
- Stream/card budgets and all non-default environment flags.
- Save/checkpoint, route, camera, scene, capture start/end, cache state and warm-up policy.
- PresentMon version/command and runtime instrumentation flags.
- FPS/frame-time distributions and per-minute trend; GPU busy/time/wait; CPU busy/wait.
- Dedicated/shared memory against the current DXGI budget, pool sizes, residency, copy/move/no-room counters.
- Visual checks for terrain, lighting, shadows, reflections, geometry, hair/tile shadows and texture detail.

## Evidence and reporting

- Maintain one report per numbered test under `docs/benchmarks/`.
- Maintain [the benchmark index](benchmarks/README.md).
- Use explicit labels: planned, source-tested, built, installed, launched, gameplay-tested, measured, rejected.
- Mark approximate/transcribed values and missing raw artifacts. Never invent a metric or claim a controlled comparison when settings differ.
- Keep raw game footage, game files, saves, proprietary assets and unredacted logs outside Git. Review/sanitize archives before sharing.
- Update [Development Log](development-log.md) after meaningful work.

## Build and test

Use the commands in the active branch's builder/README. The repository CI workflow is the source of truth for workspace checks. Run focused tests for touched crates and serialized GPU tests where required. A successful compile does not prove shader correctness or performance on the target GPU.

## Review and rollback

Review correctness, source lineage, patch scope, unintended side effects, compatibility, tests, visual quality and asset-policy compliance. Keep a pre-install runtime backup and known-good Test 6 settings. If a candidate fails, restore the prior runtime and record the failure rather than silently editing settings or deleting evidence.
