# Development Workflow

## Branching

- `main` is the protected working baseline for this project.
- Experimental work belongs on a descriptive feature branch.
- Do not commit experimental changes directly to `main`.
- Keep unrelated changes in separate branches.

Current mesh investigation branch:

```text
mesh-translation-improvements
```

## Change process

1. Inspect the relevant implementation and existing tests.
2. Identify the expected behavior and the suspected failure.
3. Record the baseline.
4. Make one focused change.
5. Add or update tests where practical.
6. Run formatting, lint, and test checks.
7. Review the complete diff.
8. Record the result in `docs/development-log.md`.
9. Request review before merging.

## Testing

Use the commands defined by the repository CI workflow. At minimum, run the relevant focused tests and applicable workspace checks. GPU tests must follow the serialized execution used by CI.

A successful compile does not prove rendering correctness.

## Commits

Use clear, descriptive commit messages.

Prefer one logical change per commit. Avoid mixing documentation, housekeeping, and rendering behavior changes when they can be reviewed separately.

Do not commit generated binaries, build output, proprietary assets, game saves, personal paths, or unredacted diagnostic material.

## Review and merge

Every change should be reviewed for:

- Correctness.
- Scope and unintended side effects.
- Compatibility with existing behavior.
- Test coverage.
- Asset-policy compliance.
- Documentation accuracy.

Do not merge a rendering change until its runtime behavior has been tested or its unverified status is clearly documented.

## Reverting

If a change causes regressions, revert the focused commit or create a corrective commit. Do not rewrite shared branch history without an explicit reason and coordination.
