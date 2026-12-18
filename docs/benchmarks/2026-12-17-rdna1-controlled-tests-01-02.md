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

Evidence received:
- Video: `2026-12-17 23-38-50.mp4` (7:16.8 capture).
- Uploaded archive: `Patrick-Test-2-Logs.zip`.

The uploaded Test 02 archive contains only an empty directory entry; it contains no runtime log or profile manifest. Therefore the 2,200 MiB setting, runtime identity, session-watch measurements, and exit status cannot be independently confirmed from the archive. The launch command requested 2,200 MiB, but the run's actual applied configuration must remain **unverified** until its manifest/log are recovered. Do not compare Test 02 FPS or VRAM numerically yet.

### Why the log collection command failed

The experimental launcher writes profile manifests under:

```text
%LOCALAPPDATA%\Patrick\Runtimes\VodkaNoMesh\logs
```

The earlier collector searched the runtime root without `-Recurse`, so it could not find the manifest. The archive was consequently created empty. The runtime logs may still be present in the `logs` subfolder.

## Next steps

1. Recover Test 02's files from the runtime `logs` directory. Do not rerun the game yet; first check whether the completed run's manifest and log still exist.
2. Validate that the recovered manifest says `StreamBudgetMiB=2200`, `Console=series-s` (if recorded by the updated profile), `ShadowMode=0`, and `UncappedViewsDiagnostic=False`. The current script version may not yet record the console value; if absent, treat Series S as confirmed by the launch command, not by the manifest.
3. Parse the matching runtime log for session-watch FPS, dedicated memory, DXGI budget, shared GPU memory, geometry, streamed textures, title copies, retirement queue, descriptor warnings, and the scene-break sample.
4. Compare Test 02 against Test 01 only after matching log and manifest are recovered. Keep the video observations separate from instrumented measurements.
5. If Test 02 confirms the 2,200 MiB budget but shows similar VRAM/FPS behavior, restore automatic streaming and proceed to a separate descriptor-capacity diagnostic with `-UncappedViews` as the only changed variable. That probe is experimental and must remain opt-in; do not combine it with another budget change.
6. Do not claim an allocator fix. Patrick currently packages a precompiled upstream runtime; profile changes and diagnostic runs do not modify its allocator implementation.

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
