# Mesh Translation: Architecture and Research Plan

## Purpose

This document describes the mesh-shader translation work in Patrick-RDNA1.

The goal is to improve the correctness, compatibility, and performance of mesh workloads across the host execution paths available to the project. The investigation must distinguish shader translation errors from runtime, driver, resource-binding, and hardware limitations.

## Two execution paths

The repository contains mesh-shader support for a host mesh pipeline, as well as a compute-based mesh translation path. These paths must not be treated as interchangeable.

### Host mesh-shader path

Where supported, the translated mesh shader is emitted as a host mesh shader and used in a mesh pipeline. The implementation and its documented limitations are described in `crates/victory-shader/src/emit/mod.rs`.

### Compute-based fallback path

The compute-based path translates a mesh program into compute work for hosts where the native mesh-shader path is unavailable or unsuitable.

The compute translation writes mesh vertex data and generated indices into buffers. A generated vertex shader then reads those buffers and supplies the outputs expected by the downstream graphics pipeline.

Relevant implementation areas include:

- `crates/victory-shader/src/emit/lower.rs`
- `crates/victory-shader/src/emit/mesh_vs.rs`
- `crates/victory-shader/src/emit/mod.rs`
- GPU draw and pipeline integration in `crates/victory-gpu/`

The exact dispatch, buffer binding, synchronization, and draw behavior must be verified against the current runtime implementation before changing it.

## Compute fallback data flow

1. The original mesh program is parsed and translated.
2. The translated compute program executes the mesh workload.
3. Vertex outputs are written to the mesh vertex buffer.
4. Triangle indices are written to the mesh index buffer.
5. A generated vertex shader reads the index and vertex buffers.
6. The host graphics pipeline draws the generated geometry.
7. The downstream pixel shader receives the vertex outputs exposed by the generated vertex shader.

The generated vertex shader must preserve the output signature expected by the downstream shader stage. The implementation currently checks that the mesh vertex signature's dword count agrees with the compute translation.

## Important correctness areas

### Vertex output layout

Verify that register rows, component offsets, and vertex strides agree between compute output generation and vertex shader reads.

A mismatch can produce malformed positions, incorrect attributes, or apparently missing geometry.

### Index generation

Verify that generated indices refer to the correct vertices and that the draw uses the intended index format and count.

Incorrect indexing can produce distorted geometry or invalid triangles.

### Primitive output

Verify triangle ordering, winding, and any supported primitive metadata.

Incorrect winding or culling behavior can make otherwise valid geometry disappear.

### Vertex attributes and signatures

Verify that output semantics, register indices, component types, and interpolation behavior remain compatible with the downstream pixel shader.

Position correctness alone is not sufficient: texture coordinates, normals, colors, and other interpolants must also be preserved.

### Synchronization and resource visibility

Verify that compute writes are visible to subsequent graphics work under the actual command submission and resource-binding model.

Resource state, UAV ordering, barriers, and command submission behavior must be investigated in the runtime implementation. Do not remove synchronization as a performance optimization without evidence that the required ordering is preserved.

### Dispatch and bounds

Verify group dimensions, per-group output offsets, maximum vertex and primitive counts, and buffer capacity.

The compute fallback must not assume that every mesh workload uses the same output size.

## Diagnostic approach

When investigating a rendering problem, record:

- GPU model and driver version.
- Runtime and translator revision.
- Relevant translation settings.
- Shader or program identifier when available.
- Scene and reproducible camera position.
- Observed rendering problem.
- Resolution and graphics settings.
- FPS and frame-time behavior.
- Relevant logs or validation output.

Classify symptoms before changing code:

| Symptom | Areas to investigate |
|---|---|
| Missing geometry | Dispatch, output counts, indices, culling |
| Distorted geometry | Vertex layout, stride, index generation |
| Incorrect textures | UVs, interpolants, signatures |
| Incorrect lighting | Normals, interpolation, pixel inputs |
| Flickering geometry | Synchronization, bounds, buffer reuse |
| Low performance | Dispatch overhead, memory traffic, shader work |
| Crashes or device removal | Invalid resources, shader validation, GPU execution |

These are investigation directions, not diagnoses.

## Experimental rules

- Change one logical behavior at a time.
- Keep the existing working runtime unchanged.
- Preserve reproducible baseline footage and performance measurements outside the repository.
- Add tests for buffer layout, indexing, and signature behavior where practical.
- Run the existing CI checks.
- Record the exact commit used for each gameplay test.
- Do not claim a rendering fix without runtime evidence.

## Current research priorities

1. Establish a reproducible visual and performance baseline.
2. Identify which rendering symptoms originate in mesh translation.
3. Trace the affected code path from translation through GPU execution.
4. Add focused tests around the suspected behavior.
5. Implement the smallest isolated correction.
6. Compare the result against the baseline.
7. Record findings and decide whether to keep or revert the change.

## Scope and limitations

This document describes the research plan, not a claim that every mesh feature is currently supported.

The implementation's actual capabilities must be checked in source code and tests. Unsupported features should be documented explicitly rather than silently approximated.
