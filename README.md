# Patrick-RDNA1

**[Test 16 RC2 — second release validation guide](README-TEST16.md)**

On `patrick-test16`, stage the newly pinned RC2 candidate, warm up, then run Release at 1664 × 936. Automatic eight-minute opening benchmark, optional five-minute captures. Reference retains the tested RC1 memory policy. [RC2 hardware review and merge gate](docs/TEST-16-RC2.md) · [Engineering notes](docs/TEST-16-RELEASE.md) · [Test 15 reference](README-TEST15.md). No stable release is implied until hardware validation passes.

Patrick-RDNA1 is an experimental RDNA1-focused derivative built substantially on **VODKA NoMesh** (now continued as **Vodka Legacy**), which itself builds on **VODKA** and **LARP**. The NoMesh legacy-GPU compatibility work was created and is maintained by **cgz12345**. Patrick incorporates and packages this community work; it is not a from-scratch implementation of the compatibility runtime or mesh-shader emulation. It is not a from-scratch implementation of an Xbox Series compatibility layer. Most of the underlying runtime, graphics, shader-translation, and compatibility work was created by the upstream developers and contributors credited below.

The project builds on that foundation with the goal of improving compatibility and rendering correctness on AMD RDNA1 hardware. Our aim is to understand, preserve, test, and improve what these developers have already made—not to claim their work as our own. Where code or techniques have been adapted through an intermediate fork, that lineage is identified in the credits.

