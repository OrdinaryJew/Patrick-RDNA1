# Development Log

This file records meaningful development work and experimental results.

Entries should be factual. Do not describe an untested change as a fix.

## 2026-12-17 — Documentation and repository hygiene

Status: Initial documentation and housekeeping proposal.

Work prepared on the `mesh-translation-improvements` branch:

- Add a repository introduction and contributor-facing entry points.
- Document the distinct host mesh-shader and compute-based translation paths.
- Establish a development workflow that protects the `main` baseline.
- Add ignore rules for generated build directories.
- Remove generated build output from Git tracking while preserving local working files.

No shader behavior changes or rendering improvements are claimed in this entry. The existing mesh vertex shader source already contains comments explaining its buffer layout and dword-stride calculations; no redundant comment is added.

## Experiment entry template

Copy this template for each meaningful experiment.

### YYYY-MM-DD — Short experiment name

- Branch:
- Commit:
- Goal:
- Files changed:
- Reason for change:
- Expected behavior:
- Test commands:
- Automated test results:
- GPU and driver:
- Runtime configuration:
- Scene or reproduction steps:
- Resolution and graphics settings:
- Baseline FPS / frame time:
- Result FPS / frame time:
- Visual result:
- Regressions:
- Decision: Keep / Revert / Investigate further

## Measurement rules

- Compare the same scene and camera position when possible.
- Record resolution and graphics settings.
- Record the GPU and driver version.
- Distinguish average FPS from frame-time spikes.
- Do not compare runs with materially different runtime settings.
- Keep original footage and logs outside the repository unless the asset policy explicitly permits a scrubbed text diagnostic log.

## Change history

Future entries will be added here after changes are reviewed and tested.
