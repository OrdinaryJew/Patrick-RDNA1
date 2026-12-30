# Third-party notices

Patrick Test 64 builds a modified version of [Larp-Navi v17.6](https://github.com/kazin1898/Larp-Navi/tree/eefd504ae69929e47e9a705726d6ac64a4a0a27a) by kazin1898 and contributors, based on LarpCity and earlier work. See the [full upstream credits](https://github.com/kazin1898/Larp-Navi/blob/eefd504ae69929e47e9a705726d6ac64a4a0a27a/CREDITS.md) for individual authors, patches, projects and their provenance. The base Rust workspace declares GPL-3.0-or-later. Patrick includes the [GNU GPL v3](LICENSE) and supplies the upstream license and credits with the runtime.

The [source pin](engine/navi.json), [submodule](.gitmodules), [modifications](engine/), [helper source](tools/PatrickAmd.cpp) and [build script](Build-Patrick.ps1) identify the sources for this test. Use the Patrick commit in [build.json](launcher/build.json) to reproduce the runtime. The pinned Rust dependency graph and replacement shader sources are in the upstream tree. Their respective notices and licenses apply.

| Component | Source and use |
|---|---|
| Larp-Navi RDNA1 package | [v17.6 release](https://github.com/kazin1898/Larp-Navi/releases/tag/v17.6) supplies the tuned preset. The launcher extracts selected Microsoft runtime, D3D12, AMD FidelityFX and Intel XeSS libraries from the verified archive. Keep its notices with the archive. |
| AMD FidelityFX SDK | [SDK revision](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/7539ae8b6568ad29ed78a753404351daf3b5cca7) used by the pinned shader build. |
| AMD ADLX | [SDK revision](https://github.com/GPUOpen-LibrariesAndSDKs/ADLX/tree/58f816d5e2d362cdd8ab6962bda0d16d0705d79f) supplies the monitoring interfaces. The package includes `ADLX-LICENSE.txt`. |
| PresentMon | [PresentMon 2.6.0](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.0) is retrieved separately for timing. See its [project repository](https://github.com/GameTechDev/PresentMon/tree/v2.6.0) for notices and license terms. |

The [earlier Patrick notices](legacy/THIRD-PARTY-NOTICES.md) cover the previous runtime and capture work retained in `legacy/`. Preserve the original notices and licenses when distributing modified builds. Patrick is independent of these projects and hardware vendors.
