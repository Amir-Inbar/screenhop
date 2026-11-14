# Security policy

## Supported versions

Only the latest release receives fixes.

## Reporting a vulnerability

Please **don't** open a public issue. Use GitHub's private
[vulnerability reporting](https://github.com/Amir-Inbar/screenhop/security/advisories/new)
for this repository. Include the version, macOS version, steps to reproduce,
and the impact. You'll get a reply as soon as possible; this is a volunteer
project, so please allow a few days.

## What ScreenHop can access

- **Accessibility** (granted by you): read and change the position, size and
  Full Screen state of the focused window of the frontmost app. ScreenHop
  never reads window contents and never touches its own windows this way.
- **Global shortcuts** registered with macOS (Carbon `RegisterEventHotKey`).
  ScreenHop receives only its own shortcuts; it does not monitor typing and
  does not need Input Monitoring.
- **Files:** only `~/Library/Application Support/ScreenHop/settings.json`
  (written atomically; a corrupt file is renamed, never deleted).
- **Network:** none.

## Distribution and signing

Releases are built with `scripts/package.sh`, ad-hoc signed with the hardened
runtime, and **not notarized** (no paid Apple Developer membership). Each
release publishes a SHA-256 checksum next to the DMG. Verify it with:

```sh
shasum -a 256 -c ScreenHop-VERSION.dmg.sha256
```

(run in the folder that contains both files). Approve the app only through
**System Settings → Privacy & Security → Open Anyway**, never by disabling
Gatekeeper.

## Build tooling

All scripts follow the [filesystem safety rules](docs/security.md): no
recursive deletion, writes only inside the validated repository, fresh output
directories instead of cleanup.
