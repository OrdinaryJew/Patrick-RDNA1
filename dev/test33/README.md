# Patrick 1.0.2 Test 33

Test 33 asks whether the new compute pass reduces frame time, whether the renderer can safely handle more indirect draws, and which geometry inputs predict a repeatable result. See the [Test 32 measurements](../../docs/development-log.md#test-32-driving-results) and [implementation details](../../docs/development-log.md#test-33-implementation).

## Prepare

Keep the installed Patrick 1.0.1 launcher, the same game files and save, and the existing SharedCache. Close earlier menus, the game and OBS. Run these commands in PowerShell.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test33.cmd
```

Choose **1** once and wait for the menu. A healthy Test 32 inventory keeps compatible shaders, pipeline history, generated layouts and geometry discoveries in place. The first Test 33 check also considers three changed compute programs from recorded history. A missing entry, driver or game change, or a damaged receipt can require more work. The driver may compile new pipeline variants on first use. If an expected inventory disappears or a repair fails, keep the output and folders intact.

## Four drives, three modes

Use the same save, camera, time of day where possible, checkpoint and direction. Keep 1920 × 1080 native. Press **Ctrl+Shift+1** once at the checkpoint to start a three-minute segment. **Ctrl+Shift+0** cancels it. The automatic opening capture is separate.

| Order | Choice | Purpose |
|---|---|---|
| 1 | **2** Diagnostic | Discover geometry inputs and sample GPU costs and indirect arguments |
| 2 | **2** Diagnostic | Repeat the same route to check prior-launch matches |
| 3 | **3** Clean | Measure Test 33 compute with the new renderer |
| 4 | **4** Clean | Repeat with Test 32 compute for the three target programs |

- Keep driving during diagnostics until the manual segment finishes and the five-minute sensor window ends with three low tones. Object discovery is automatic.
- In a clean drive wait for the two rising completion tones. Options 3 and 4 both keep local geometry, direct vertices and the new indirect path enabled. The paired comparison targets the compute change. It cannot isolate the entire renderer.
- Exit the game normally after each drive and wait for the Desktop ZIP and menu. Keep the same cache between launches. No second preparation pass is needed. Option **5** recovers an interrupted recording. Option **6** exits.
- Share all four Desktop ZIPs, including **Base Compute**. Note route differences, heavy traffic, flickering, missing road surfaces, stale shadows, displaced triangles or crashes. If geometry visibly breaks, preserve the first diagnostic and stop the comparison. Both clean options use that renderer.

## Read the results

The primary outcome is clean manual frame time at fixed resolution. The Test 32 clean baseline was **88.98 ms** or **11.24 FPS**. A 60 ms average requires a reduction of about 29 ms. The three selected compute programs together took about 11 ms per frame in the diagnostic drives. This test addresses only part of the gap.

| File in the results ZIP | What to check |
|---|---|
| `test33-summary.csv` | Complete manual capture, 1920 × 1080 internal and output size, average and P99 frame times, GPU busy percentage and minimum headroom |
| `test33-compute-comparison.csv` and `test33-compute-pairs.csv` | Look in the second clean ZIP. The comparison requires the same build, cache and geometry inventory. It matches the same ten-second intervals within 10% estimated mesh demand. Positive savings favor Test 33. |
| `test33-masks.csv` | Compiler changes and validation events on the three targets. A cache hit may produce no new compiler record. Substitutions are counted before final driver optimization. |
| `test33-program-comparison.csv` | Diagnostic GPU time against the second Test 32 diagnostic. A change in geometry or dispatch size can change GPU time independently of the compiler. |
| `test33-compute-pages.csv` and `test33-samples.csv` | Read-only input changes, four-page samples and original argument dimensions before splitting or clamping. Partial matches never authorize skipping a dispatch. |
| `test33-batches.csv` | Check the Drive row, count balance, conflicts, original-path percentage, recovered trials and recovered single-group samples. A recorded trial is a candidate. A retired single-group observation confirms a substitution in that sample. |
| `test33-control-summary.csv` in the manual folder | Diagnostic blocks with both direct paths off, compared to nearby blocks. Negative means faster with them off. Compare the median difference with normal all-on variation. |
| `test33-bypass.csv` and `test33-render.csv` | Separate counts for live direct vertices, local index pages and complete archived dispatches. Never add sampled counts to totals. |
| `test33-input-sites.csv`, `test33-input-sets.csv` and `test33-input-set-drives.csv` | Which inputs repeated, whether the triangles and vertex body stayed the same, and which observations matched an earlier drive. These observations alone cannot authorize replay of a full mesh. |

A missing report is inconclusive. Keep shader caches, private geometry banks and game files on the test PC. [View the pinned candidate](build.json).
