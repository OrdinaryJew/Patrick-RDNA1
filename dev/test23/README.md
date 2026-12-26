# Patrick 1.0.2 · Test 23

[Test 22 measurements](../../docs/development-log.md#test-22-driving-results) · [Implementation](../../docs/development-log.md#test-23-implementation) · [Package](build.json) · [Runtime patch](runtime.patch)

Use the same Patrick 1.0.1 save, route, direction and graphics driver for all runs. Keep native 1920×1080 and close OBS, Radeon Developer Panel and the launcher. The harness copies the launcher save into each isolated run. The control keeps Test 22 layouts, full pipeline replay, lighting, shadows, focus and the new compute binding changes.

## Update and prepare

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Check the branch and any local changes.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Update failed.' }
.\Patrick-Test23.cmd
```

Keep Test 22 in place. **Back up any results you only have in the old local Test 22 folder.** After successful migration the preparer can remove the entire owned `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test22` folder, including packages and completed local run copies. The launcher save and Desktop ZIPs live outside that folder. Unknown folders, redirected paths and unfinished recordings can defer cleanup.

Choose **1 once** and let it return to the menu. Accept the verified package download if prompted. Keep the preparation output. The launcher checks the previous inventory, game and driver identity. An unchanged verified cache can move as a directory. If the only change is 1–64 newly observed shader pairs, Patrick tries to generate those from the local shader replay. A missing input, larger change or invalid result can trigger normal repair during the same operation. The quick check uses recorded names, sizes and timestamps. An edit preserving size and timestamp can evade it. Driver validation still occurs at replay.

The preparer generates available layout and reader variants and indexes the preparation audit. Some shader variants can remain unsupported. If the menu still says preload required, keep the full error. Do not delete either cache. An unchanged cache can return to the menu quickly. A first launch can still wait for driver work. Local patterns are learned during a drive and loaded at the next launch, without another preparation.

## Drive sequence

At the same checkpoint each time press **Ctrl+Shift+1** once to start the three-minute manual segment. **Ctrl+Shift+0** cancels that segment if necessary. Keep driving through the end signal. The automatic first eight minutes include loading. Let that recording finish too. Exit normally and leave both windows open until the Desktop ZIP appears.

| Option | What to do | What it tests |
|---|---|---|
| **2 · Diagnostic** | Drive the route, then do the marker sequence below. | Samples current GPU geometry, checks reconstructed indices and learns repeated triangle patterns. A first run begins with two common patterns. |
| **3 · Clean** | Repeat the route without stops or markers. | Loads learned patterns if available. Measures the normal path without diagnostic GPU readback. |
| **6 · Clean, Local Off** | Repeat the same drive with the same save and exact direction. | Turns off the new triangle patterns and same-batch sharing together. Keep this ZIP for the direct comparison. |
| **4 · AMD Profile** | Enter the game normally, start the manual segment at the checkpoint and wait for the three low tones or the message that both timers finished. | Checks actual pattern hits with the learned library and collects five minutes of telemetry. The manual end tones alone can come early. |

After the manual drive in **2**, stop safely near a road and guardrail. Hold each view steady for about four seconds and press its shortcut **midway through the hold**. Turn away for the reference. Repeat at a second location or from a different angle. A one-second window either side of a marker is used. Other objects can be visible, so this gives leads for review.

| Keys | View |
|---|---|
| Ctrl+Shift+7 | Road surface fills most of the view |
| Ctrl+Shift+8 | Guardrail in close view |
| Ctrl+Shift+9 | Turn away from both, keeping the same location |

If a marker conflicts with another program the capture window lists unavailable keys. The drive can continue. Use Ctrl+Shift+5 for visible geometry errors. Mention the location and any changes with camera angle, weather or distance. Send the **four original Desktop ZIPs** with a note about deviations. Keep screenshots of any obvious corruption. If the game crashes, save the ZIP or use **5** for recovery before trying **6**. Leave **7** (older triangle experiment) and **9** (optional raw RGP capture) alone for this comparison.

## Reading the evidence

Read `test23-reuse.csv` first. The report distinguishes seed templates, learned templates, a control and unknown or fallback states. Clean runs can show pipeline creation and shared commands, while actual triangle hits require GPU sampling on a profiled drive. Check mismatches first. A blank field means missing or inapplicable evidence.

| Report | Scope |
|---|---|
| `patrick-catalog23.csv` | The prepared mesh and pixel pairs and available layouts. Includes reported missing and partial variants. |
| `test23-candidates.csv` and `test23-hybrid.csv` | Joins the known catalogue, runtime shader decisions, observed commands, first-group samples, recurrent output hashes and marker proximity. Pairs are ordered by available measured stage costs. A mesh or pixel shader can serve many different objects. |
| `test23-objects.csv` | Samples before mesh translation by pair, input slot and direct or indirect command. Small known ranges up to 1 KiB can be fingerprinted in full. Partial ranges, unreadable inputs and descriptor changes remain distinct. Tokens are specific to one run. |
| `test23-compute.csv` and `test23-compute-summary.csv` | Timed dispatches, resource shapes, and possible links to other passes. Categories can overlap. An alias is evidence of a shared binding, with no guarantee of access or savings. |
| `test23-mesh-only.csv` | Timing labels that lack a pixel ID, kept separate from exact pairs. |
| `test23-capture.csv`, `test23-summary.csv`, `test23-workload.csv` | Check eligibility, long frames, mean time and VRAM minimum. Workload matching uses Test 22 as a descriptive reference. Compare options 3 and 6 directly for the new features, repeating in reverse order if the gap is small. |

The experiment samples one eligible first meshlet at most once per 43 eligible batches and at most once per recorded command list. Observations are capped at 32,768. Command counts use bounded, periodically flushed worker intervals and can miss the final interval. A body hash covers at most 32 KiB and is withheld for larger groups. Equal hashes can reflect repeated submissions and different hashes can reflect a changing view or padding. The hit fraction covers valid sampled faces only. It cannot measure land area, object count or time saved.

The private file `patrick-patterns23.bin` stores up to four relative index patterns in the active cache. Raw vertex buffers and the private library are excluded from the standard ZIP. Generated shaders still check current culling, position validity and every index. The renderer can also share one mesh computation across identical eligible draws in the same batch. Each draw retains its own graphics state and order. Neither feature bypasses arbitrary general compute or replaces whole objects. Wider replay needs a source identity, complete input ranges and an invalidation rule for streamed or modified objects.
