# Patrick — second release candidate (Test 16 RC2)

Status: compiled and pinned; hardware validation pending. Source integration into main is pre-release only. Do not publish or tag a stable release until the hardware and desktop packaging gates pass.

## Test 16 RC1 hardware evidence

RX 5500 XT 8 GB, Ryzen 5 3600, driver 32.0.21045.35002, matching executable hash, output 1664x936, FSR, same source build. All four completed approximately 480 seconds with exit code 0 and no reported PresentMon stderr. No fatal error or device-loss event observed. The sequence timing was not identical (Release spent more time at 30 FPS before the world).

| Profile | Entire opening FPS | GPU-heavy FPS* | Worst rolling 30s FPS | p95 frame ms | >100ms frames | Minimum sampled headroom MiB | At/over budget ticks % | Below 512 MiB ticks % |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Release | 22.61 | 18.86 | 14.87 | 68.56 | 33 | -276 | 9.12 | 25.12 |
| Reserve | 21.27 | 18.37 | 13.50 | 73.61 | 42 | -518 | 19.80 | 63.12 |
| Control | 20.59 | 18.25 | 12.17 | 77.01 | 48 | -658 | 28.37 | 63.23 |
| Spill | 19.68 | 17.22 | 11.97 | 84.51 | 100 | -414 | 22.59 | 66.77 |

*GPU-heavy: frame-interval weighted FPS across 10-second bins where GPU busy time exceeds 80% of frame intervals. This is a diagnostic proxy, not a matched-scene performance result. Worst 30s counts presents in rolling whole-second windows. Minimum headroom is interval low, not merely point-in-time sample. VRAM figures use the process's dynamic DXGI budget, not the physical 8 GB capacity.

Release has the lowest over-budget tick fraction and best tails, but doesn't meet +512 MiB minimum headroom or 21+ gameplay FPS. Admission reserve reached 763 MiB; shared admitted counter reached 371200 KiB (below 768 MiB ceiling); no paging failures or pool refusals recorded. Hence keep shared capacity unchanged and avoid aggressive new eviction/quality changes.

## Final code and runtime changes

- Opt-in RC2 policy aims at 1024 MiB predicted headroom, bounded by the lesser of 1024 MiB and one-sixth of the observed budget. Grow faster if predicted room is under 256 MiB; require sixty consecutive recovery ticks before relaxing. Apply reserve cap consistently to target. The existing fence/reference-safe slab reclamation starts earlier. No live allocations are force-freed.
- Reference profile keeps RC1 policy for isolation. Both retain the same resolution, mesh, lighting, shadows, reflections, and 768 MiB cumulative shared upload ceiling. No guarantee that admission reserve equals physical savings.
- Block accidental benchmarking of stale staged executable/patch; stage a new isolated copy from the prior Test 16 runtime when available. Previous runtime/save stays intact.
- Include GPU-heavy and worst-30-second FPS in scene summaries, classify runtime warnings and persist capture exit status. Opening remains eight minutes; optional repeated five-minute manual captures.
- Retain host DLL access policy and RT capability checks. Warn about descriptor capacity/null views, missing ambient views and dropped indirect commands. These are upstream compatibility constraints; do not silence them or run invalid work. Visual correctness needs hardware review.

## Stable release gate

- [x] Verified Windows candidate + tests; [build 50719144857](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50719144857), capture/launcher/source-policy checks passed, candidate archive and executable SHA-256 pinned in `test16-artifact.json`.
- [ ] Complete matched Release opening; Reference if necessary.
- [ ] Confirm 1664x936, no material missing textures/UI/lighting, no unexpected device loss.
- [ ] 20–30 minute free-roam soak, GPU-heavy and VRAM measurements. Check memory pressure in demanding areas.
- [ ] Meet 512 MiB minimum headroom, zero over-budget ticks, 21+ gameplay FPS and 15+ worst rolling 30s or explicitly approve a documented experimental-release exception.
- [ ] Review source integration into main as pre-release, preserve upstream attribution and asset policy. No proprietary files, user logs, private paths or saves in Git.
- [ ] Complete the [desktop package checks](PRE-RELEASE-1.0.1.md).
- [ ] Publish release only after explicit approval and record verified source/ZIP hashes.


## Final decision

RC2 opening completed: 22.53 FPS, 18.01 GPU-heavy, 13.53 worst 30s, −244 MiB minimum headroom, 5.83% at/over budget. Maintainer approved an experimental 1.0.1 release despite unmet performance/headroom thresholds. Stable quality claims and long-duration validation are not established. See [release checklist](RELEASE-1.0.1.md).
