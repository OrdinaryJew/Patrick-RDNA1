# Patrick single-file runtime executable

`Patrick.exe` contains the complete distributable VodkaNoMesh runtime as an embedded compressed resource. No GitHub Release lookup, network download, or separate runtime ZIP is needed at launch.

## Build

The complete runtime must be present at `dist\Runtimes\VodkaNoMesh`. Run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Build-Bootstrapper.ps1
```

The build script stages the runtime, excludes generated `cache`, `data`, and `logs` directories plus local config/markers, compresses it, embeds it in the executable, and publishes a self-contained Windows x64 `Patrick.exe`.

## Launch behavior

On first launch, Patrick extracts the embedded runtime into:

`%LOCALAPPDATA%\Patrick\Runtimes\VodkaNoMesh`

It validates the required launcher files. It stores a SHA-256 marker for the embedded runtime archive. On later launches, if the marker and required files match, extraction is skipped.

If a different Patrick.exe contains a new runtime, it updates runtime files while preserving the user's `cache`, `data`, `logs`, and `vodka-nomesh-config.json`.

The runtime still needs to be extracted on disk because Windows loads its DLLs and executable files from disk. The user downloads only one EXE.
