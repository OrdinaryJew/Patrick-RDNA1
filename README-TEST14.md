# Patrick Test 14 for the RX 5500 XT 8 GB

Start with **Reserve**. Compare **Async** under the same conditions. These builds need real gameplay validation on the target GPU. The targets are 20 average and 25 peak indoors, 20 average in free roam and at least 512 MiB of local headroom throughout measured gameplay.

[Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50634623527) · [Package identity](test14-artifact.json) · [Design, probes and repository review](docs/TEST-14-MEMORY.md)

The Windows candidate reported 3,408 tests passed, zero failed and 79 ignored. All 292 packaged shader files match Test 13. The automatic download uses a GitHub Actions artifact scheduled to expire January 19, 2027. Keep the verified local package after installation.
## 1. Install and warm up once

Close the game and OBS. Leave Test 13 installed. In Windows PowerShell with Git installed, run the following.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
if (Test-Path "$repo\.git") {
    git -C $repo switch patrick-test14
    if ($LASTEXITCODE) { throw "Branch switch failed" }
    git -C $repo pull --ff-only origin patrick-test14
} else {
    git clone --depth 1 --single-branch --branch patrick-test14 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE) { throw "Git update failed" }
Set-Location $repo
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Warmup
```

Warmup downloads and checks the pinned build through nightly.link. Dependencies and data come from your current Test 13 copy, with fallback through Tests 12–8 and VodkaNoMesh. Keep the existing FSR mode and texture detail one level down. The default game executable is GTA VI Game Files\game_scarlett_master.exe on your Desktop. Append -GameExe "D:\path\game_scarlett_master.exe" to Warmup and Run for a custom path. Let pipeline preparation finish, enter the world and exit normally. Repeating Warmup creates a fresh runtime. Saves in separate runtimes can diverge.

## 2. Launch a measured run

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run
```

Keep frame generation and recording off. Choose a repeatable save, weather, vehicle and route. Wait until the area is loaded.

## 3. Label each scene yourself

Open a second PowerShell window. Once indoors run the following and return to the game within eight seconds.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Capture -Scene Indoor
```

Stay indoors for two minutes. Wait until capture completes. Travel outside, finish loading and get ready for the same two-minute drive in each run. Start the next capture **only when you are actually in free roam**.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Capture -Scene FreeRoam
```

Optionally repeat in the slowest area with -Scene Demanding. A duration of 30 to 600 seconds can be requested with -Seconds. Keep durations equal between profiles. Avoid maps, menus and loading screens during the measurements. PresentMon is fetched automatically. The old -Route option is a separate timed schedule. Do not combine it with manual segments.

## 4. Collect before the next launch

After the captures finish, exit the game and run the following, even after a crash.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Collect
```

The Desktop Patrick-Test14-Results-*.zip contains the raw logs and per-scene results. Look in all-scenes.csv for the manually labeled summary. Upload the ZIP for analysis. If a capture failed, send the archive with the raw logs. A new launch archives the previous scene folders in the runtime.

## 5. Compare against the control

Repeat steps 2–4 with the following launch command. Reuse the same runtime.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Run -Tuning Async
```

| Tuning | Purpose |
|---|---|
| Reserve | Default. Async uploads, Fine geometry, earlier pressure response and smaller allocation blocks. May affect streamed detail. |
| Async | Test 13 Async policy with the new probes |
| AsyncFine | Async plus Fine geometry and alias packing only |
| Tight | Reserve with a 1,024 MiB category scaling input. Inspect texture loading. |
| Ring12 | Reserve with a smaller concurrent mesh ring. Check batch counts and frame times. |
| Shared | Reserve with limited small uploads moved to system RAM. Watch for PCIe stalls. |
| Relief | Reserve requesting 1664×936 output for this launch. Check resolution and image quality. |
| Trace | Reserve with GPU pass timing for a separate diagnostic run |

For an optional local comparison, give the control ZIP first. Replace these two filenames with your actual captures.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Compare-Patrick-Test14.ps1 -Baseline "C:\path\Async.zip" -Candidate "C:\path\Reserve.zip"
```

The comparison warns on greater than 5% lower average FPS or greater than 10% higher P95 frame time. It requires one complete matched capture per scene and leaves the memory verdict blank when either run has less than 90% telemetry coverage. Repeat the route before attributing small differences to the build.
