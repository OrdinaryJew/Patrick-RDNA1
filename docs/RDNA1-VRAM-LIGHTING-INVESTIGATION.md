# Patrick RDNA1 investigation — v0.8.8 baseline

Branch: `patrick-rdna1-vram-investigation`
Base: `patrick-vodka-legacy-integration` (pinned Vodka Legacy v0.8.8)
Hardware under test: Radeon RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB system RAM.

## Evidence from the December 17 gameplay capture

The performance overlay in the supplied recording shows approximately:

| Counter | Capture |
| --- | ---: |
| DXGI budget | 6.5 GB |
| VRAM used | 6.3 GB |
| VRAM target | 6.3 GB |
| Alias pool, shared | 1.4 GB |
| Named by no pool | 1.3 GB |
| Texture objects | 991 MB |
| Streamed textures | 858 MB |
| Geometry pieces | 792 MB |
| Title memory copies | 682 MB |
| System RAM shown by overlay | 12.5 GB |
| Shared memory shown by overlay | 2.0 / 15.2 GB |

The exact counter definitions belong to the runtime; do not add these rows together as if they were disjoint allocations. In particular, the alias pool/shared figure may overlap with other accounting categories.

The user reports texture quality is already two steps below maximum and FSR is enabled. Lowering textures again is therefore not the first engineering response.

## What the evidence supports

1. The runtime is at or very near the reported DXGI local-memory budget. This can cause residency pressure and paging even though the card has 8 GB of physical VRAM.
2. The overlay already reports shared GPU memory in use (2.0 GB of a 15.2 GB reported limit). Windows/D3D12 is already using system memory as a fallback/backing resource where applicable. A generic setting to "move VRAM into RAM" is not a safe substitute for a correct residency policy: system-memory access over PCIe is slower, and forcing more resources there can worsen frame time or cause thrashing.
3. The largest visible categories are spread across alias-pool allocations, unpooled allocations, textures/streaming, geometry and title-memory copies. The screenshot alone cannot tell which category is reclaimable, duplicated, pending retirement, or required live.
4. The game is GPU-bound in the capture. VRAM pressure is a credible contributor, but the capture does not prove it is the only cause of the low frame rate.
5. Lighting and shadow defects cannot be corrected by the Patrick WPF launcher. The launcher's build script embeds a precompiled upstream `vodka.exe` runtime package. The Rust source under this Patrick repository is the Victory project tree and is not what `Build-Patrick.ps1` compiles into the downloaded runtime. A real rendering or allocator fix must be made in the matching Vodka Legacy source/integration, rebuilt, and validated on RDNA1.

## Upstream findings relevant to this GPU

- Vodka Legacy's v0.8.8 documentation identifies RDNA1 progressive FPS degradation, memory/residency pressure, remaining lighting/shadow defects, texture/geometry streaming and flicker as unresolved areas.
- Its low-VRAM work already includes capacity-based shadow slabs and memory-budget management. The remaining task is to measure live allocations, reusable slack, pending retirement, residency and system commit rather than blindly reduce a pool or change a budget.
- Its AMD lighting investigation warns against changing the default shader compatibility policy globally. A previous test override caused device removal on RX 5700; AMD users are instructed to retain defaults.
- The documented texture-memory implementation includes sparse-heap compaction and dropping cached resources. Further changes require source-level analysis and reproducible tests.

Relevant upstream references:
- https://github.com/cgz12345/vodka-legacy/blob/v0.8.8/README.md
- https://github.com/cgz12345/vodka-legacy/blob/v0.8.8/docs/rdna1-lighting-followup.md
- https://github.com/cgz12345/vodka-legacy/blob/v0.8.8/docs/amd-rdna1-investigation.md
- https://github.com/cgz12345/vodka-legacy/issues/158
- https://github.com/cgz12345/vodka-legacy/issues/101

## Changes in this Patrick branch

- Added `Collect-Patrick-Diagnostics.ps1` to collect runtime logs/configuration, Windows/GPU driver information and DxDiag output into a reviewable ZIP.
- The collector intentionally excludes the game directory, game assets, saves, shader cache and executable binaries. Review the archive before sharing because logs and DxDiag can contain usernames and local paths.
- No experimental environment variable, memory-budget override, AMD shader override, or forced system-memory policy is enabled. This is deliberate: available evidence does not identify a safe switch, and known AMD shader overrides have caused device removal.

## Next engineering steps

1. Collect a fresh v0.8.8 log/config archive after a repeatable gameplay run.
2. Compare the same route/scene at a fresh launch and after 10–15 minutes. Record native FPS, GPU wait, DXGI budget, process commit and memory-category counters.
3. Inspect the exact v0.8.8 source for alias-pool growth, resource retirement, sparse-heap compaction, streaming budget and title-memory-copy lifetime.
4. For lighting, isolate the affected shader/pass and compare identical indoor/outdoor frames. Preserve the current AMD compatibility defaults until a narrowly scoped shader fix passes offline validation and actual RDNA1 testing.

This branch is an investigation build, not a claim that the performance or lighting bugs are fixed. The new collector is a diagnostics aid only.
