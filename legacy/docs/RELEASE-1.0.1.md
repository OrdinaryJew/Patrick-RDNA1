# Patrick 1.0.1 — experimental RDNA1 compatibility release

See the [published release](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.1) for downloads and the [development log](development-log.md) for benchmarks and test history.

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

Local output: Patrick.exe, Patrick.exe.sha256 (maintainer integrity record), RELEASE-1.0.1.md (build and publishing instructions). **Only Patrick.exe needs to be uploaded as the release asset.** Release runtime executable SHA-256: 9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7. ZIP SHA-256: a5c5665233fb49a3deed5a77829f92e45afcac100e505082fed4a37586682169.

## Local verification

1. Review Windows desktop validation workflow; do not ship a failed package. The legacy Victory source CI remains red and is not the bundled final 1.0.1 runtime. Run Patrick.exe locally. The install is separate from 1.0, preserves existing launcher UserData, and uses a version-specific cache. Verify your own local saves are backed up.
2. Select your own local application folder and Release 1664×936, Series S. Enable benchmark for the final opening and optional manual segments; Ctrl+Shift+1 starts a five-minute segment, Ctrl+Shift+0 cancels. On exit the benchmark ZIP is saved to Desktop. First-run settings/cache may differ from the warmed benchmark. Check visual quality and successful quit. A non-benchmark run requires no PresentMon download.
3. In Settings, run **Preload shaders** with the chosen folder and resolution. Verify that no separate console or game window opens, the in-launcher status updates, and the launcher remains responsive. Leave Patrick open until preparation finishes; game launch and update installation are blocked meanwhile. Check both successful and failed preparation when practical. The shader diagnostic output is saved under `%LOCALAPPDATA%\Patrick\UserData\ShaderLogs`.
4. Verify the automatic benchmark ZIP and any manual segments. The Desktop archive and its companion folder use `Patrick v1.0.1 - yyyy-MM-dd HH-mm-ss-fff log.zip` (folder omits .zip); historical Test 16 exports retain their original names. Existing exports are not overwritten. Verify SHA-256 with `Get-FileHash Patrick.exe`. Test 720p/profile switch, saved preferences, clean start, existing user data, and update check. Confirm the executable has version 1.0.1.
5. Keep the source for the exact final 1.0.1 runtime build, upstream credits and notices accessible. See [credits and source](../README.md), [asset policy](asset-policy.md), and [candidate build](https://github.com/OrdinaryJew/Patrick-RDNA1/commit/5806dd798f8cc609c9e94d33e8e1f4915ab72b12). Check third-party redistribution terms before uploading binary assets.

Runtime install validation ensures file hashes match the embedded manifest and preserves previous damaged installs for recovery. The updater validates the SHA-256 of the new EXE using GitHub’s asset digest (or a checksum sidecar if no digest exists), and retains an EXE backup; it does not guarantee automatic recovery from every startup error.
