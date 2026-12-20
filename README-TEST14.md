# Patrick Test 14 for the RX 5500 XT 8 GB

Start with **Reserve**. Compare **Async** under the same conditions. These builds need real gameplay validation on the target GPU. The targets are 20 average and 25 peak indoors, 20 average in free roam and at least 512 MiB of local headroom throughout measured gameplay.

[Windows candidate](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50634623527) · [Package identity](test14-artifact.json) · [Design, probes and repository review](docs/TEST-14-MEMORY.md)

The Windows candidate reported 3,408 tests passed, zero failed and 79 ignored. All 292 packaged shader files match Test 13. The automatic download uses a GitHub Actions artifact scheduled to expire January 19, 2027. Keep the verified local package after installation.

## Already using Test 14?

Close the game, collect any outstanding captures, then run the following in PowerShell. The executable and shader pack are unchanged. Skip Warmup if Test 14 is already staged.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
git switch patrick-test14
if ($LASTEXITCODE) { throw 'Branch switch failed' }
git pull --ff-only origin patrick-test14
if ($LASTEXITCODE) { throw 'Update failed' }
```

Continue with step 2.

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

Run verifies PresentMon and waits for its trace session before launching. Close other vodka.exe instances first. Leave the launch window open, play normally and quit the game. No second window, keys, timer or Collect command is needed. If trace setup fails, check the diagnostic message and retry from an administrator PowerShell window.

The launcher waits for PresentMon to finish and writes Patrick-Test14-Results-*.zip to the Desktop, including available diagnostics after a game crash. Wait for the ZIP path before closing PowerShell. If interrupted, use Test14.ps1 Collect before relaunching. Warmup stays separate.

The raw CSV covers vodka.exe, including menus, loading and gameplay. The summary uses the busiest swap chain. Check per-second.csv, performance-windows.csv and capture-clock.txt for gaps and timing. Memory alignment is approximate. A full-session average cannot identify rooms or driving conditions. No video is recorded.

## 3. Compare another profile

Repeat the same route and settings with the following command.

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

## Optional manual scene scoring only

For labeled scenes, launch with Run -ManualCapture and follow the manual procedure below. Skip this section for automatic runs.

### Start PresentMon once per game launch

Open a second Windows PowerShell window after loading into gameplay.

```powershell
Set-Location "$env:USERPROFILE\Documents\GitHub\Patrick-Test14"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Capture -Marked
```

Wait for Ready. Leave that window open and return to the game. Use the number row above the letters. Each segment lasts 120 seconds and starts immediately on the keypress.

| Shortcut | Start when |
|---|---|
| Ctrl+Shift+1 | Inside the loaded interior |
| Ctrl+Shift+2 | Outdoors and ready for your free-roam drive |
| Ctrl+Shift+3 | In the demanding area |
| Ctrl+Shift+0 | Cancel the active sample if interrupted, then start that scene again |

One beep means the sample started. Two higher tones mark completion. A low tone means cancellation or an unavailable selection. Console messages also show status. Wait for completion before leaving each scene. Travel and menus between samples stay in the raw CSV and are excluded from scores. Each scene can finish once per run. You can skip a scene. The capture ends on game exit or after 30 minutes. Leave the recorder open until it finishes. For a shorter test add -Seconds 60 to the capture command.

The recorder registers only the four shortcuts during the capture and uses Windows performance counter ticks to match them to PresentMon 2.6. The ZIP includes continuous.csv and markers.csv. Empty or partial captures retain diagnostics. If a shortcut conflicts with another app, close it and retry. The separate -Scene Indoor, -Scene FreeRoam and -Scene Demanding commands remain available as a fallback on a fresh launch. The older -Route schedule only guesses the locations by elapsed time.

### Collect before the next launch

After the captures finish, exit the game and run the following, even after a crash.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test14.ps1 Collect
```

The Desktop Patrick-Test14-Results-*.zip contains the raw logs and per-scene results. Look in all-scenes.csv for the manually labeled summary. Upload the ZIP for analysis. If a capture failed, send the archive with the raw logs. A new launch archives the previous scene folders in the runtime.

For an optional local comparison, give the control ZIP first. Replace these two filenames with your actual captures.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Compare-Patrick-Test14.ps1 -Baseline "C:\path\Async.zip" -Candidate "C:\path\Reserve.zip"
```

The comparison warns on greater than 5% lower average FPS or greater than 10% higher P95 frame time. It requires one complete matched capture per scene and leaves the memory verdict blank when either run has less than 90% telemetry coverage. Repeat the route before attributing small differences to the build.
