# Patrick 1.0.2 Test 37

**Can a stored mesh supply an actual indexed draw on a repeat drive, and does the whole frame get faster?** The first scene to investigate is the road ahead of the car. Test 37 records evidence for each part of that question separately. A shader pair can draw multiple kinds of objects. Patrick cannot identify a particular road from its shader ID alone.

[Driving evidence](../../docs/development-log.md#test-36-driving-results) · [Implementation](../../docs/development-log.md#test-37-implementation) · [Runtime changes](runtime.patch)

## Run a repeatable route

Keep your existing 1.0.1 installation, save and SharedCache. Close older Patrick windows and OBS. In PowerShell run

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test37.cmd
```

| Order | Menu | Purpose |
|---|---|---|
| 1 | **1** once | Prepare the changed compiler targets and any missing records. Let the cache check finish. Keep the cache between runs. |
| 2 | **2** | Drive from your usual checkpoint with the road visible in the lower center of the screen. This diagnostic learns new geometry. Exit normally to finish the run. |
| 3 | **2** again | Reload the same save and repeat the same route. The new process loads the previous drive's geometry and compares actual draws with stored data. |
| 4 | **3** | Clean candidate, stored vertex and index selection enabled. |
| 5 | **4** | Clean control, the new selection disabled. This uses the same compute changes, ordered index trimming, lighting, shadows and earlier topology reuse. |
| Recovery | **5** | Collect an interrupted run. Partial data cannot establish a speedup. |
| Finish | **6** | Exit. |

On every drive press **Ctrl+Shift+1** once at the same starting point. Drive for the full three minutes. **Ctrl+Shift+0** cancels. Keep camera, direction and speed as consistent as possible. Avoid menus, collisions and shortcuts during the timed stretch. Let diagnostics finish the sensor window, signaled by three low tones. In clean runs wait for the two rising tones. The automatic opening capture is separate.

Exit normally after each drive. Leave the console open until it finishes the Desktop ZIP. Do not prepare again or run another diagnostic between the two clean tests. A second clean pair in reverse order helps rule out warm-up and traffic variation. Return the two diagnostic and two clean ZIPs. Include any visual changes with approximate seconds from the manual start. Keep the geometry, shader cache, game files and save on your PC.

## Read the evidence

| Report | What to look for |
|---|---|
| `test37-road-candidates.csv` | Look for **PriorBroadReplayKeys** on the second diagnostic. These are distinct records in a supported layout with the same ordered triangles and non-position attributes on separate launches. Both observations must cover a broad lower-center area with changing perspective. Shadows, other surfaces and decals may also qualify. This ranking never controls drawing. |
| `test37-replay-details.csv` and `test37-replay-pairs.csv` | Check the manual segment. **Full** uses stored vertices and indices. **Attributes** uses stored indices and attributes with current positions. **Live** retains existing rendering. **Reference** samples the control. An empty draw has no visible workload. Invalid samples block claims. |
| `test37-comparison.csv` and `test37-pairs.csv` | Compare the two eligible clean drives. Positive control minus candidate milliseconds means the candidate was faster. Look for agreement across comparable windows and repeated drives. |
| `test37-source-*.csv` and `test37-word-details.csv` | Identify changing input blocks and which vertex attributes repeat for a given topology. Session ordinals cannot identify an object across launches. |
| `test37-compute-*.csv` | Compiler decisions and runtime selections for the two high-cost compute programs. Both clean drives use this compiler. Their difference cannot establish the independent compute gain. |

The new path still executes mesh expansion to validate the result. The GPU can then select the stored buffers for an eligible draw. A complete stored draw does **not** mean that expansion was skipped. The next step toward a real skip needs verified source bytes, instance parameters, indirect counts and every input that can affect output. Zero qualifying matches is a valid result.

The road report starts from new records appended by a diagnostic, including startup. It compares them with earlier Test 37 records on the same PC. A repeat within a drive does not count. Exact duplicates need no new record and can appear in the draw report without a corresponding new road candidate. Multiple objects can share a shader pair, so timing for the whole pair is context only.

Command samples are sparse and counted after the list fence. Payload validation is a separate diagnostic check of the original output against the selected stored records. Neither count measures a percentage of the map. An older private depth draw only proves that the format can be read. A clean timing claim needs active candidate samples, reference samples, compatible frozen geometry snapshots and matching route demand. Differences include all validation, memory and submission costs.

## Limits and storage

- Native 1920 × 1080, full-rate effects and an unchanged save-copy workflow. No Test 35 effect rotation.
- The shared cache keeps the earlier 32 MiB private proof file read-only. The new archive is bounded at 160 MiB, 64 MiB per diagnostic with a 4 MiB background allowance. A new process takes a snapshot. The clean modes do not learn.
- The new GPU bank is bounded at 24 MiB and 2,048 rows. It can use upload memory when local residency is unavailable. Draws require the validated single-group indirect format, 128 vertex slots, 20–248 bytes per vertex in four-byte steps, position at byte 512 and no primitive tail. Diagnostic recording supports strides up to 256 bytes.
- Test 37 accepts an existing compatible history and gives compiler decisions a separate revision. It keeps previous compatible pipeline data. New programs, different game or driver inputs and invalid caches may still require preparation.
