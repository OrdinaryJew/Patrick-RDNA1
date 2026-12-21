# Test 7 — memory-residency / heap-sizing candidate (negative gameplay result)

**Branch:** `patrick-test7-memory-residency`  
**Baseline:** Test 6, `patrick-lighting-vram-optimization`  
**Hardware:** Radeon RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB RAM  
**Status:** Build/install completed on the user's PC; gameplay evaluation was negative.

## Hypothesis and change

Test 7 evaluated the upstream VODKA PR #971 heap-sizing / compaction / trimming candidate on top of the Test 6 baseline. The intent was to improve 8 GB-class VRAM residency and allocator behavior without changing the user's Test 6 visual settings.

The candidate was pinned to PR head `8d32e556706c8cfd1a1d411b1f45cc8ec0011e64`. This was an experimental, unmerged upstream change, not an established fix.

## Build and installation evidence

The user reported that the Test 7 builder completed successfully. Installed `vodka.exe` was recorded as 31,768,064 bytes with SHA-256:

`00648AF2589A4758F6861C330545395DE32E5D7D9331A6B7679C864BAC6CEA2E`

A successful build/install is not a gameplay pass.

## Gameplay observations

The subsequent gameplay result was disappointing: the user reported no meaningful performance improvement and a substantial loss of graphical accuracy. The Test 8 planning notes record approximately 7,284 MiB dedicated use against a 6,638 MiB budget and approximately 1,894 MiB shared GPU use in the uploaded Test 7 results. These figures are retained as approximate reported telemetry; raw capture parsing and exact run metadata are not reproduced in this report.

## Interpretation and decision

**Result: negative. Do not use Test 7 as the baseline and do not silently carry its allocator patch stack into later candidates.**

The experiment did not satisfy the combined goals of better performance, better memory behavior and preserved rendering quality. The visual regression is independently disqualifying even if some allocator counters changed. Test 8 therefore branches from Test 6, not Test 7, and evaluates a newer Vodka Legacy 0.8.0 candidate with a separately reviewed visual patch set.

## Evidence limitations

This report records the user-confirmed build/install and gameplay assessment plus approximate telemetry already captured in the Test 8 plan. It is not a fresh parse of the original Test 7 ZIP/CSV/video. Add exact capture filenames, settings, PresentMon percentiles and visual scene-by-scene findings if the original archive is re-analyzed.
