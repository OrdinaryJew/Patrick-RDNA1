# Patrick 1.0.2 · Test 62

Test 62 brings selected Larp-Navi mesh and lighting changes into Patrick. The default is the **Stock Series S display profile** you tested in Navi, with a 1280×720 input, 1920×1080 output, FSR Quality and frame generation off. Patrick retains its asset cache, mesh expansion, shadow submissions and static geometry diagnostics. The comparison needs measurements on the RX 5500 XT.

## Run on Windows

Close the previous game and launcher. Keep the installed release, normal save and SharedCache. In the Patrick checkout, run

~~~powershell
git switch prerelease-1.0.2
git pull --ff-only origin prerelease-1.0.2
.\Patrick-Test62.cmd
~~~

Check for **Test 62** and **`ea972d8ae7df`**. Use the same save, route, camera and time of day. Close OBS for timed drives.

| Menu | Run | Use |
|---|---|---|
| 1 | Prepare | Verify AMD's loader and upscaler and check the existing shader cache. Run once. |
| 2 | FSR Diagnostic | Check mesh quality, lighting, asset generation and the original draw sample counts. |
| 3 | FSR Clean | Measure frame times with diagnostic profiling off. Use this drive to compare with Navi. |
| 4 | Recover | Recover an interrupted Patrick capture. |
| 5 | Exit | Close this menu. |
| 6 / 7 | Native Diagnostic / Clean | Render at native 1080p with the same mesh and lighting changes as 2 / 3. |
| 8 | External Larp-Navi | Record frame timings from the one running larp.exe process. Launch Navi yourself first. |

**Start with 1, then 2.** Patrick records the first eight minutes automatically. At the normal checkpoint press **Ctrl+Shift+1** once and drive for **three minutes**. **Ctrl+Shift+0** cancels the marked segment. Wait for the end tones, exit normally and keep the launcher open until the Desktop ZIP is ready. Note the time of missing meshes, flickering edges, washed-out surfaces or unusually dark transitions. Compare a stationary view and a camera turn in both games. Screenshots help check detail at the same distance.

For the performance comparison, repeat with **3**, then close Patrick's game. Open Larp-Navi with the same Stock Series S preset, 1080p FSR Quality and frame generation off. While it is running, return to the Patrick menu and choose **8**. Wait for the recorder to arm, use the same hotkey at the same checkpoint, then exit Navi normally after the three-minute segment. This option saves a separate timing ZIP. It cannot read or verify Navi's preset. Include its version and settings when sharing the ZIP. One drive in each runtime gives an initial comparison. Repeated warm drives help separate differences from changes in traffic or weather.

## Reading the evidence

- In Patrick's `resolution.csv`, check `FsrQualityVerified` on options 2 and 3. Patrick requires a successful SDK dispatch at the expected sizes. A fallback, a skipped dispatch or mixed sizes disqualifies the FSR comparison. The native control uses `FirstQueryPin` instead.
- Compare the manual `scene-summary.csv` in both timing ZIPs. Check `Complete`, frame coverage, average FPS, slowest 1%, worst 30 seconds and P99 frame time. Check `MissingMs` and the external recorder status. The diagnostic drive includes extra work. The old native Test 60 drive is a separate reference.
- The renderer log shows the actual mesh output size, slot count and pool size. Check `test62-indirect.csv` for clamped group counts. Extra capacity helps only draws that use it.
- `test62-depth.csv` uses the original private 1080p reference grid. `test62-scene.csv` and `test62-scene-models.csv` report samples passing on the original draw. The guardrail reports list candidates. These tests cannot establish visible asset identity or full live replacement.

The first FSR preparation downloads about 55 MiB from the [pinned AMD SDK](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/7539ae8b6568ad29ed78a753404351daf3b5cca7/Kits/FidelityFX/signedbin). Patrick checks both SHA-256 digests and AMD signatures, then reuses the verified files under Test62 in LocalAppData. It never needs a DLL copied from another installation. Options 6 and 7 do not need FSR. The [Test 61 guide](../test61/README.md) remains available for the previous renderer.

[Implementation and limits](../../docs/development-log.md#test-62-implementation) · [Build identity](build.json) · [Renderer patch](runtime.patch)
