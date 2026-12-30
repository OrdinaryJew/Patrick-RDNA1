# Patrick 1.0.2 · Test 61

**Run one Diagnostic drive at native 1080p.** Patrick will check whether the original draws associated with [Test 60’s surface candidates](../../docs/development-log.md#test-60-driving-results) pass samples under the scene’s own depth tests. It will also look for possible guardrails in the local geometry archive. Expect the usual rendering and full effects.

## Run on Windows

Close the previous session. Keep the installation, usual save and SharedCache. In PowerShell, from the existing Patrick checkout, run

~~~powershell
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test61.cmd
~~~

Check that the menu says **Test 61** and shows **`d536d02454a5`**.

1. Choose **1 · Prepare** once and wait for the menu to return.
2. Choose **2 · Diagnostic**. Use the usual save and camera. The first eight minutes record automatically.
3. Press **Ctrl+Shift+1** at the normal checkpoint. Drive the same three-minute route. Keep the usual turns and any stretches with guardrails.
4. Wait for the three low tones and exit normally. Leave the launcher open until it finishes the **T61 Diagnostic ZIP** on the Desktop. Share that ZIP. If you notice a missing or flickering road or rail, include the approximate time.

Skip **3 · Clean** this time. **Ctrl+Shift+0** cancels the marked window. Use **4 · Recover** for an interrupted run. Keep the local geometry cache between drives.

## Reading the results

| Report | What to check |
|---|---|
| `test61-depth.csv` | Check the number of nonempty private crops, valid comparisons, geometry matches and exact depth matches. |
| `test61-scene.csv` | Compare `OriginalPassing`, `OriginalZero`, `Missing` and `Unmatched`. A missing query leaves visibility unknown. |
| `test61-scene-models.csv` | `PassingFull` counts geometry matches paired with a positive original query. `PassingCenter` adds the private slope check. Look for repeat results across epochs. |
| `test61-guardrail-coverage.csv` | Check eligibility, the number of tagged components examined, narrowing steps, candidate count and any report limit drops. |
| `test61-guardrails.csv` | Present when leads were found. Check side, projected bounds, pass, epoch and any corresponding local chart. The session includes startup. |
| `test61-surface-probes.csv` | See which pairs the next launch will inspect. The road probes keep priority. |

The query covers the whole original draw. It cannot tell us whether the lower-center pixel was visible or which surface the driver saw. A fence or wall can also pass the guardrail test. Patrick keeps the original mesh work active for both asset types. See the [implementation notes](../../docs/development-log.md#test-61-implementation) for the criteria and [release goals](../../docs/development-log.md#roads-and-guardrails-for-102) for the work still required.
