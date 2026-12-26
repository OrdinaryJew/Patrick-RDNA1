# Patrick 1.0.2 Test 24

Test 24 asks two questions. Can Patrick replace an entire mesh dispatch with locally prepared vertex and index data? How much time does the local path save on the same drive? A saved file, a page match and a skipped dispatch are three different results.

## Before starting

Use the same installed Patrick 1.0.1, game, save and driver as Test 23. The harness copies your launcher save into an isolated run directory. Leave the Test 23 cache in place. **After a verified migration, Patrick can remove the whole local Test 23 folder, including its run copies.** Recover any unfinished report there first. Desktop ZIPs and the launcher save are separate.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Switch failed' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed' }
.\Patrick-Test24.cmd
```

## Recommended order

Use the same route and camera, with OBS closed. Keep native 1920×1080, frame generation off and the same graphics settings for every pass. The automatic opening capture remains eight minutes. Record **one** three-minute driving segment with **Ctrl+Shift+1** at the same checkpoint on each pass. Let it finish. Ctrl+Shift+0 cancels an active guide or capture. Exit normally and leave the reporting windows open until each Desktop ZIP is finished.

| Menu | Purpose | What to do |
|---|---|---|
| **1** | Prepare once | Allow migration and shader repair to finish. An empty geometry archive here is normal on the first run. |
| **7** | Guided diagnostic and discovery | Drive the benchmark. After it finishes, park by a guardrail. Face the road and press **Ctrl+Shift+G**. One high tone means road, two mean guardrail and three mean a view away from both. Hold each view for six seconds. The lower tone confirms the marker. Repeat once from a different angle if convenient. |
| **4** | Check the generated pages with GPU timings and AMD sensors | Starting the next drive automatically compiles the private observations. Use the same route and start the manual segment promptly after entering gameplay. Leave the game open for the full five-minute telemetry window. RGP is disabled in the menu for stability. |
| **3** | Clean with static geometry enabled | Drive the same benchmark. Avoid extra markers, overlays and changes to the camera. |
| **6** | Clean with static geometry disabled | Repeat immediately. This keeps pipeline replay and the earlier generated shader layouts. It disables the new page and full dispatch paths together. |

Option **2** is the ordinary diagnostic drive if the guide is impractical. You can mark road, guardrail and reference manually with **Ctrl+Shift+7**, **8** and **9**. Option **5** recovers interrupted reports. An incomplete drive can supply evidence but cannot establish a speedup. Option **8** exits.

Send the four Desktop ZIPs. Keep the private geometry folder on your PC. If results are close, repeat the two Clean drives in reverse order before treating a small delta as an improvement.

## Read the result

The report prints the comparison after the second Clean pass. Look for these files in the ZIPs.

| File | What it measures |
|---|---|
| `patrick-bake24.csv` | Observations compiled at the beginning of this run, pending and conflicting keys, topology-only records, archive size and elapsed time. A warm launch can retain the previous compiler receipt. |
| `test24-replay.csv` | How many direct mesh dispatches were actually bypassed, eligible single groups, misses, logical bytes avoided and first-group page matches. A blank value means the evidence did not pass validation. |
| `test24-pages.csv` | Per-shader-pair sample coverage in timing runs. FullPageMatches counts complete index pages, including culling checks. The vertex work for those samples still ran. |
| `test24-local-comparison.csv` | Frame-weighted means over matched 10-second windows in this build. EstimatedSavedMs equals Local Off minus Clean. Positive is faster with static enabled. Read MatchedWindows and FasterCleanWindows alongside it. |
| `test24-local-pairs.csv` | The individual matched sections. Each section is used once. Mesh items and batches must be within 5%, indexed draws within 7.5%. Traffic remains uncontrolled. |
| `test24-sources.csv` and `test24-objects.csv` | Root and descriptor observations, changing inputs, relocations, unknown ranges and view correlations. A marker cannot establish an object identity. |
| `test24-compute.csv` and `test24-compute-summary.csv` | General compute costs, dependency evidence, changes and recommended follow-up. Categories overlap. A program's entire time is an upper bound on possible savings for that program. |

## How the local path works

1. The existing shader scan identifies compatible shader pairs. It cannot identify every static object in a streamed world. Detailed captures read the first group of selected ordered draws after the GPU fence completes. Patrick checks all 384 index entries against the packed triangles and finite positions. Empty or invalid observations do not enter the compiler.
2. Preparation and the start of each drive consume new local observations. The CPU generates a 16-bit index buffer and retains the captured vertex record. The active archive is capped at 64 MiB. Repeated input keys with inconsistent output are blocked. A new geometry observation does not require a new full shader scan.
3. The runtime independently checks archive bounds, record checksums, positions and every index. At most two recurring index pages are compiled into the ordered index shaders. Every contributing lane must agree on the same full page and every referenced position must still be usable. Other groups run the generic path.
4. Full vertex and index replay requires a single direct group, an exact program, layout and constant key, no external inputs or stores, and identical outputs across distinct observations. Up to 16 MiB of these records can be bound from an immutable upload buffer. Only this path skips both mesh emulation and index generation. It retains current raster, materials, lighting and draw order.
5. Indirect draws and draws with external data still require live mesh compute. A road can be physically stationary while its translated vertices change with camera, clipping, level of detail or lighting. Test 24 does not extract a complete map, identify assets by name or measure a percentage of the world replaced.

Study files, program keys, vertex data and PC index buffers stay in the local cache under `PatrickGeometry24`. The reporting paths export aggregate evidence and opaque identifiers. The active cache and comparison history belong to this test. No game content is distributed with the build.
