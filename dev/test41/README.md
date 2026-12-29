# Patrick 1.0.2 · Test 41

**Can the GPU draw a mesh from an earlier visit and omit the original mesh expansion?** Test 41 checks the actual indirect commands. A successful full replay uses a stored vertex buffer and index buffer for that draw. Finding a triangle pattern or using a shader from disk alone cannot answer this question.

[Test 40 results](../../docs/development-log.md#test-40-driving-results) · [Native changes](runtime.patch) · [Package identity](build.json) · [Menu](../../Patrick-Test41.cmd)

## Run the test

Close older Patrick sessions and recording tools. Keep the current save, graphics driver, existing Patrick installation and SharedCache. Open Windows PowerShell.

~~~powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test41.cmd
~~~

Check for **Test 41** and build `5fec1cc0474d`. Use **1 → 2 → 2 → 3 → 4** in order. Each drive starts in a fresh game process.

| Option | What to do | What Patrick checks |
|---|---|---|
| 1 | Prepare once. Keep the old cache. | Check shared pipeline history, compatible shader entries and changes. New vertex variants have separate keys and can compile on first use. |
| 2 | Drive the usual three-minute route from the save. Include a familiar road, turn and return. | Make space in the geometry archive if needed, observe live mesh outputs, record input checks and learn topology. |
| 2 | Reopen the game. Repeat the route in the same direction and camera view. | Look for matching inputs and output on a return visit. A new confirmation can first be used at the next launch. |
| 3 | Run the clean candidate, even if drive two recorded zero full stored draws. | Enable early stored draws and indexed templates with the latest geometry snapshot. |
| 4 | Immediately repeat the same route in the clean control. | Disable both new substitution paths. Preserve the original live vertex path, compute settings, later bank lookups and image quality. |
| 5 | Recover an interrupted run if needed. | Retain partial evidence. Repeat any incomplete performance drive. |
| 6 | Exit when all four drives are packaged. | Keep SharedCache for future tests. |

The first eight minutes record automatically. In **each drive** press **Ctrl+Shift+1** once at the same checkpoint to start a three-minute benchmark. **Ctrl+Shift+0** cancels the manual segment. Keep driving until three low tones on diagnostic runs or two rising tones on clean runs. Exit normally. Keep the terminal open until the Desktop ZIP is written and the menu returns.

Avoid preparing again or running another diagnostic between 3 and 4. Send the four Desktop ZIPs. Note any disappearing road surfaces, detached objects, flashing, seams, shadows or unusual stalls with an approximate point on the route. Preserve local cache data on the PC. No private geometry, save or game files are needed in the ZIPs.

## Read the evidence

Look at the completed **Manual** row of `test41-static-evidence.csv`. The Session row also includes startup and other driving. The recorder gives early stored offers priority. Counts come from sampled retired commands, can miss real draws and cannot estimate a percentage of the world. Keep the full archive of results even if a count is zero.

| Observation | Interpretation |
|---|---|
| `ReceiptsValid=True` and `FullStored > 0` | A nonempty command selected previously stored vertices and indices before expansion. The matching bank and selection records passed the cross-checks. This is the full mesh bypass metric. |
| `IndexedWithLiveAttributes > 0` | The GPU selected the indexed vertex path and suppressed the original expansion. The vertex shader still evaluates current triangles, culling and attributes. It uses the current lane if the prediction differs. |
| `OtherDirectSamples` | The earlier live vertex shortcut. The indexed selections have already been subtracted. |
| `Inconclusive` | Missing, conflicting, capped or incomplete evidence. Check the ZIP before drawing conclusions. |
| `No sampled replacement` | No matching early stored or indexed selection in this sample. Inspect the source, admission and rejection reports. |

A command can cover a small part of an object. Triangle slots include padding. Shader pairs shared by a candidate surface and a draw provide leads for further testing. Confirming a visible road requires a separate surface identity and visibility check.

- **Archive and enrollment.** Review `test41-rotation.csv`, `patrick-static41.txt`, `patrick-source41.txt` and `test41-gates.csv`. Source reasons are distinct examples. The manual window counters measure attempted snapshots, rejection categories, successful captures and offers.
- **Playback.** Compare `test41-static-pairs.csv` to `test41-replay-details.csv`. The latter can include matches after expansion. Never add it or the independent audits to the early count.
- **Road candidates.** `test41-road-build.csv` joins projected surfaces to pair-wide timings, input checks and sampled command totals. Counts can repeat across layouts. A chart cannot authorize a draw.
- **Compute.** `test41-consumers.csv` and `test41-producers.csv` distinguish possible mesh producers, other readers and incomplete bindings. No general compute producer is disabled on a suspected link.
- **Performance.** `test41-comparison.csv` reports control minus candidate in milliseconds. Positive means the candidate was faster. The estimate is for the combined change, including overhead. Warm runs with at least nine comparable ten-second intervals and matching selected compute bodies can show an observed combined delta. The stored-replay score also requires a paired stored command in a matched interval. Repeat a positive comparison in reverse order and check image quality.

If the archive report says `Deferred`, keep the existing cache and send the diagnostic ZIP. If pipelines compiled during a clean drive, repeat the clean pair once warm. Missing summaries can also mean there were multiple complete manual recordings or different snapshots between the two launches.
