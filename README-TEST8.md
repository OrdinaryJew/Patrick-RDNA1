# Patrick Test 8 on the RX 5500 XT

The [Windows build for c1ac9d6b](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140) passed on December 19, 2026. The logs recorded 3,384 passes, 0 failures and 79 ignored tests. Shader verification passed. This optimized build uses 16 code generation units and disables link-time optimization. RX 5500 XT gameplay, FPS and VRAM results remain pending.

The [Windows staging test](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50507727729) used a mock launcher and checked both result archives, with and without a CSV. It also verified rejection of a modified executable.

The [automatic setup check](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50508127399) verified both real packages, staged the executable and reused the cache with a mock launcher.

## Update the test folder

Use Windows PowerShell with Git installed. The following commands create a separate branch checkout on first use and update it on later runs. Your old local branch and Test 6 folder stay in place.

```powershell
$repo = "$env:USERPROFILE\Documents\GitHub\Patrick-Test8-Auto"
if (Test-Path "$repo\.git") {
    git -C $repo pull --ff-only origin patrick-test8
} else {
    git clone --depth 1 --single-branch --branch patrick-test8 https://github.com/OrdinaryJew/Patrick-RDNA1.git $repo
}
if ($LASTEXITCODE -ne 0) { throw "Git update failed" }
Set-Location $repo
```

Warmup obtains the [verified build](https://github.com/OrdinaryJew/Patrick-RDNA1/actions/runs/50506043140/artifacts/17317910605) automatically. It checks the local package cache, then Downloads, then the public nightly.link mirror of the GitHub Actions artifact. The ZIP must match GitHub's recorded SHA-256 before extraction. GitHub lists January 2, 2027 as the expiration date. Keep the verified ZIP in `%LOCALAPPDATA%\Patrick\Test8\packages` for offline reuse. The scripts require your installed VodkaNoMesh baseline and your own game files.

## Warm up once

Close any running Patrick game. The staging script copies the installed VodkaNoMesh launcher, dependencies and data to a unique folder under `%LOCALAPPDATA%\Patrick\Test8`. It requires the existing Test 6 settings with texture detail one level down. It records the staged path in `current-runtime.txt`. The game executable defaults to `Desktop\GTA VI Game Files\game_scarlett_master.exe`. Use `-GameExe` to override it on either launch.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test8.ps1 Warmup
```

Enter the world, let shaders and pipelines settle, then exit cleanly. Use Run to reuse that folder and cache. Warmup creates a fresh copy each time.

## Measure the second launch

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test8.ps1 Run
```

Keep the Series S profile, automatic budgets, full shadows and Test 6 resolution and FSR settings unchanged. Hair tile shadows and pixel-shader waterfall preservation are enabled. GPU timestamps are off for the main comparison.

After entering the world, open a second PowerShell window.

```powershell
cd "$env:USERPROFILE\Documents\GitHub\Patrick-Test8-Auto"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test8.ps1 Capture
```

Capture targets the staged process by PID. It automatically reuses or fetches the official PresentMon 2.6.0 x64 executable and checks its SHA-256. You may use `-PresentMon` to select your own trusted executable. Stay still for two minutes, then repeat the Test 6 route for eight minutes. Keep F10 closed. Record matching video separately if possible.

## Collect after exit or a crash

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Test8.ps1 Collect
```

The Desktop archive `Patrick-Test8-Results-*.zip` includes staged logs, settings, build metadata and the capture when available. If PresentMon is missing, collect anyway. The report flags an incomplete capture. Confirm the CSV spans 600 seconds before comparing FPS. Collect before starting another run. The original installation remains available for Test 6.

## Building from source

Use `Build-Patrick-Test8.ps1` for a clean local build. The [candidate workflow](.github/workflows/patrick-test8-candidate.yml) runs the release build and tests in parallel. Its upload requires both to pass. The automatic setup uses the pinned c1ac9d6b build without compiling locally. Use `Stage-Patrick-Test8.ps1 -Zip <path>` for a different trusted candidate with matching patches.
