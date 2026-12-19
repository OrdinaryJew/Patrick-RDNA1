# Patrick Test 6 benchmark — allocator pressure baseline

- Baseline branch: `patrick-lighting-vram-optimization`
- Test 8 comparison branch: `patrick-test8-render-memory-correctness`
- Runtime: Patrick Test 6, Vodka No-Mesh v0.8.8-derived candidate
- GPU: AMD Radeon RX 5500 XT 8 GB (RDNA1)
- CPU/RAM: Ryzen 5 3600 / 32 GB
- Console profile: Series S
- Shadows: full (`ShadowMode=0`)
- Test 6 texture detail: one level down
- Stream/card budgets: automatic
- Early stream pressure margin: 5%
- Runtime patch: early middle-band texture thinning; existing pressure, paging and margin code retained

## Run records

Two Test 6 gameplay runs were completed. Run 1 did not have a PresentMon capture. Run 2 had a PresentMon capture, so the two runs cannot be compared with equivalent frame-time data.

The runtime logs show both runs encountered VRAM pressure. Approximate peak reported card usage was 6,966 MiB in run 1 and 7,271 MiB in run 2. The corresponding reported budgets near those peaks were approximately 7,003 MiB and 6,946 MiB. Maximum `no_room` counts were approximately 585 and 766; shared GPU memory reached approximately 1,876 MiB and 1,936 MiB respectively.

Run 2 PresentMon capture:
- 7,965 frames over approximately 8 minutes.
- Whole-capture average: approximately 16.6 FPS.
- Average excluding the first minute: approximately 15.6 FPS.
- Median frame rate excluding the first minute: approximately 16.8 FPS.
- 95th-percentile frame time: approximately 99.6 ms.
- 99th-percentile frame time: approximately 119.0 ms.
- Later capture minutes fell to approximately 11–13 FPS.

## User-supplied Test 6 footage

The footage uploaded as `2026-12-18 16-10-25.mp4` provides a visual baseline. At the sampled indoor scene, its overlay showed approximately 15 FPS / 65.6 ms, GPU 100%, dedicated VRAM 6.5 GB against a 6.6 GB target and 6.8 GB DXGI budget, and shared GPU memory around 1.7 GB. A later outdoor sample showed approximately 11 FPS / 90.2 ms and dedicated VRAM around 7.0 GB against a 6.6 GB target.

These are single-frame overlay readings from the supplied video, not peak/session averages. Use the same scene, camera, lighting and route for Test 8 visual comparisons.

## Interpretation

Test 6 compiled, passed its targeted card-memory tests, and installed successfully. It did not establish a durable VRAM fix. Both runs continued to show pressure; run 2's peak card usage was higher. The test did not include a matched PresentMon baseline for run 1, so no run-to-run FPS improvement is claimed.

The result supports investigating allocator/heap sizing, compaction and trimming, geometry tile heap placement, resource retirement, and more detailed residency telemetry. The texture-detail change from Test 5 is a visual-quality confound when comparing against Test 5, but it is the fixed setting to preserve for Test 8.

## Limitations

The numerical runtime metrics above are approximate values transcribed from the Test 6 analysis, not a fresh re-parse of the original ZIP/CSV attachments in this commit. Preserve the original raw captures separately for future recalculation.
