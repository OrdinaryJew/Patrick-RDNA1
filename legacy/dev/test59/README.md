# Patrick 1.0.2 · Test 59

**Run one Diagnostic drive at native 1080p.** Keep the existing installation, usual save and SharedCache. Test 59 compares the same pixels using two ways of interpolating vertex fields. It also checks the compute measurements that were missing from the [Test 58 summary](../../docs/development-log.md#test-58-driving-results). The normal game draw still runs. This is a diagnostic build, so a faster drive is not the success criterion.

## Run on Windows

Close earlier Patrick sessions. In PowerShell, from your Patrick checkout, run

~~~powershell
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test59.cmd
~~~

Confirm the menu shows **Test 59** and build **`abf9b74baad9`**.

1. Choose **1 · Prepare** once and wait for the menu to return.
2. Choose **2 · Diagnostic**. Load the usual save and keep the same vehicle camera. The first eight minutes record automatically.
3. At the usual checkpoint press **Ctrl+Shift+1** once. Drive the same three-minute route, including the usual turns.
4. After the three low tones, exit normally. Keep the launcher open until the **T59 Diagnostic ZIP** appears on the Desktop. Share that ZIP and note the time of any visible glitch.

Skip **3 · Clean** for this test. **Ctrl+Shift+0** cancels the manual recording. Use **4 · Recover** for an interrupted run.

## Reading the results

| Question | Evidence |
|---|---|
| Does rounding explain field disagreements? | In `test59-fields.csv`, compare `SnappedOnly`, `UnroundedOnly` and `BothFail`. These count samples. The first two columns count mismatches unique to each calculation. Check `Uncomparable` and `SnappedUnknown` before interpreting them. |
| Does it change the outcome for an entire draw? | `Recovered` counts previously failing predictions that met all comparison gates with the alternate interpolation. Check `Regressed` for the reverse. `Lost` and `Added` in `test59-basis.csv` still disqualify a match. |
| Did a large translation prevent a position prediction? | In `test59-fields-models.csv`, `SeedRelative` and `CurrentRelative` count predictions where the linear transform passed after the full matrix failed its check. Check `SeedRejected`, `SeedUnpackable`, `CurrentRejected` and `Invalid` for remaining failures. Model numbers are local to this launch. |
| Is a fixed rule better than either method alone? | Compare `RotationRuleMatch`, `PairedBasisMatch` and `PairedTranslationMatch` on the same `Paired` draws. The rule uses the basis when orientation or scale changed and translation otherwise. It is evaluated after the GPU finishes. |
| Are the expensive compute measurements usable? | Check `test59-compute-hot.csv` and `test59-compute-events.csv`. A partial census can retain matching counts while still missing events. The log records sampling limits, a full queue, graph resets or a disconnected worker. |

The [timing comparison](reference.csv) uses Test 58. The detailed compute report keeps Test 57 as the last reference with no reported census loss. The field check uses the same coverage and depth for both calculations. It cannot establish final material appearance, visibility after occlusion or safe reuse of an entire draw.
