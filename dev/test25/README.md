# Patrick 1.0.2 · Test 25

Test 25 checks whether Patrick Render can bind cached PC triangle indices on a real drive, how much work this avoids, and which compute inputs still change. The target is native 1920 × 1080 on the RX 5500 XT. Performance in previously visited areas remains an open question.

The [Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/51957475500) uses native build `3b1382558f86`. Its [manifest](build.json) pins the package, runtime and AMD sensor utility. The Windows software GPU check verifies generated indices, indirect draw arguments, skipped writes and fallback after input mutation. Actual game performance requires a hardware drive.

## Run the test

**Archive coverage v2** keeps the same executable and shader cache. If you already ran a Test 25 Diagnostic, update the branch, select **2** once, use **Ctrl+Shift+1** for one complete three-minute drive along the previous route and let telemetry finish. Return the single Diagnostic ZIP. There is no preparation pass for this update. An existing private drive index allows a cross-launch comparison. If the index is missing, Patrick still compares the first and last 90 seconds of this drive.

Keep the Test 24 cache. Close the game and any old test menu first. From Windows PowerShell, update the prerelease checkout.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test25.cmd
```

Use the same launcher save, starting point, route, camera, and traffic conditions as closely as possible. Keep OBS and performance overlays closed. Drive the same route each time. The standard launcher save is copied into each run.

| Menu | When to use it |
|---|---|
| **1 — Prepare** | Run once. Patrick checks for a compatible Test 24 inventory, repairs missing files and converts existing geometry. A second pass is unnecessary. |
| **2 — Diagnostic** | Start driving and mark the checkpoint. Patrick automatically samples visible geometry and records GPU timings. Repeat once from a fresh launch to test discoveries from the first drive. |
| **3 — Clean, local on** | Measure normal frame times with local geometry enabled. Use one complete manual segment. |
| **4 — Clean, local off** | Repeat the same route with local geometry disabled. Live index width selection, shader layouts and compute changes stay on. |
| **5 — Recover** | Collect an interrupted session. A partial recording can still contain diagnostic evidence. |
| **6 — Exit** | Close the test menu. |

The first eight minutes of each launch record automatically and can include shader startup. Press **Ctrl+Shift+1** at the checkpoint for a separate **180-second** driving benchmark. **Ctrl+Shift+0** cancels that segment. No object markers are needed. In Diagnostic, let the five-minute telemetry timer finish before exiting. AMD sensor availability is reported separately from the manual benchmark. This test does not require an RGP trace.

Exit the game normally after each drive. Keep the launcher windows open until the Desktop ZIP finishes. For a fresh installation and a full on/off study, upload both Diagnostic ZIPs and the two Clean ZIPs. If time is limited, one Diagnostic plus the two Clean drives provides the first comparison. Two separate Diagnostics are needed to check cross-launch discovery on the same route.

## What the cache contains

The shader and layout formats retain the Test 24 identity. A verified game, driver, owner and active inventory let Test 25 reuse that cache in place. A mismatch selects separate storage. Runtime packages and captures belong to Test 25. Keep both folders until the investigation is complete.

The discovery compiler runs after Diagnostic closes and catches pending studies on the next preparation or launch. Every admitted archive record has a corresponding 768-byte, little-endian R16 index row in the private file `PatrickGeometry24\pc-index25.bin`. Patrick verifies the archive and index hashes on subsequent launches and repairs missing or changed derived data. The local archive, generated buffers, and private comparison history stay out of reports.

Patrick selects up to two recurring patterns by observation count, validates all 384 indices in each selected row against the archive and uploads those rows to an immutable buffer. The GPU can select a resident row for a single-group indirect draw only after checking the live layout, connectivity, culled triangles and every referenced vertex. The indirect command binds the local buffer and skips the normal index expansion stores. Mismatches use live geometry. The immutable buffer contains connectivity. Live vertex positions, transforms, visibility, lighting, shadows and pixel work still run.

Complete mesh replay has a separate gate. A matching self-contained direct dispatch can use both cached vertices and indices. The previous drives had no qualifying dispatches. A recurring pattern, an unchanged address or a familiar camera angle cannot establish that an object is static.

## Archive coverage v2

The post-drive check compares the private study with the launch archive **before** applying discoveries. This prevents counting a new pattern as an earlier cache hit. It verifies record checksums, triangle indices, vertex layout, shader pair, dispatch type, epoch and group count against the appropriate inputs. Missing or ambiguous studies, unsupported keyed records and failed joins leave archive comparisons blank. The original compiler still runs. Neither private buffer is included in the ZIP.

- In `test25-capacity.csv`, start with **IndirectSingle**. Compare **ArchiveChecked**, **InLaunchArchive**, **AtLeastTwoPriorObservations** and **WithinTop2** through **WithinTop65536**. The last columns simulate lookup by frequency, including single observations at the end. The live renderer selects up to two repeated pages. **ObservedPageMatches** measures live pattern matches. Use the separate render report to count verified PC commands.
- `test25-reuse.csv` splits the same evidence by mesh and pixel pair and direct or indirect, single or multiple groups. **PriorSameBody** counts first-group digest matches with the previous drive at the same group count. **PriorPatternDifferentBody** requires known fingerprints on both drives. Within this drive the 90-second comparison uses the first half to predict the second, regardless of recording order. These fingerprint comparisons include the shader pair, group count, format, size and face count. The archive comparison uses exact layout and index bytes across shader pairs.
- **UnsampledGroups** counts groups after the first in sampled nonempty commands. **UnsampledLogicalBytes** describes their logical size only. The probe cannot see their contents or determine how many survive culling. These rates describe samples. They cannot measure a share of the map, time saved, or object identity.
- For one complete Diagnostic segment, join `test25-bindings.csv` to the per-pair report by segment, mesh and pixel. Check full, partial, changed and unavailable bindings and any gaps in geometry sampling. I/Table/1/24 means indirect, table slot 1, dword 24. `test25-writers.csv` keeps each observed compute writer and mesh shader overlap for dispatch X or data reads. These are leads across independent samples. Timing belongs to the entire pair or program. Do not sum repeated costs across slots or infer a causal dependency.
- Complete replacement still requires verified live arguments, input contents and versions, all output groups and side effects. The measurements grant no new replay permission. Diagnostic runs may continue reporting zero complete mesh dispatches bypassed.

## Read the evidence

| File in the Desktop ZIP | What it establishes |
|---|---|
| `active-profile.txt`, `patrick-bake24.csv`, `patrick-discoveries24.csv` | PC row count and archive identity at launch, plus any later discoveries for the next launch. |
| `patrick-render25.txt`, `test25-render.csv` | File match, resident bytes, sampled PC commands, invalid samples, 16-bit width conversions and avoided compute uploads. |
| `test25-replay.csv`, `test25-pages.csv` | Full mesh dispatch bypasses, direct eligibility, page matches and whole-pair timing context. |
| `test25-candidates.csv`, `test25-discovery.csv` | Recurrence between diagnostic segments. Separates repeated triangle shapes, complete first-group contents and single indirect groups. |
| `test25-compute.csv`, `test25-compute-inputs.csv` | Expensive programs, observed writers and consumers, per-binding changes, missing data and sampling limits. |
| `test25-local-comparison.csv`, `test25-local-pairs.csv` | Clean on/off comparison in the second run, when both drives qualify. |

A positive **EstimatedSavedMs** means the local-on drive averaged fewer milliseconds per frame across matched windows. A negative number means it was slower. Check **MatchedWindows**, **MedianPairedSavedMs** and **FasterCleanWindows**. Repeat the pair in reverse order if coverage is low or a result depends on a single traffic spike. The comparison requires the same executable, game cache, source archive and PC index hashes. Eighteen 10-second windows are matched one to one by mesh items, batches and indexed draws. It measures the overall difference between the two local modes, including validation costs. Uncontrolled traffic and warm-up can still shift the result.

A verified PC command means the sampled index buffer address, format, size, all draw arguments and every index agreed with the live data. It does not establish pixel visibility or identify a specific road. Clean drives disable this readback to avoid polluting frame times. A blank value means evidence was unavailable. Zero complete bypasses can coexist with successful local index use.

The longer-term 30 FPS target requires about 33.33 ms per rendered frame. Test 24 Clean averaged 85.30 ms on this machine. No gain is assumed in advance.
