# Patrick 1.0.1 — experimental RDNA1 compatibility release

Runtime selected: Test 16 final 1.0.1 runtime, source build 5806dd798f8cc609c9e94d33e8e1f4915ab72b12. No changes to the tested runtime binary. final 1.0.1 runtime was chosen by the maintainer after testing rather than delaying release for further memory experiments.

## Results (RX 5500 XT 8 GB, matched opening protocol)

| Metric | initial 1.0.1 candidate | final 1.0.1 runtime |
|---|---:|---:|
| Opening presents FPS | 22.61 | 22.53 |
| GPU-heavy FPS | 18.86 | 18.01 |
| Worst sustained 30s FPS | 14.87 | 13.53 |
| P95 frame interval ms | 68.56 | 72.21 |
| Over 100 ms frames | 33 | 45 |
| Minimum interval headroom MiB | -276 | -244 |
| At/over budget ticks | 9.12% | 5.83% |
| Below 512 MiB ticks | 25.12% | 21.27% |

final 1.0.1 runtime opening complete (479.74s, 10,817 presents, 10,680 memory samples, 476.37s covered). Zero ERROR or panic/device-loss lines in collected runtime warning summary; compatibility warnings remain. The full target (21 gameplay FPS, 15 demanding FPS, 512 MiB headroom, zero over-budget ticks) was not met. This is an explicit experimental-release exception, not a memory fix or guarantee of stability. A 20–30 minute save soak, independent hardware configurations, and desktop launcher gameplay remain unverified. Whole opening averages include opening menus; do not conflate with steady gameplay. 720p and Series X options are experimental.

## Build on Windows

Install Git and .NET 8 SDK x64. Keep the verified final 1.0.1 runtime candidate ZIP available (the Actions artifact expires in January 2027; preserve a private copy). Pull main, not the historical Test 16 branch, for desktop package changes:

~~~powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-RDNA1"
if (!(Test-Path "$repo\.git")) { git clone https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo }
else { git -C $repo pull --ff-only origin main }
if ($LASTEXITCODE) { throw 'Git failed' }
Set-Location $repo
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Patrick.ps1
~~~

If the candidate cannot be downloaded, pass -CandidateZip with your exact downloaded ZIP. The clean original dependency archive is verified against its pinned SHA-256; if its download fails, provide the official v0.8.8 archive via -DependencyZip. No previous runtime install is used to package the executable. Output defaults to Desktop\Patrick-1.0.1. Existing Patrick.exe is not overwritten; use -OutputDirectory to make a fresh package.

Files: Patrick.exe, Patrick.exe.sha256, RELEASE-1.0.1.md. Release runtime executable SHA-256: 9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7. ZIP SHA-256: a5c5665233fb49a3deed5a77829f92e45afcac100e505082fed4a37586682169.

## Automated package verification

The corrected [Windows package validation](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50725840524) downloaded and verified both archives, compiled the active WPF project, published Patrick.exe, checked the clean install and second launch without game files, and verified the final EXE checksum. [Profile fixture checks](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50725166038) passed for all runtime profiles and persistent settings. The inherited, unbundled Victory workspace's strict CI reported further unrelated Clippy diagnostics (including raw pointer API and enum-size issues); it remains a separate outstanding maintenance task. Do not treat the desktop validation as actual GPU gameplay testing.

## Before publishing

1. Review Windows desktop validation workflow; do not ship a failed package. The legacy Victory source CI remains red and is not the bundled final 1.0.1 runtime runtime. Run Patrick.exe locally. The install is separate from 1.0, preserves existing launcher UserData, and uses a version-specific cache. Verify your own local saves are backed up.
2. Select your own local application folder and Release 1664×936, Series S. Enable benchmark for the final opening and optional manual segments; Ctrl+Shift+1 starts a five-minute segment, Ctrl+Shift+0 cancels. On exit the benchmark ZIP is saved to Desktop. First-run settings/cache may differ from the warmed benchmark. Check visual quality and successful quit. A non-benchmark run requires no PresentMon download.
3. Verify SHA-256 with Get-FileHash Patrick.exe. Test 720p/profile switch, saved preferences, clean start, existing user data, and update check. Confirm the executable has version 1.0.1.
4. Create GitHub release tag v1.0.1 targeting the exact final tested main commit, attach Patrick.exe, Patrick.exe.sha256 and these notes. Mark as experimental in notes. Do not include game files, user saves, cache contents, videos, logs or raw telemetry. No release published automatically.
5. Keep the source for the exact final 1.0.1 runtime build, upstream credits and notices accessible. See [credits and source](../README.md), [asset policy](asset-policy.md), and [candidate build](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/5806dd798f8cc609c9e94d33e8e1f4915ab72b12). Check third-party redistribution terms before uploading binary assets.

Runtime install validation ensures file hashes match the embedded manifest and preserves previous damaged installs for recovery. The updater validates the SHA-256 of the new EXE and retains an EXE backup; it does not guarantee automatic recovery from every startup error.
