# RDNA1 controlled tests 01–02 — automatic vs 2,200 MiB streaming budget

Branch: `patrick-lighting-vram-optimization`
Hardware: Radeon RX 5500 XT 8 GB, Ryzen 5 3600, 32 GB RAM
Driver: `32.0.21045.35002`
Console target: Xbox Series S
Shadow mode: full (`ShadowMode=0`)

## Purpose

Compare the normal upstream automatic streaming budget with an explicit 2,200 MiB streaming target while holding the console profile, full shadows, and other diagnostic environment flags constant. The repeatable route is the opening escape sequence, with particular attention to the indoor-to-outdoor transition.

## Test 01 — automatic stream budget

Evidence:
- Video: `2026-12-17 23-29-40.mp4`
- Log: `larp-20261217-232406.log`
- Manifest: `patrick-rdna1-profile-20261217-232404.txt`

Manifest confirms:
- `StreamBudgetMiB=automatic`
- `CardBudgetMiB=automatic`
- `ShadowMode=0`
- `UncappedViewsDiagnostic=False`
- Runtime marker `vodka-legacy-v0.8.8`
- Runtime executable SHA-256 `A5D72048C3293586FCDD7BB4E99439471EBC625833FFC56059EF9581259D9684`
- Runtime executable size 31,763,456 bytes
- Profile ran from 23:24:04 to 23:35:22 local; exit code 0.

Session-watch results:

| World minute | FPS | GPU wait (ms/frame) | Dedicated VRAM (MiB) | DXGI budget (MiB) |
|---:|---:|---:|---:|---:|
| 3 | 18.8 | 0.9 | 6,583 | 6,665 |
| 4 | 16.9 | 0.6 | 6,489 | 6,674 |
| 5 | 16.9 | 0.1 | 6,464 | 6,674 |
| 6 | 16.9 | 0.0 | 6,322 | 6,630 |
| 7 | 16.0 | 0.0 | 6,293 | 6,560 |
| 8 | 18.1 | 0.3 | 7,138 | 6,636 |
| 9 | 10.7 | 1.8 | 6,998 | 6,663 |
| 10 | 8.8 | 0.5 | 7,321 | 6,636 |
| 11 | 8.4 | 1.3 | 7,297 | 6,669 |

The best reported world minute was 18.8 FPS. Minutes 9–11 averaged about 9.3 FPS. The scene-break diagnostic recorded a drop from 19.6 FPS before the break to 10.6 FPS after it, alongside increases of about 1,136 retirement-queue objects, 782 MiB of dedicated card use, 420 MiB geometry pieces, and 469 MiB streamed textures. These correlated changes identify the scene transition as a useful investigation point; they do not by themselves prove a leak or a single root cause.

At minute 10, geometry pieces reached 1,352 MiB, streamed textures 1,172 MiB, texture objects 1,004 MiB, and title memory copies 713 MiB. Dedicated use reached 7,321 MiB against a 6,636 MiB reported budget.

The startup descriptor-capacity warning remains present. It is a separate diagnostic from the streaming budget and has not yet been isolated by a controlled uncapped-view run.

## Test 02 — explicit 2,200 MiB stream budget

