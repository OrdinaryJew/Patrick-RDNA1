# Patrick 1.0.2 · Test 55

**One Diagnostic drive tests how Patrick reconstructs surfaces and which other meshes are worth trying.** Test 55 keeps the visible 1920 × 1080 renderer, full effects, the usual save and the permanent SharedCache.

## Run the test

Close previous Patrick windows. Keep the shader cache and existing discoveries. In Windows PowerShell run

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test55.cmd
~~~

Check for **Test 55** and build **`5ac4f8935877`**.

1. Select **1 · Prepare** once. Wait for the menu to return. Compatible shader, pipeline and geometry data can stay in place.
2. Select **2 · Diagnostic**. Load the usual save and use the same vehicle camera. At your normal checkpoint, press **Ctrl+Shift+1** once and drive the same route for three minutes with the road in view. Discovery runs automatically.
3. Wait for recording to finish and the three low sensor tones. Exit normally and leave the launcher open until the Desktop ZIP is ready. Send the **T55 Diagnostic ZIP**. If you notice flicker, missing geometry or a stall, include its approximate time.

The opening eight minutes also record automatically. **Ctrl+Shift+0** cancels a manual capture. If interrupted, select **4 · Recover** to preserve available evidence. Option **3 · Clean** remains optional. Its workload differs from Diagnostic, so subtracting the two timings cannot measure time saved by generated geometry.

## What the drive measures

### Does the stored model reproduce every layer?

The [previous drive](../../docs/development-log.md#test-54-driving-results) matched pixel coverage and depth on the large-surface candidate. Both generated models still disagreed with the reference on surface values in every occupied crop. The candidate's identity is unconfirmed.

Test 55 draws the same 320 × 180 region at native pixel density on a private GPU target. It captures up to eight layers per pixel and matches triangles by ID and facing. A second reference draw has to reproduce every compared field exactly before a trial can count. Patrick also counts opposite-facing pairs to help distinguish overlapping surfaces. This alone cannot identify pavement.

| Draw | Source | What it tests |
|---|---|---|
| Packed | Prior model, local index buffer and current transform | Reproduces the Test 54 baseline |
| Repeat | Retired reference drawn again | Checks the measurement for instability |
| LivePosition | Reference positions and predicted fields | Shows whether correcting position restores interpolation |
| LiveFields | Predicted positions and reference fields | Shows whether correcting vertex fields restores interpolation |
| Analytic | Prior model, current pose and stored per-vertex differences | Reconstructs the projected term per pixel and interpolates only the differences |

The earlier affine comparison remains in the layer report. The live substitutions are diagnostic controls. Only the generated alternatives are relevant to a future independent draw. The worker leaves the game command list and its render targets alone.

- `test55-control.csv` counts complete reference repeats, field errors by axis and full analytic matches. Compare the methods on **ComparableFragments**, which requires matching geometry for every method.
- `test55-control-models.csv` separates individual models. A repeatable analytic result requires complete nonempty crops across at least two epochs, no failed covered crops, no unscored observations and no missing pairs.
- `test55-layers.csv` retains the packed and affine results. `test55-readiness.csv`, `test55-replay.csv` and `test55-direct.csv` track actual replay separately.

### Are there more valuable targets?

The private surface pair took only 0.00275 ms of expansion per frame in Test 54. Test 55 also examines verified, single-group indirect draws already captured during the manual segment. It learns coordinates from an earlier observation and uses three or four current vertices to predict the remaining vertices. It checks changed positions, clip planes, projected error and depth separately. A shape match with different attributes is insufficient.

- `test55-targets.csv` summarizes timing coverage and the number of observations linked to both supporting records.
- `test55-target-pairs.csv` ranks whole shader pairs by expansion time. Check the number of held-out passes, failures, distinct passing epochs, input risks and missing observations together. A shader pair can draw unrelated objects. No whole-pair cost is a prediction of savings.

A successful trial still needs an independently verifiable identity and pose **before** the original expansion can be omitted. This build keeps the existing visible draws. There is no new road highlight or claim of recovered frame time.
