# Patrick 1.0.2 · Test 38

Test 38 measures where the frame goes and whether Patrick can exclude work before it expands a mesh. The diagnostic also builds local indexed surfaces and tests how well they predict later views of the same route. A stored surface is a candidate until its identity, live transform and inputs are known.

[Previous results](../../docs/development-log.md#test-37-driving-results) · [Implementation](../../docs/development-log.md#test-38-implementation) · [Runtime patch](runtime.patch) · [Package ledger](build.json)

## Run the test

Keep the existing installation, save and SharedCache. Close previous test windows and recording tools such as OBS. Update the existing checkout in Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test38.cmd
~~~

Use **1 → 2 → 2 → 3 → 4**. Return to the menu between launches. All drives use the launcher save copy, native 1920 × 1080, full-rate effects, lighting, shadows, C37 compute settings and the established index cache.

| Menu | What to do | Why |
|---|---|---|
| **1** once | Check the shared cache. Let any work finish. | Reuse compatible shaders and replay history. Game or driver changes, missing records and invalid files can still require preparation. |
| **2** first drive | Follow your usual route, including the road surface, a turn, and the return to a familiar area. | Record real inputs, commands, GPU timing, compute activity, available AMD sensors and local geometry. |
| **2** second drive | Repeat from the same checkpoint. Match speed, camera, lane and route as closely as possible. | Load the previous snapshot and test the same geometry across views and launches. |
| **3** clean candidate | Repeat with early selection and stored replay enabled. | Measure the combined path without detailed probes. |
| **4** clean control | Repeat with those paths disabled. | Compare against the same general compute settings and older topology optimizations. |
| **5** if interrupted | Recover an interrupted drive. | Save usable evidence. A partial drive cannot establish a speedup. |
| **6** | Exit after the final ZIP finishes. | Keep the permanent cache for future tests. |

Each launch still starts the eight-minute capture. At the driving checkpoint press **Ctrl+Shift+1 once** for the separate three-minute manual measurement. **Ctrl+Shift+0** cancels it. Record one manual segment per launch. Keep driving through the end signal. The diagnostic finishes with three low sensor tones and clean timing with two rising tones. Exit the game normally and leave the console open until the Desktop ZIP is ready.

Do not prepare again, clear the cache, change the driver or run another diagnostic between clean drives. Send the two diagnostic and two clean ZIPs. Note the time of any road seams, missing meshes, lighting flashes, shadow changes or motion trails. For confirmation, repeat the clean pair in reverse order using the same cache.

## Read the result

The reports below have a test38- filename prefix. Start with the matching **Manual** row. Session counts also include startup. An empty report or unavailable measurement does not establish a zero cost.

| File | Decision it supports |
|---|---|
| gates.csv and gate-pairs.csv | Check how many proven keys fit the bank and whether the GPU selected the stored or direct-vertex route. Check conflicts and sampled reasons that prevented a complete input key. |
| replay-details.csv and replay-pairs.csv | Separate complete indexed commands, reused attributes with fresh positions, ordinary live commands and the independent payload audits. A complete draw can still have run expansion. |
| road-coverage.csv and road-build.csv | Check how many planar surfaces were created, joined or verified against fresh anchors. RepeatedPerspectiveCandidates ranks likely road-facing surfaces. Identification and occlusion remain unverified. |
| comparison.csv and pairs.csv | Compare elapsed time for the two complete drives and for matching ten-second windows. Positive control minus candidate means the candidate was faster. Look at P99, frames at least 100 ms, VRAM margin and observed skips together. |
| timeline-health.csv and census-health.csv | Check timing coverage, dropped detail, unobserved work, unresolved labels, malformed data and timing reconciliation. |
| timeline.csv, frame-groups.csv and phase-windows.csv | Inspect individual Present intervals, typical and slow frames, and ten-second slices. Track CPU recording, submission, uploads, pipeline waits, memory pressure and sensor context where available. |
| queue-health.csv, queue-frames.csv and queue-windows.csv | Align timestamped graphics and asynchronous compute lists with the CPU counter returned by the driver. Show overlap, gaps after waits and unassigned time. A wait before a gap is a clue. It does not prove the entire gap was blocked. |
| frame-budget.csv and attribution.csv | Check the main-queue breakdown, nested costs, recurring spikes, missing coverage and next probes. |
| compute-inventory.csv and compute-windows.csv | Rank timed programs by queue and measured cost. Compare binding evidence, possible downstream geometry use and proposed experiments. |
| census.csv and dispatch-evidence.csv | See recorded calls by kind, queue and variant, known direct groups, zero groups, unknown indirect work and separate samples of completed GPU activity. |
| compute-bindings.csv and dependencies.csv | Trace sampled reads, writes, subresource ranges, indirect counts, possible overwrites and cross-queue or cross-frame overlap. |

## What qualifies as a skip

**StoredCommandSkips** counts sampled GPU command receipts for a stored vertex and index draw selected before expansion. A fresh input key needs a bounded read-only source, exact constants, layout, shader identity, current build, consistent validated geometry at two distinct observations, a resident matching record and the original one-group count. A conflicting result vetoes reuse. The resolver rejects unsafe or incomplete bindings. The GPU still checks the original count before suppressing expansion and excluding that work from index generation. The draw, shading and remaining scene work still run.

**DirectVertexCommandSkips** counts sampled uses of a live translated vertex path. This path also avoids the mesh expansion workgroup. It runs vertex work and supplies no evidence that a stored road was used. A recorded offer may execute zero work. The diagnostic audits independently check argument buffers. Keep audits separate from the command samples. Never add those populations or multiply a sparse sample count to estimate map coverage.

**ConfirmedKeys** counts consistent input keys in the local journal. **QualifiedKeys** counts the subset with a resident record. **SealedInputs** counts observed eligible sources before admission. **SampledTableOrHeap**, **SampledMutable** and related blockers are sampled rejection examples. They can include direct mesh sources. The journal is scoped by runtime build in each key. Existing Test 37 geometry has no pre-expansion input proofs, so an early stored hit may require more than one diagnostic.

## Local generation and measurement limits

Patrick writes private geometry under PatrickGeometry24 inside SharedCache. The chart builder combines compatible triangle components with exact shared edges, retains winding and non-position attributes, and checks each vertex against a local planar coordinate system. It groups by capture epoch, target set, shader pair and layout. The next diagnostic tests a prior shape against new clip-space anchors. The archive receives only new records, so an identical duplicate can appear in replay evidence without creating another surface. Reports include startup discoveries.

A projected surface lacks a verified world-space identity, instance transform, detail level and visibility history. Test 38 keeps these generated surfaces out of the draw selector. The independent exact-input path can draw a stored result without knowing its semantic name. Test depth, shadows, reflections and motion visually before interpreting the speed difference.

The old proof file stays read-only. The extended archive is bounded at 320 MiB and 32,768 rows, with up to 64 MiB per diagnostic. The input journal is limited to 8 MiB, the planar store to 16 MiB and 4,096 meshes, and the resident bank to 24 MiB and 2,048 entries. Clean modes do not teach the cache. Local geometry and source bytes stay out of the Desktop ZIP.

The timing reports keep CPU work, GPU queues and presentation on separate clocks and show their overlap. Program totals cover timed intervals. Recorded dispatch counts follow the native marker poll, which can lag the manual hotkey. A timed stretch may combine several calls. Driver clock pairs and list envelopes cannot identify an exact blocking fence, simulation work outside the runtime, individual copy-queue duration, occupancy or cache misses. The diagnostic records sensor readings when available. The three profiles require no separate hardware trace. Use repeat clean runs for performance claims.
