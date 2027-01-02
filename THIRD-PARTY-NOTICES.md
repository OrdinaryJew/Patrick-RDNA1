# Third-party notices

Patrick 1.0.3 Test 1 builds a modified version of [Larp-Navi v17.7](https://github.com/kazin1898/Larp-Navi/tree/42194f76da9ec8dca052d6ba727d13f708944803) by kazin1898 and contributors, based on LarpCity and earlier work. See the [full upstream credits](https://github.com/kazin1898/Larp-Navi/blob/42194f76da9ec8dca052d6ba727d13f708944803/CREDITS.md) for individual authors, patches, projects and their provenance. The base Rust workspace declares GPL-3.0-or-later. Patrick includes the [GNU GPL v3](LICENSE) and supplies the upstream license and credits with the runtime.

The [source pin](engine/navi.json), [submodule](.gitmodules), [modifications](engine/), [helper source](tools/PatrickAmd.cpp) and [build script](Build-Patrick.ps1) identify the sources for this release. The installed build.json names the native source revision. See the [release guide](docs/release.md) for build steps. The pinned Rust dependency graph and replacement shader sources are in the upstream tree. Their respective notices and licenses apply.

| Component | Source and use |
|---|---|
| Larp-Navi RDNA1 package | [v17.7 release](https://github.com/kazin1898/Larp-Navi/releases/tag/v17.7) supplies the tuned preset. The launcher extracts selected Microsoft runtime, D3D12, AMD FidelityFX and Intel XeSS libraries from the verified archive. Keep its notices with the archive. |
| AMD FidelityFX SDK | [SDK revision](https://github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/tree/7539ae8b6568ad29ed78a753404351daf3b5cca7) used by the pinned shader build. |
| AMD ADLX | [SDK revision](https://github.com/GPUOpen-LibrariesAndSDKs/ADLX/tree/58f816d5e2d362cdd8ab6962bda0d16d0705d79f) supplies the monitoring interfaces. The package includes `ADLX-LICENSE.txt`. |
| PresentMon | [PresentMon 2.6.0](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.0) is retrieved separately for timing. See its [project repository](https://github.com/GameTechDev/PresentMon/tree/v2.6.0) for notices and license terms. |

Patrick's WPF launcher, save handling and updater build on the [1.0.1 source](https://github.com/OrdinaryJew/Patrick-RDNA1/tree/c16b2d1e8a5e6db13a66a4dfb87e1022460402fa). The [previous credits and notices](https://github.com/OrdinaryJew/Patrick-RDNA1/blob/c16b2d1e8a5e6db13a66a4dfb87e1022460402fa/THIRD-PARTY-NOTICES.md) cover the VODKA NoMesh / Vodka Legacy work by cgz12345 and contributors, VODKA by skuza and contributors, LARP by LarpCity and contributors, and VIctory by Marvisak and contributors. Patrick 1.0.3 Test 1 ships the Navi-based runtime. Patrick is independent of these projects and hardware vendors.
