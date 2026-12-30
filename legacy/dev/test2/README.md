# Patrick 1.0.2 · Test 2

Windows prerelease for an existing [1.0.1 installation](https://github.com/OrdinaryJew/Patrick-RDNA1/releases/tag/v1.0.1). Start with **Control**, then run **Throughput** over the same five-minute drive. Keep regular gameplay in Patrick.exe. Each test starts from a verified private copy of the 1.0.1 save and settings. Test progress stays in that run.

## Setup

Run the installed release once, confirm the save and exit both the game and Patrick. Use ordinary Windows PowerShell with Git installed.

~~~powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-102"
if (!(Test-Path "$repo\.git")) {
    git clone --single-branch --branch prerelease-1.0.2 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
    if ($LASTEXITCODE) { throw 'Clone failed' }
}
Set-Location -LiteralPath $repo
if ((git branch --show-current) -ne 'prerelease-1.0.2') { throw 'Check the branch before updating.' }
git pull --ff-only origin prerelease-1.0.2
if ($LASTEXITCODE) { throw 'Resolve the update error first.' }
~~~

The default game path is `Desktop\GTA VI Game Files\game_scarlett_master.exe`. Append `-GameExe "D:\path\game_scarlett_master.exe"` to both commands if necessary. The first command retrieves and verifies the Windows candidate and prepares shaders. Allow it to finish. Use the same pair for each profile, changing the trial in both commands. Preload once per trial and build.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Start.ps1 -Trial Control -Preload
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Start.ps1 -Trial Control -Scene Driving
~~~

Wait for the world to settle. Use the same vehicle, starting point, camera, weather and route as closely as possible. Press **Ctrl+Shift+1** when ready and drive for five minutes. Wait for the finish tone, then exit normally and wait for the Desktop ZIP. The independent eight-minute capture starts at the first present, so it can include menus and loading. You can overlap both. Use **Ctrl+Shift+0** to cancel only the active manual recording.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Start.ps1 -Trial Throughput -Preload
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Start.ps1 -Trial Throughput -Scene Driving
~~~

Repeat in reverse order for a stronger comparison. Keep caches between runs. Avoid OBS and GPU timing for scored drives. Report missing geometry or flicker even if a trial feels faster. Share the Desktop ZIPs privately. Logs can contain local paths. Reports exclude save files.

## Trial matrix

| Trial | Scene | Output | What to compare |
|---|---|---|---|
| Control | Driving | 1920×1080 | Release memory policy, FSR, indexed mesh, full shadow draws and no generated frames |
| Throughput | Driving | 1920×1080 | Mesh root reuse, scoped argument barriers and ordered index work |
| Reference | Driving | 1664×936 | Prior output under the new instrumentation |
| FullHD | Driving | 1920×1080 | Alias for Control with a separate cache. Skip if Control is complete. |
| Room | Camera | 1920×1080 | Diffuse light history, stability and glow around bright windows |
| Atlas | Camera | 1920×1080 | Shadow boundaries on vehicles, trees and buildings as the camera turns |
| Trace | Aim | 1920×1080 | Pixel and compute shader binding samples near focus markers. Diagnostic overhead expected. |

The output is the requested display size. The renderer can choose a smaller internal resolution. Inspect `resolution.csv` for the sizes observed in the runtime log. Control and Reference differ only in output size. The runtime rejected 1600×900 during the first Control run. Pull the latest branch before comparing trials. All profiles retain the baseline texture drop of one level. Scene labels also accept Mission, Cinematic and Mixed. They annotate the run without changing the save or position.

## Visual tests

Use Control first for a matching video. For Room and Atlas repeat the same slow pan from the bedroom curtains past the fan to the bare orange wall. Hold for five seconds and pan back twice. Walk outside and inspect a parked vehicle and tree shadows. Mark sudden changes with **Ctrl+Shift+3** for lighting and **Ctrl+Shift+4** for shadows. Video is separate. A short visual run may report a partial startup benchmark.

For Trace, aim normally for at least seven seconds, activate focus and press **Ctrl+Shift+2** immediately as the blocks appear. Hold for two more seconds. Wait at least seven seconds with the ability off and repeat in the pickup. Capture a short video. Exit after the second reproduction. If markers were late, report the video times.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Start.ps1 -Trial Trace -Preload
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Start.ps1 -Trial Trace -Scene Aim
~~~

## Reading reports

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "& .\dev\test2\Compare.ps1 | Format-Table Trial,Internal,Output,FPS,Worst30s,P95ms,Over100ms,HeadroomMiB,WorkingSetMiB,PrivateMiB -AutoSize"
~~~

Compare reads uncompressed Test 2 Desktop reports. It lists complete manual segments matching the requested scene (Driving by default), with verified output, zero generated-frame delta and profiling off. It excludes Trace and automatic startup. Check Build, Run, route and image quality before comparing. Missing RAM or timing data stays unknown. Use `-ProfileGpu` only on a separate diagnostic run.

- `native-summary.csv` in each segment gives counter differences and per-frame rates. Process working set measures resident pages, private bytes measure private committed memory and local GPU budget headroom measures VRAM. These metrics overlap and should be read separately. Process samples target the staged executable roughly once a second.
- `marker-bindings.csv` compares 6 to 3.5 seconds before each marker against 1.5 seconds before through 1 second after. A new signature near a marker is a lead. Repeat it before inferring causality. `native.bindings.csv` samples one bind per shader, stage and viewport per 250 ms bucket, up to 1,024 signatures per bucket and 300,000 rows. It records up to 12 declared table entries as slot, offset in DWORDs, access class, format and view dimension. Compute viewport 0×0 is intentional. This does not capture texture contents, every dynamic index or GPU completion time.
- `status.txt` flags incomplete captures. If the trace cap was reached, start the next reproduction sooner. The desktop ZIP is finalized after checking the entry count.

## Maintenance

If automatic download fails, sign in to [the pinned native run](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50925067455) and download the Patrick-102-T2 artifact. Put the original ZIP in Downloads or pass `-CandidateZip "D:\path\candidate.zip"` on each invocation. Keep a private copy before GitHub expires the artifact. The launcher checks the archive, executable and Test 2 patch. The [pin](build.json) identifies the build. The shared scripts under dev/test1 apply the Test 1 base then the incremental Test 2 patch. The release builder remains unchanged.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Clear-Caches.ps1
~~~

This previews recognized Test 2 cache directories. Add `-Delete` to confirm each removal, including downloaded packages if selected. The script leaves Test 1, global driver caches, the installed release and saved runs alone. Each invocation stores a runtime and private user data beneath `%LOCALAPPDATA%\Patrick\Prerelease-1.0.2\Test2\Runs`. Review disk use separately. See the [development log](../../docs/development-log.md) for earlier measurements.

## Prepare all Test 2 profiles

From the updated prerelease checkout with the game closed, run the following command once to queue every profile in this generation. It shows scan progress, elapsed time and a summary per profile. Existing caches are retained. Older builds require their pinned ZIP or a cached copy.

~~~powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\dev\test2\Start.ps1 -PreloadAll
~~~
