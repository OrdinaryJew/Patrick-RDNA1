# Third-Party Notices

Patrick-RDNA1 includes or is derived from work created by other developers and
projects. This file records the upstream projects that form the documented
foundation of Patrick and identifies where their original notices and license
terms must be obtained.

**This notice is not a replacement for the individual license texts.** Preserve
the copyright notices, license files, attribution statements, and other notices
distributed with each upstream project and with the exact runtime revision
bundled in a Patrick release.

## Patrick-RDNA1

The Patrick-RDNA1 Rust workspace declares **GPL-3.0-or-later** in
`Cargo.toml`. The repository's `LICENSE` file contains the GNU General Public
License, version 3.

Patrick-specific work includes the launcher/bootstrapper, packaging and
integration work, and separately identified modifications and RDNA1 testing.
This does not mean that Patrick is the original author of the upstream
compatibility runtime or its graphics and shader-translation foundations.

## Upstream projects and attribution

### VODKA NoMesh / Vodka Legacy

- Project: [Vodka Legacy](https://github.com/cgz12345/vodka-legacy)
- Original project name: VODKA NoMesh; previously also known as
  `larp-nomesh-patch`.
- Creator and maintainer: **cgz12345**, with community contributors.
- Role in Patrick: the most direct foundation for Patrick's legacy-GPU
  compatibility path. The project develops mesh-shader compatibility paths
  using compute and raster work for Direct3D 12 GPUs without native mesh-shader
  support, along with related compatibility work.
- License: consult the license and notices for the exact Vodka Legacy / NoMesh
  revision used to build the bundled runtime. Do not assume that this summary
  substitutes for that revision's license text.

Patrick incorporates and packages this work. Credit for the original NoMesh
implementation and its continued development belongs to cgz12345 and the
contributors to that project.

### VODKA

- Project: [VODKA](https://github.com/skuza-oss/vodka)
- Attribution: **skuza and VODKA contributors**.
- Role in the lineage: a performance-focused LARP fork whose work is part of
  the upstream foundation inherited by the NoMesh / Vodka Legacy line.
- License: consult the license and notices in the exact upstream revision
  incorporated by the relevant downstream project.

### LARP

- Project: [LARP](https://github.com/larpcity/larp)
- Attribution: **LarpCity and LARP contributors**.
- Role in the lineage: a community continuation of VIctory and an upstream
  foundation for VODKA and later derivatives.
- License: consult the license and notices in the exact upstream revision
  incorporated by the relevant downstream project.

### VIctory

- Project: [VIctory](https://github.com/Marvisak/VIctory)
- Attribution: **Marvisak and VIctory contributors**.
- Role in the lineage: the original Xbox Series compatibility-layer project
  underlying later projects in this lineage.
- License: consult the license and notices in the exact upstream revision
  incorporated by the relevant downstream project.

## Bundled runtime and release-specific materials

The Patrick single-file executable embeds a VodkaNoMesh runtime bundle. The
runtime is extracted locally by Patrick when launched. The runtime bundle is
not the same thing as the Patrick launcher source tree, and its exact contents
can change between releases.

For every binary release, the maintainers should retain and publish or make
available, as required by the applicable licenses:

1. The exact source revision(s) corresponding to the bundled runtime and any
   modifications made to them.
2. The complete license and copyright notice files shipped with those
   revisions.
3. Notices and license texts for any additional bundled third-party
   components.
4. A record of the runtime revision and component versions used to build the
   release.

The repository's source tree and this notice alone should not be treated as
proof that all corresponding-source and redistribution obligations for every
embedded component have been satisfied.

## Test 8 capture tooling

[Test 8](dev/test8/README.md) downloads the official
[Intel PresentMon 2.6.0 x64 release](https://github.com/GameTechDev/PresentMon/releases/tag/v2.6.0)
and checks its SHA-256 before use. The executable stays in the user's local
Patrick package folder. [PresentMon source and notices](https://github.com/GameTechDev/PresentMon/tree/v2.6.0)
belong to their respective contributors. Patrick uses Windows performance
counters separately when available.

## Rust dependencies

The Rust workspace also uses third-party crates listed in `Cargo.toml` and
locked in `Cargo.lock`. Their individual copyright and license terms remain
with their respective authors. Consult the crate metadata and license texts
for the exact locked versions when preparing a complete dependency notice or
software bill of materials.

## No endorsement

Project names and links are provided for attribution and identification.
Unless a project explicitly states otherwise, inclusion here does not imply
endorsement of Patrick-RDNA1 by any upstream author or project.
