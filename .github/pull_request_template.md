## What and why

<!-- What does this change, and what problem does it solve? Link issues with "Fixes #123". -->

## Testing

- [ ] `scripts/dev.sh test` passes with no warnings
- [ ] `scripts/test-safety.sh` passes
- [ ] Verified on a real desktop (describe below), or not applicable

<!-- macOS version, displays, apps and windows you tried. -->

## Safety checklist

- [ ] No recursive deletion (`rm -rf`, `find -delete`, directory `removeItem`, …)
- [ ] Writes only inside the repository, validated (`scripts/lib/safety.sh` / `PathGuard`)
- [ ] No network code, telemetry, private APIs, or new dependencies
- [ ] User-facing changes are reflected in README.md / CHANGELOG.md
