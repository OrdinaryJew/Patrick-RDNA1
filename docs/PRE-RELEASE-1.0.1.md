# Pre-release 1.0.1 — final validation and Patrick.exe packaging

**Historical planning record — superseded.** The final runtime was selected and a previous desktop package was tested by the maintainer. Use the current [release instructions](RELEASE-1.0.1.md), [release draft](RELEASE-1.0.1-DRAFT.md), and [development log](development-log.md) for current status. The checklist and packaging plan below describe the earlier pre-release phase, not outstanding blockers.

## Evidence and source

- [All Tests 1–16](development-log.md)
- [final 1.0.1 runtime test protocol](../README-TEST16.md) and [engineering review](development-log.md)
- final 1.0.1 runtime build source: 5806dd798f8cc609c9e94d33e8e1f4915ab72b12. Candidate ZIP: Patrick-Test16-Candidate-5806dd79.zip, SHA-256 a5c5665233fb49a3deed5a77829f92e45afcac100e505082fed4a37586682169. Runtime executable SHA-256 9021835215f12826199840e5ff6ee309e7ca8a6f6caeeeef79258b49953a9cb7.
- Future docs-only commits do not change the runtime build pin. A new implementation build needs a new candidate manifest and fresh validation.

## Hardware acceptance

- [x] initial 1.0.1 candidate opening benchmark completed for four profiles; Release selected.
- [x] final 1.0.1 runtime native compile/automated checks and candidate SHA confirmed.
- [ ] final 1.0.1 runtime matched opening capture and same-scene Reference if needed.
- [ ] 20–30 minute local-save soak with manual segments.
- [ ] Visual and stability review (textures, lighting, full shadow mesh, geometry, UI, device loss).
- [ ] 21+ gameplay FPS, 15+ worst rolling 30s, at least 512 MiB minimum local-budget headroom and zero at/over-budget ticks, or explicit documented experimental exception.

## Desktop package blocking issue and plan

The root WPF project (launcher/PatrickLauncher.Wpf.csproj) is the active Vodka launcher, whereas launcher/PatrickLauncher.Wpf/ is a retired Victory launcher. The old Build-Patrick.ps1 embeds Vodka Legacy 0.8.8, and its installer uses the old runtime identity. Neither is the Test 16 runtime or profile. The legacy builder requires an explicit Legacy opt-in; its output is not a release candidate. The historical Windows workflow artifact is renamed to indicate it is not a release package.

Before final Patrick.exe testing:

1. Use a clean, reviewed dependency set and the approved candidate archive (validate both ZIP and runtime SHA-256 and source ledger); never package from a live runtime directory by unrestricted recursive copy.
2. Embed only approved redistributable runtime dependencies and candidate code artifacts, with upstream notices. Exclude all local data, saves, logs, caches, game assets and other restricted data.
3. Use an isolated versioned runtime install with hash validation and recovery/rollback; retain user data and previous runtime separately. Do not overwrite a working install on failure.
4. Route the active WPF launcher through the actual approved Test 16 Release policy, with 1664×936 output, one-level texture and unchanged lighting. For final test, retain Opening and manual PresentMon captures; mark settings differences rather than pretending comparisons match. Do not silently use the old UI scaler/profile defaults instead of the measured runtime.
5. Publish a self-contained Windows x64 Patrick.exe with explicit version metadata, runtime/launcher SHA-256, provenance and notices. Build success is not hardware success.
6. Smoke-test on clean Windows and upgrade from a prior install, including user-data preservation and rollback. Verify actual process executable hash and environment manifest match the approved policy; run the opening benchmark and manual local-save segments through Patrick.exe itself.
7. Review sanitized reports, licenses, policy and final release notes. Only then approve stable tag/release 1.0.1.

No final desktop binary is claimed yet. Until the packaging work and real hardware review are complete, use the pinned Test 16 scripts for validation, not the legacy build.

## Final selection (December 20)

The maintainer selected final 1.0.1 runtime despite residual VRAM pressure. The [release notes and build procedure](RELEASE-1.0.1.md) supersede the provisional packaging plan. The Windows workflow validates the active launcher and exact pinned bundle; desktop gameplay smoke testing and publishing remain manual.
