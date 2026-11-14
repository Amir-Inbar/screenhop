# Security and filesystem safety

ScreenHop's development history includes an incident where an AI-generated
script deleted the contents of a developer's home directory. These rules are
non-negotiable for every script, test, and contributor (human or AI).

## Rules

1. **No recursive deletion, ever.** No `rm -rf`, `sudo rm`, `find -delete`,
   `FileManager.removeItem` on directories, or equivalents, in scripts, tests,
   builds, installers, or uninstallers.
2. **One writable workspace.** Tooling writes only inside the repository
   checkout. Everything else is read-only.
3. **Fresh staging, not cleanup.** Packaging writes to a new
   `build/stage-<timestamp>/` directory each run instead of deleting old ones.
   Old staging directories are removed by a human, by hand, if at all.
4. **Validate before writing.** Every destination passes `PathGuard`
   (`Sources/ScreenHopCore/PathGuard.swift`) first. It fails closed and rejects:
   empty and relative paths, `.`/`..` components, the workspace root itself,
   anything outside the workspace, `$HOME` and its ancestors, system
   directories, sensitive home locations (`.ssh`, `.aws`, `.gnupg`, `.claude`,
   `.hammerspoon`, `.config`, `~/Library`, shell rc files), and symlinks that
   resolve outside the workspace.
5. **Safety tests never touch real data.** `PathGuardTests` use an in-memory
   fake filesystem. The only real-filesystem test resolves a nonexistent path
   under `/tmp` read-only. No test passes a real valuable directory to code
   that writes.
6. **Scripts validate their own root.** `scripts/dev.sh` and
   `scripts/package.sh` share `scripts/lib/safety.sh`. They resolve the
   workspace root with `pwd -P` and refuse to run if it is empty, relative,
   non-canonical, a system location, `$HOME` or an ancestor of it, outside
   `$HOME`, a sensitive home folder, or missing `Package.swift` and the
   `.screenhop-workspace` marker. Output paths must be strictly inside
   `build/` or `.build-local/`, and their deepest existing ancestor must
   resolve inside the workspace. `scripts/test-safety.sh` tests these checks
   with fake path strings only.
7. **Never modify the user's environment** — no edits to Hammerspoon config
   or preferences, macOS shortcuts, dotfiles, or security settings (Gatekeeper,
   SIP).

## Packaging

`scripts/package.sh VERSION` writes a new `build/release-VERSION-TIMESTAMP/`
folder (it refuses to run if it exists) and never deletes anything. The only
symlink it creates is the `Applications` alias inside the DMG staging folder;
nothing is written through it. The finished DMG is mounted read-only, at a
mount point inside the output folder, for verification.

## Uninstalling

ScreenHop ships no uninstaller script. The README describes a manual uninstall
in Finder and System Settings, removing only `ScreenHop.app` and the
`~/Library/Application Support/ScreenHop` folder.

## Known limitation: SwiftPM housekeeping directories

Verified on macOS 26.5 / Swift 6.1: `swift build` creates these **empty**
directories and symlinks even when `--cache-path`, `--config-path`,
`--security-path` and `$HOME` are overridden:

- `~/.swiftpm/{cache,configuration,security}` (symlinks)
- `~/Library/org.swift.swiftpm/{configuration,security}`
- `~/Library/Caches/org.swift.swiftpm`

They hold no files. SwiftPM creates them for every Swift package on the
machine. Build products, caches, and temp files go to `.build/` and
`.build-local/` inside the workspace.

## What the running app writes

- Its settings file only. The installed app writes to
  `~/Library/Application Support/ScreenHop/`; the dev bundle writes to the
  workspace's `.build-local/appdata/`, validated by PathGuard (fails closed: no
  saving). Writes are atomic. A corrupt file is renamed, never deleted.
- macOS-owned state that changes only through the user's actions: the
  Accessibility permission entry, and a Login Item if "Launch at Login" is
  turned on.
- The dev bundle is rebuilt in place at `build/dev/ScreenHop.app`. The old
  binary is replaced by an atomic rename. A running dev instance is stopped by
  matching its exact binary path, so no other process can be affected.

Dev-bundle note: each rebuild changes the ad-hoc signature, so macOS treats
it as a new app and Accessibility must be granted again. (Phase 5 will use a
stable signing identity.)

## Privacy

ScreenHop runs locally. It has no network code, analytics, crash uploading,
accounts, or third-party SDKs. It reads window positions and Full Screen state
through Accessibility. It never reads window contents.
