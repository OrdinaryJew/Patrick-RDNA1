# Patrick single-file launcher: fast startup build

This patch keeps the new dark Patrick launcher UI and changes runtime preparation:

- The runtime archive, manifest, and version marker are embedded in `Patrick.exe`.
- The archive hash is calculated during the build only.
- On ordinary launches, Patrick reads the tiny embedded version and manifest, then checks installed file existence and sizes. It does not open, copy, decompress, or hash the embedded ZIP when the installed runtime matches.
- On first launch or when files/version are missing, it extracts the embedded ZIP to a staging directory, validates the staged files, copies them into `%LOCALAPPDATA%\Patrick\Runtimes\VodkaNoMesh`, validates the installation, then writes the version marker last.
- Existing `cache`, `data`, `logs`, and `vodka-nomesh-config.json` are preserved.
- The visible interface says Patrick / GAME LAUNCHER / PLAY; implementation-specific names are not shown during normal operation.

Build from the repository root with:

`powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Build-Bootstrapper.ps1`

The runtime source must be present at `dist\Runtimes\VodkaNoMesh`.
