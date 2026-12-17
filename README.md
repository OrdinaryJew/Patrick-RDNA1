# Patrick-RDNA1

Patrick-RDNA1 is a work-in-progress fork of [VIctory](https://github.com/Marvisak/VIctory), a Windows compatibility layer for running Xbox Series titles from files supplied by the user.

This fork investigates compatibility and rendering correctness on AMD RDNA1 hardware. Its shader work includes translating supported console shader workloads into host-compatible DXIL and investigating mesh-shader execution paths.

The project is experimental. Hardware, driver, runtime, and workload support varies, and successful shader translation does not by itself establish visual correctness.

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

For the upstream/fork background and the current project status, see [the fork README](docs/UPSTREAM-FORK-README.md). For the overall system design, see [Architecture](docs/architecture.md).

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

Experimental work belongs on descriptive feature branches, not directly on `main`. See [Development Workflow](docs/development-workflow.md) for the review and testing process, and [Development Log](docs/development-log.md) for experiment history.

## Asset and data policy

**Do not commit proprietary game files, extracted assets, shader dumps, screenshots, or other restricted game data.** User-supplied game files and derived data must remain outside the repository.

Read [Asset Policy](docs/asset-policy.md) before adding files or fixtures. Run the repository policy check before committing:

```powershell
cargo xtask policy
```

The pre-commit hook also runs the policy check when installed. The asset policy is authoritative; `.gitignore` is only a convenience and is not a substitute for the policy check.

## Current status and limitations

This is an active research fork, not a claim of complete RDNA1 or mesh-shader support. The supported instruction set and runtime behavior must be verified against the current source, tests, and real hardware. Rendering changes should include a reproducible test description and measured results where possible.
