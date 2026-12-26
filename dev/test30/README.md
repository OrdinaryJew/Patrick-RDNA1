# Patrick 1.0.2 · Test 30

Native 1920 × 1080 on the prerelease branch. This test measures whether Patrick can skip more direct mesh dispatches and reuse complete geometry across launches. The visual reference is Test 29. The [development log](../../docs/development-log.md#test-29-driving-results) includes both drives and the limits of the measurements.

## Update and move the cache

Keep Patrick 1.0.1 installed. Close Patrick, the game and all test menus. Leave Test 29 in place for the move.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-102"
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test30.cmd
```

Confirm **TEST 30** and **423c06de508e**. Choose **1** once. Let the launcher return to the menu and keep the output.

- Patrick moves the owned shader inventory to `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\SharedCache` on the same volume. The move includes the active and inactive generations, shader and driver caches, pipeline history, layouts, replay ledger, discovery history and geometry banks. Test save copies, reports, runs and downloaded executables remain separate.
- The first move inventories file metadata before and after the directory rename. This can take time. Wait for **Verified shared cache move** and the selected generation. Subsequent checks use the shared location. Keep **SharedCache** when retiring older test folders.
- If interrupted, close the game and choose **1** again. If Patrick reports a second inventory, unknown ownership or changed contents after the move, preserve both locations and share the console output. Avoid running older menus after migration because they may prepare separate inventories.
- A verified unchanged shader history can skip translation. New and changed records queue separately. Missing data, an unreadable receipt, a rewritten history or a changed driver can require more preparation. The game still loads pipeline descriptions at startup and may build a new direct vertex program on first use.

## Check replay across two drives

1. Choose **2** with OBS closed. Enter the game from the usual save and reach the same checkpoint. Patrick collects discoveries automatically.
2. Press **Ctrl+Shift+1** once and drive the familiar three-minute route. **Ctrl+Shift+0** cancels the marked segment. The opening capture runs independently. Keep driving until the five-minute diagnostic window ends with three low tones.
3. Exit normally and leave the console open through archive publication and ZIP creation. Keep the first Desktop Diagnostic ZIP. If interrupted, option **5** can recover saved telemetry.
4. Choose **2** again in a new game session. Repeat the route, direction and camera as closely as possible. The next launch loads the archive published after the previous drive. No manual object marking or extra preparation pass is required.
5. Share both **T30 Diagnostic** ZIPs, option 1 output and any observations about shadows, flicker, holes, stretched triangles or stale objects. Leave the actual cache on the PC.

For a performance comparison after checking the visuals, run **3** and **4** separately on the same route. Both keep generated layouts. **3** enables direct vertex draws and the local geometry bank. **4** disables that combined path and its gates. This comparison includes several changes at once. Neither Clean mode inserts diagnostic control frames.

## Read the results

| Evidence | What it establishes |
|---|---|
| `test30-bypass.csv` | Direct draws, budget refusals, binding failures and timed direct spans in the marked drive. A direct draw still computes live vertex and triangle data. |
| `test30-replay.csv` | Compare resident keys at startup, new keyed captures and full dispatch replays. Only a matching archived vertex **and** index buffer can count as a full replay. |
| `test30-replay-eligibility.csv` | Session counters for the input checks, read-only snapshots, refusal categories, replay hits, control offers and reusable compute-table spans. |
| `patrick-discoveries24.csv` | End-of-drive geometry archive. Stable keys and pending keys are separate from compact index pages. |
| `test30-render.csv` | GPU samples of local index use and validation. An index hit can still need the original vertex work. |
| `test30-reasons.csv` | Direct translation and pipeline failures, including position guard errors. |
| `test30-summary.csv` | PresentMon frame time and pacing. Compare like-for-like runs at the same resolution. |
| `test30-control-frames.csv` inside a manual segment | If sufficient aligned samples exist, compares a held-out present with its neighbors. Queue delay and traffic can affect the sign. Use Clean drives to judge performance. |

A successful migration can preserve every index page and still produce **zero full replays**. A mesh with a changing transform, an unresolved table or a GPU-written input needs continued live evaluation. No percentage of world coverage can be inferred from shader layout use or index hits.
