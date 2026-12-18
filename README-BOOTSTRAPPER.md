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


## Patrick v0.8.8 integration test branch

The `patrick-vodka-legacy-integration` branch now has a pinned test-build path for the **Vodka Legacy v0.8.8 Windows x64 preview**. It downloads the upstream release ZIP, verifies its published SHA-256 digest, stages the runtime, and embeds it into Patrick.exe. The updater does not change the main branch or publish a release.

Run from the repository root in PowerShell:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\\Build-Patrick.ps1"
```

The first build downloads the approximately 201 MB upstream runtime archive. Keep your current working Patrick.exe and runtime as a rollback. v0.8.8 is a preview: it includes upstream CPU preparation, frame pacing, streaming, pipeline/driver caching, memory-pressure and AMD compatibility changes, but RDNA1 lighting, long-session stability and performance are not guaranteed. The upstream release notes explicitly describe limited physical-GPU coverage. Do not replace your stable build until you compare results.

Upstream release and exact package: https://github.com/cgz12345/vodka-legacy/releases/tag/v0.8.8
Pinned archive SHA-256: `5bae52410780a4f5446ac9d705e174f38271b0d4c90e0e66b4303fff6812b8cd`