This project sits in a lineage that includes [VIctory](https://github.com/Marvisak/VIctory), the original Xbox Series compatibility layer; [LARP](https://github.com/larpcity/larp), a community continuation of that work; and [VODKA](https://github.com/skuza-oss/vodka), a performance-focused LARP fork.

This fork investigates compatibility and rendering correctness on AMD RDNA1 hardware. Its shader work includes translating supported console shader workloads into host-compatible DXIL and investigating mesh-shader execution paths.

The project is experimental. Hardware, driver, runtime, and workload support varies, and successful shader translation does not by itself establish visual correctness.

## Credits and upstream contributions

This project would not exist without the work of the developers and contributors behind these projects. The descriptions below distinguish the original foundations from later adaptations; they are not claims that every upstream feature is present or enabled in every Patrick-RDNA1 build.

- **[VIctory](https://github.com/Marvisak/VIctory) — Marvisak and contributors.** VIctory established the original Xbox Series compatibility layer and the core architecture on which the later projects build, including the loader, runtime services, Direct3D 12 backend, and shader-recompiler foundation.
- **[LARP](https://github.com/larpcity/larp) — LarpCity and its contributors.** LARP continued the VIctory-based compatibility layer. Its work provides a major part of the runtime and graphics foundation inherited by later forks. LARP and its contributors also developed and integrated compatibility, rendering, shader, resource-management, and performance improvements that this project builds upon.
- **[VODKA](https://github.com/skuza-oss/vodka) — skuza and contributors.** VODKA is a performance-focused fork of LARP. Its upstream work includes improvements to the Windows D3D12 compatibility layer, runtime performance, VRAM behavior, resource handling, shader translation, and launcher/build infrastructure. Selected VODKA-derived techniques carried through the legacy compatibility work include the BCPack AVX2 decoder and differential-test ideas, descriptor-range filtering, resource publication, upload planning, and related optimizer techniques.
- **[VODKA NoMesh / Vodka Legacy](https://github.com/cgz12345/vodka-legacy) — created and maintained by cgz12345, with community contributors.** This is the most direct foundation for Patrick's legacy-GPU compatibility path. The project was originally known as VODKA NoMesh (and earlier as `larp-nomesh-patch`) and is now continued as Vodka Legacy. Its central contribution is translating mesh-shader work into compute and raster passes for Direct3D 12 GPUs without native mesh-shader support, alongside compatibility paths for missing barycentrics and non-ray-tracing hardware. Patrick builds on and packages this work; credit for the original NoMesh implementation and its ongoing development belongs to cgz12345 and its contributors.

The project names above link to their respective repositories. Please visit those repositories to see their full contributor histories, releases, issue discussions, licenses, and original work. Credit is due to the upstream maintainers and to the many individual contributors whose code, testing, debugging, and documentation made these projects possible.

Patrick-RDNA1's own work is the Patrick launcher, packaging/bootstrapper, integration, and any separately identified modifications and RDNA1 testing performed in this repository. The underlying VODKA NoMesh/Vodka Legacy compatibility implementation and its upstream foundations remain the work of their respective authors and contributors. We will continue to distinguish inherited work from our own modifications as the project develops.

## Project focus

- Improve compatibility with AMD RDNA1-class GPUs.
- Investigate shader translation and DXIL validation.
- Preserve mesh vertex outputs, indices, primitive behavior, and shader-stage interfaces.
- Diagnose rendering correctness separately from runtime, driver, and resource-management issues.
- Measure performance with reproducible scenes and settings.
- Keep experiments isolated, testable, and documented.

## Repository layout

| Path | Purpose |
|---|---|
| `apps/victory/` | Command-line application, translation, and diagnostics |
| `crates/victory-shader/` | Shader parsing, lowering, and DXIL emission |
| `crates/victory-gpu/` | GPU runtime and rendering integration |
| `crates/victory-core/` | Shared configuration, logging, and policy support |
| `crates/victory-formats/` | Supported data-format implementations |
| `docs/` | Architecture, policies, and development notes |
| `xtask/` | Repository maintenance and policy tasks |
| `launcher/` | Windows launcher source |

For the upstream/fork background and the current project status, see [the fork README](docs/UPSTREAM-FORK-README.md). For the overall system design, see [Architecture](docs/architecture.md). For the complete numbered hardware-test history, see the [Benchmark Index](docs/benchmarks/README.md).

## Build environment

The project targets Windows and uses Rust with Direct3D 12 components. Install the Rust toolchain specified by `rust-toolchain.toml` and use the repository's Windows build environment.

The CI workflow is the source of truth for automated checks. The current workflow includes:

```powershell
cargo build --workspace --locked
cargo clippy --workspace --all-targets --locked -- -D warnings
cargo test --workspace --locked --exclude victory-gpu
cargo test -p victory-gpu --locked -- --test-threads=1
```

See [`.github/workflows/ci.yml`](.github/workflows/ci.yml) for the exact workflow and platform requirements. GPU tests have separate execution requirements; a successful compile is not proof of rendering correctness.

## Mesh translation research

The mesh translation investigation is documented in [Mesh Translation](docs/mesh-translation.md).

The implementation has distinct host mesh-shader and compute-based translation paths. The compute fallback uses generated vertex/index buffers and a generated vertex shader to feed the host graphics pipeline. These paths have different capabilities and constraints; see the implementation comments in `crates/victory-shader/src/emit/`.

## Development

Experimental work belongs on descriptive feature branches, not directly on `main`.

**Development and testing dashboard:** [Development](docs/development.md) — a consolidated Test 1–8 history, benchmark/FPS summary, current Test 8 status, and links to the detailed reports.

- [Benchmark Index](docs/benchmarks/README.md) — authoritative numbered hardware-test index.
- [Development Workflow](docs/development-workflow.md) — branch, review and testing process.
- [Development Log](docs/development-log.md) — chronological development history.
- [Test 8 plan](docs/TEST-8-RENDER-MEMORY-PLAN.md) — source pins, selected patches, exclusions and validation protocol.

## Asset and data policy

**Do not commit proprietary game files, extracted assets, shader dumps, screenshots, or other restricted game data.** User-supplied game files and derived data must remain outside the repository.

Read [Asset Policy](docs/asset-policy.md) before adding files or fixtures. Run the repository policy check before committing:

```powershell
cargo xtask policy
```

The pre-commit hook also runs the policy check when installed. The asset policy is authoritative; `.gitignore` is only a convenience and is not a substitute for the policy check.

## Current status and limitations

This is an active research fork, not a claim of complete RDNA1 or mesh-shader support. The supported instruction set and runtime behavior must be verified against the current source, tests, and real hardware. Rendering changes should include a reproducible test description and measured results where possible.


## Test 8 comparison baseline

The Test 8 baseline is the pinned Vodka Legacy 0.8.0 development integration on [`patrick-test8`](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/patrick-test8). Test 6 is the comparison baseline; the failed Test 7 allocator experiment is excluded.

- [Set up automatically, warm up, benchmark and collect results](README-TEST8.md) using [`Test8.ps1`](Test8.ps1)
- [Build from source](Build-Patrick-Test8.ps1)
- Run: [`Run-Patrick-Test8.ps1`](Run-Patrick-Test8.ps1)
- Collect: [`Collect-Patrick-Test8Results.ps1`](Collect-Patrick-Test8Results.ps1)
- Technical plan and patch selection: [`docs/TEST-8-RENDER-MEMORY-PLAN.md`](docs/TEST-8-RENDER-MEMORY-PLAN.md)
- Test 6 comparison baseline: [`docs/benchmarks/2026-12-19-test-6-baseline-for-test-8.md`](docs/benchmarks/2026-12-19-test-6-baseline-for-test-8.md)

The separate LumeGX-RDNA1 1.0.8 project was reviewed as an alternative reference runtime. It is not merged into this candidate: it has a different runtime lineage, launch/build assumptions, memory policy and cache behavior. Its findings are documented in the Test 8 plan, but combining its implementation with Vodka Legacy would not be a safe or interpretable test.

The [Windows build for c1ac9d6b](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140) passed on December 19, 2026. The logs recorded 3,384 passes, 0 failures and 79 ignored tests. Shader verification passed. This optimized build uses 16 code generation units and disables link-time optimization. See the Test 9 investigation for the partial Test 8 benchmark. Passing source tests and building the executable do not establish RX 5500 XT gameplay, visual correctness, VRAM improvement, or higher FPS. The run profile enables the RDNA1 pixel-shader waterfall-preservation switch; see [Test 8 instructions](README-TEST8.md).


## Current development status

- [Test 15](README-TEST15.md) targets memory headroom and mesh cost. Target-card results are pending.
- [Test 14](README-TEST14.md) still exceeded the sampled local budget in all eight profiles.
- [Test 9](README-TEST9.md) and [Test 8](README-TEST8.md) remain available for historical comparisons.
- **Benchmark history:** [Tests 1–9 index](docs/benchmarks/README.md).

A successful source test, release build, or runtime installation is not evidence of gameplay compatibility or improved performance. Test reports distinguish these milestones and preserve negative results.
