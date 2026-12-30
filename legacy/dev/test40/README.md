# Patrick 1.0.2 · Test 40

**Can guarded arithmetic bring the cost of eight compute shaders down at native 1920 × 1080?** The two clean drives change one setting. They share full-rate effects, lighting, shadows, texture handling, the indexed geometry bank and the guarded direct vertex path. Run both, even if the first one feels unchanged.

[Previous measurements](../../docs/development-log.md#test-39-driving-results) · [Implementation](../../docs/development-log.md#test-40-implementation) · [Native changes](runtime.patch) · [Package identity](build.json)

## Update and run

Close older test windows. Keep the existing Patrick installation, save and SharedCache. Use the same graphics driver and close OBS and other recording tools. Open Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test40.cmd
~~~

Check for Test 40 and build `204ea0da081b` in the banner. Use **1 → 2 → 2 → 3 → 4**. Each drive gets its own launch and Desktop ZIP.

| Menu | Action | Purpose |
|---|---|---|
| **1** | Prepare once and let the menu return. | Verify the download and shared cache. A valid Test 38 or Test 39 receipt allows a targeted refresh of eight programs and newly recorded or changed entries. Missing history, damage or changed inputs can require a broader repair. |
| **2** | Run the usual route from the saved checkpoint. Include the dense starting area, a familiar road, a turn and the return. | Observe the new compute path, texture uploads, actual draw selection and geometry inputs. Keep the camera in the usual driving view. |
| **2** | Launch again with the same save and follow the same route. | Check how many previously matched records reach the GPU and are drawn again. The second drive also checks repeatability of the GPU measurements. |
| **3** | Run a clean candidate drive. | Use the Test 40 compute changes with minimal instrumentation. |
| **4** | Run a clean control drive. | Use the Test 38 reference compiler with the same Test 40 renderer. The second clean ZIP contains the comparison when both runs qualify. |
| **5** | Recover an interrupted drive if needed. | Preserve useful data. Repeat an incomplete performance drive. |
| **6** | Exit after packaging. | Leave the cache in place. |

The first eight minutes record automatically. At the same checkpoint in **each** drive press **Ctrl+Shift+1** once for a three-minute manual segment. **Ctrl+Shift+0** cancels the manual segment. Drive through the finish signal. Wait for three low tones on diagnostics or two rising tones on clean runs, then exit the game normally. Keep the console open until the ZIP appears on the Desktop and the menu returns.

Keep both clean runs together. Do not reprepare, clear the cache or run another diagnostic between them. Match lane, speed, direction and camera as closely as traffic allows. Send all four ZIPs and note when and where any lighting flashes, road seams, missing surfaces or large stalls occur. No manual object markers, game files or private cache uploads are needed.

If a second manual segment was accidental, keep the ZIP. Patrick compares a single qualifying drive even if another recording has incomplete workload coverage. If two recordings qualify, repeat that profile with just one recording. The stall report keeps separate results per segment. If either drive compiled pipelines, the comparison prints the timings and requests a warm repeat before judging the 10 ms goal. A second diagnostic can change residency, so complete both diagnostics before starting the clean pair.

## How to read the results

Reports below use the prefix `test40-`. The menu labels the actual compute selection in the launch output. In `active-profile.txt`, `Compute40` identifies the clean arm. Both clean drives use `Rendering40=Candidate`.

| Reports | What they establish |
|---|---|
| `comparison.csv`, `pairs.csv` | Control minus candidate in milliseconds. Positive means faster with new compute. Check full-drive and matched means, median, count of faster windows, P99, frames at least 100 ms and minimum headroom. At least nine of 18 windows must match within 10% of control mesh demand to judge the 10 ms goal. A complete run, matching cache and geometry identities, sampled local work and a changed runtime shader variant are required for a positive finding. |
| `specialization-*.csv`, `kernel-details.csv` | Separate compiler observations from the shader bytes selected by the runtime and time measured per program. A warm cache can select a shader without a new compiler event. A bytecode difference alone cannot establish GPU speed. |
| `frame-budget.csv`, `draw-budget.csv`, `compute-inventory.csv` | Locate expensive programs, grouped ordinary draws and mesh phases. Fast and slow windows use timed-frame weights. A batch label may cover multiple draws. Keep asynchronous work separate from main-queue elapsed time. |
| `compact.csv` | Count CPU uploads avoided, omitted header bytes and reasons for global barriers. Diagnostic launches retain the full headers for inspection. These counts do not measure time saved. |
| `residency.csv`, `lanes.csv`, `lane-histogram.csv` | Compare the number of verified rows selected for upload, actual uses of those rows and the vertex words that change across repeated observations. The optional priority file stores opaque record IDs and checksums locally. Its maximum size is 4.25 MiB. |
| `stalls.csv`, `stall-events.csv` | Inspect GPU busy time, GPU wait time and pipeline builds for intervals of 150 ms or more, including ineligible extra captures. Aggregate CPU worker time can exceed elapsed time. |
| `streaming*.csv` | Compare texture submission counters with long Present intervals. Diagnostic runs also split CPU work into ten stages. Overlapping CPU and GPU time cannot be added to find the frame cost. |
| `gates.csv`, `gate-pairs.csv`, `replay-details.csv` | Read the manual row separately from the full session. **StoredCommandSkips** counts sampled stored draws selected before expansion. **DirectVertexCommandSkips** uses a live vertex shader. Full or attribute reuse after expansion is a separate result. |
| `descriptors.csv`, `descriptor-pairs.csv`, `descriptor-sites.csv` | Check whether repeated input sets predict later positions, attributes and topology. Incomplete input records and contradictions stay out of the replay decision. |
| `road-build.csv`, `road-coverage.csv` | Check cross-drive surface matches. Moving perspective matches require shifts of at least eight pixels in two projected anchors. This signal cannot establish road identity or visibility. Geometry stays local. |

The two clean modes share the rendering changes, so only the arithmetic trial is isolated. A successful stored skip, an increase in direct vertex coverage and a faster drive answer different questions. Repeat any apparent improvement with the order of the two clean drives reversed before drawing a release conclusion.
