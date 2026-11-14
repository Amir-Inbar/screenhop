# Release process

Releases are built locally on a Mac with `scripts/package.sh` and published as
GitHub Releases. Nothing in this process deletes files.

## 1. Gates

Do not publish a **stable** version unless all of these hold. Otherwise
publish a prerelease (`-beta.N` or `-rc.N`) and list the open items in the
release notes.

- `scripts/dev.sh test` and `scripts/test-safety.sh` pass with no warnings.
- [docs/manual-test-checklist.md](manual-test-checklist.md): rows for moving
  windows, native Full Screen, shortcuts, permissions and installation are
  checked on real hardware for this version.
- No open issue labelled `critical`.
- Independent review of changes to scripts, file writes, and permissions.

## 2. Build

```sh
git switch main && git pull
scripts/package.sh 1.2.3          # or 1.2.3-beta.1
```

Output goes to a new folder `build/release-VERSION-TIMESTAMP/`:

| File | Purpose |
|---|---|
| `ScreenHop.app` | Universal app, ad-hoc signed, hardened runtime |
| `ScreenHop-VERSION.dmg` | Disk image with the app and an Applications alias |
| `ScreenHop-VERSION.dmg.sha256` | Checksum (`shasum -a 256 -c` format) |

The script mounts the finished DMG read-only and checks the signature and the
binary before reporting success. Old `build/release-*` folders are never
removed automatically; delete them yourself in Finder if you want.

## 3. Verify the artifact

On a Mac that has never run ScreenHop (or a fresh macOS user account):

1. Download the DMG from the draft release (so it gets the quarantine flag).
2. `shasum -a 256 -c ScreenHop-VERSION.dmg.sha256`
3. Install by dragging to Applications, open it, go through **Open Anyway**,
   grant Accessibility, and move a Full Screen window.

## 4. Publish

```sh
gh release create vVERSION build/release-…/ScreenHop-VERSION.dmg \
  build/release-…/ScreenHop-VERSION.dmg.sha256 \
  --title "ScreenHop VERSION" --notes-file NOTES.md [--prerelease]
```

Update `CHANGELOG.md` in the same commit that bumps the version.

## Signing and notarization

ScreenHop has no paid Apple Developer membership, so releases are **ad-hoc
signed** (`codesign --sign -`) with the hardened runtime and are **not
notarized**. Consequences, verified with `spctl` and `syspolicy_check`:

- Gatekeeper rejects the first launch of the downloaded app; users approve it
  once in **System Settings → Privacy & Security → Open Anyway** (macOS 15+),
  or with Control-click → **Open** (macOS 13–14).
- macOS ties the Accessibility permission to the exact build, so users must
  grant it again after each update.

If the project ever gets a Developer ID, sign with it, notarize with
`xcrun notarytool`, and staple the ticket to the DMG; both limitations then go
away.

## Future distribution options

- **Homebrew Cask:** the main `homebrew/cask` repository has notability
  requirements and is phasing out unsigned/unnotarized apps, so a cask should
  wait for a notarized build or live in a personal tap. Check the current
  [Acceptable Casks](https://docs.brew.sh/Acceptable-Casks) policy first.
- **CI release builds:** `.github/workflows/ci.yml` already builds the DMG on
  every push as a workflow artifact. Publishing releases from CI is possible
  later; releases are made by hand for now so a human verifies each artifact.
- **GitHub Pages:** not needed yet; the README is the project page.