Intended launch command:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Run-Patrick-RDNA1-Experimental.ps1" -Console series-s -StreamBudget 2200
```

Evidence received and recovered:
- Video: `2026-12-17 23-38-50.mp4` (7:16.8 capture).
- Archive: `Patrick-Test-2-Logs.zip`.
- Runtime log: `larp-20261217-233714.log`.
- Manifest: `patrick-rdna1-profile-20261217-233712.txt`.

The manifest confirms this was a valid Test 02 run:
- `StartedLocal=2026-12-17T23:37:12.8715538-05:00`; finished 23:46:16 local; exit code 0.
- `StreamBudgetMiB=2200`; `CardBudgetMiB=automatic`.
- `ShadowMode=0`; `UncappedViewsDiagnostic=False`.
- Runtime marker `vodka-legacy-v0.8.8`; executable SHA-256 and size match Test 01.
- GPU/driver match Test 01: RX 5500 XT, driver `32.0.21045.35002`.
- Runtime log independently reports `console Xbox Series S`. The separate `Series X 1.0.2.1` text is the game build label, not the selected emulation target.

The log confirms the 2,200 MiB category target was applied (`3977 MB; category target 2200 MB (--stream-budget)`).

### Test 02 session-watch results

| World minute | FPS | GPU wait (ms/frame) | Dedicated VRAM (MiB) | DXGI budget (MiB) |
|---:|---:|---:|---:|---:|
| 1 | not yet in world | — | 4,224 | 7,383 |
| 2 | 14.4 | 1.0 | 6,512 | 6,626 |
| 3 | 14.4 | 0.1 | 6,383 | 6,546 |
| 4 | 17.3 | 0.0 | 6,477 | 6,626 |
| 5 | 14.7 | 0.3 | 6,869 | 6,626 |
| 6 | 10.0 | 1.5 | 7,189 | 6,623 |
| 7 | 8.7 | 1.0 | 7,347 | 6,672 |
| 8 | 7.2 | 3.1 | 7,420 | 6,622 |

The best world-minute average was 17.3 FPS; minutes 6–8 averaged about 8.6 FPS. Final card-memory summary: 7,351 MiB against a 6,626 MiB budget, approximately 725 MiB over budget. Shared GPU memory rose to about 1,912 MiB.

At minute 8, layer pools reached 6,086 MiB; geometry pieces were about 1,336 MiB; streamed textures about 1,214 MiB; texture objects about 1,029 MiB; title memory copies about 728 MiB. The 2,200 MiB streaming category target did not cap total VRAM, and streamed textures themselves remained around 1.2 GiB.

Two scene-break samples show similar behavior:
- First: 17.7 FPS before to 13.1 FPS after; retirement queue fell by 3,334 objects, dedicated use fell by 526 MiB, and streamed textures fell by 708 MiB.
- Second: 18.0 FPS before to 10.8 FPS after; retirement queue fell by 1,302 objects, while dedicated use rose by 507 MiB, geometry by 264 MiB, and streamed textures by 405 MiB.

These samples suggest scene transitions and resource-pool growth correlate with the performance drop, but do not prove a leak. GPU wait remains relatively low in several slow periods, so VRAM pressure is not established as the sole bottleneck.

### Test 01 vs Test 02

Both tests used Series S, full shadows, the same runtime binary hash, and the same RX 5500 XT driver. Test 02's explicit 2,200 MiB stream target was confirmed active.

| Metric | Test 01 automatic | Test 02 2,200 MiB |
|---|---:|---:|
| Best world-minute FPS | 18.8 | 17.3 |
| Final measured minute FPS | 8.4 | 7.2 |
| Final dedicated VRAM | 7,297 MiB | 7,420 MiB |
| Final DXGI budget | 6,669 MiB | 6,622 MiB |
| Final over-budget amount | about 628 MiB | about 725 MiB |

The measured results do not show an improvement from lowering the stream target to 2,200 MiB. Test durations and sampled scene states are not perfectly identical, so this is not a controlled proof of regression; however, there is no evidence to justify lowering the stream budget further. Return to automatic streaming for the next experiment.

## Next steps

1. Restore the automatic stream budget (`-StreamBudget 0`, or omit the parameter). Do not lower it further; Test 02 did not improve the measured FPS/VRAM trend.
2. Keep Series S, full shadows, and all other settings fixed.
3. Run one separate descriptor-capacity diagnostic with `-UncappedViews` as the only changed variable. This is opt-in and may destabilize some drivers; stop and revert if it crashes or causes visual corruption.
4. Compare the descriptor startup warning, missing texture/UI views, FPS around the outdoor transition, VRAM and shared-memory trends, and stability. A warning disappearing alone is not proof of a performance fix.
5. Continue investigating geometry/layer-pool growth and resource retirement at source level. Patrick currently embeds a precompiled upstream runtime; PowerShell profile changes do not modify allocator algorithms.

## Correct Test 02 recovery command

Run after the game has exited:

```powershell
$root = "$env:LOCALAPPDATA\Patrick\Runtimes\VodkaNoMesh"
$logDir = Join-Path $root "logs"
$out = "$env:USERPROFILE\Desktop\Patrick-Test-2-Logs"

New-Item -ItemType Directory -Force -Path $out | Out-Null

$profile = Get-ChildItem $logDir -Filter "patrick-rdna1-profile-*.txt" -File |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $profile) {
    throw "No Patrick profile manifest found in $logDir"
}

Copy-Item -LiteralPath $profile.FullName -Destination $out -Force

$startLine = Select-String -LiteralPath $profile.FullName -Pattern "^StartedLocal=" |
    Select-Object -First 1

if (-not $startLine) {
    throw "Manifest has no StartedLocal timestamp: $($profile.FullName)"
}

$start = [datetime]($startLine.Line.Split("=", 2)[1])

$log = Get-ChildItem $logDir -Filter "larp-*.log" -File |
    Where-Object { $_.LastWriteTime -ge $start.AddMinutes(-1) } |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

if (-not $log) {
    throw "No matching LARP log found for manifest started at $start"
}

Copy-Item -LiteralPath $log.FullName -Destination $out -Force

$zip = "$out.zip"
Compress-Archive -Path (Join-Path $out "*") -DestinationPath $zip -Force

Write-Host "Manifest: $($profile.FullName)"
Write-Host "Runtime log: $($log.FullName)"
Write-Host "Archive: $zip"
```

If multiple test manifests exist, this selects the newest one; verify its `StartedLocal` timestamp corresponds to the 23:38 Test 02 run before uploading. If the manifest/log have been rotated or deleted, the Test 02 run needs to be repeated after fixing the collector.
