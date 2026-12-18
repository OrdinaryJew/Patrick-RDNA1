# Patrick RDNA1 controlled runtime profile

This branch adds a reversible launch profile for testing the v0.8.8 runtime on the RX 5500 XT.

## What it changes

- Forces `ShadowMode=0`, which keeps full shadow meshes. The upstream launcher's `far` and `1` modes intentionally skip shadow geometry and can create missing-shadow artifacts. This is a controlled lighting baseline, not a shader fix.
- Explicitly enables `LARP_RESIDENCY_PRIORITY=1` and `LARP_RESIDENCY_ALIAS_POOL=1`. Both are already upstream defaults and are recommended for cards under 10 GiB; explicit settings make the test reproducible.
- Enables `LARP_SESSION_WATCH=1` to record minute-by-minute frame rate, GPU wait and memory-pool deltas.
- Leaves stream and card budgets at upstream automatic values unless explicitly supplied. Do not force extra allocations into system RAM; Windows already manages shared memory and PCIe access can make it slower.
- Does not enable experimental AMD shader overrides, change heap sizes, or reduce descriptor capacity.

## Run

Build and launch Patrick once so the runtime is extracted to `%LOCALAPPDATA%\Patrick\Runtimes\VodkaNoMesh`. Then run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1"
```

For a GPU crash diagnostic run only (debug layers can reduce performance):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1" -DebugDred
```

Optional explicit budgets are available but intentionally not set by default:

```powershell
.\Run-Patrick-RDNA1-Experimental.ps1 -StreamBudget 3000 -CardBudget 6000
```

Do not use custom budgets until a controlled A/B test calls for them.

## What this does not fix

The current Patrick executable embeds a precompiled Vodka Legacy runtime. The title view-descriptor capacity warning and any underlying descriptor allocator behavior must be fixed in the matching upstream Rust source, then compiled into a new runtime package. A launcher setting cannot fix that warning.

Actual lighting/shader flicker requires identifying the affected pass and testing a narrow shader change on RDNA1. This profile only removes one possible confounder: shadow-mesh skipping.

## Test protocol

Use the same game save, route, output resolution, FSR mode and texture setting. Record FPS and GPU wait at the same scene after loading; session-watch memory pool deltas after 5 and 10 minutes; whether the title view-heap warning appears; and whether shadows flicker or disappear indoors/outdoors.

Compare this run with the existing baseline. Do not compare a `-DebugDred` run's FPS with a normal run.