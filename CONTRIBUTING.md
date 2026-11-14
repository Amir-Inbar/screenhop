# Contributing to ScreenHop

Thanks for helping. ScreenHop is a small, focused utility: move the focused
window to another display, including native Full Screen windows. Changes that
keep it small, native and reliable are the most welcome.

## Reporting a bug

Open a [bug report](https://github.com/Amir-Inbar/screenhop/issues/new?template=bug_report.yml) and include:

- ScreenHop version (Settings → About) and macOS version
- Your displays (for example "MacBook Pro built-in + Dell U2723QE over USB-C")
- The app and window you tried to move, and whether it was in Full Screen
- What you expected and what happened, including the exact message ScreenHop showed

Security problems: please follow [SECURITY.md](SECURITY.md) instead of opening a public issue.

## Requesting a feature

Open a [feature request](https://github.com/Amir-Inbar/screenhop/issues/new?template=feature_request.yml).
Describe the problem first, then the change you'd like.

## Development setup

Requirements: macOS 13+, Xcode Command Line Tools with Swift 6 (`xcode-select --install`).

```sh
scripts/dev.sh test          # unit tests
scripts/test-safety.sh       # tests for the scripts' path validation
scripts/dev.sh launch        # build and open the development app
scripts/dev.sh poc --help    # command-line proof of concept
```

The development app (`build/dev/ScreenHop.app`, bundle ID `io.github.screenhop.dev`)
stores its settings in `.build-local/appdata/` inside the repository. Each
rebuild changes its ad-hoc signature, so macOS asks for Accessibility again.

## Pull requests

1. Fork, create a branch, keep the change focused.
2. Add or update tests in `Tests/ScreenHopCoreTests` for logic changes. Put
   logic in `ScreenHopCore` (pure Swift, testable with fakes) and keep
   `ScreenHopMac`/`ScreenHop` thin.
3. Run `scripts/dev.sh test` and `scripts/test-safety.sh`. Both must pass with
   no compiler warnings.
4. For changes to moving windows or shortcuts, add a line to
   [docs/manual-test-checklist.md](docs/manual-test-checklist.md) and say in the
   PR what you verified on a real desktop.
5. Fill in the pull request template.

## Coding conventions

- Swift 6 toolchain, Swift 5 language mode, macOS 13 deployment target.
- Public APIs only. No private frameworks, no SIP changes, no paid or
  closed-source dependencies, no network code, no telemetry.
- Follow the existing style: small types, `// MARK:` sections, comments that
  explain *why*.
- UI text: short, plain, sentence-style; follow Apple's macOS conventions.

## Filesystem safety (required)

ScreenHop's history includes an AI-generated script that deleted a home
directory. Every script and test must follow [docs/security.md](docs/security.md):

- **No recursive deletion**: no `rm -rf`, `find -delete`, or deleting
  directories with `FileManager.removeItem`, anywhere.
- Write only inside the repository, validated with `scripts/lib/safety.sh` or
  `PathGuard`.
- New outputs go into fresh directories; nothing is cleaned up automatically.
- Tests use fakes and fixtures inside the repository, never real user folders.

Pull requests that violate these rules will not be merged.

## License

By contributing, you agree that your contribution is licensed under the
[MIT License](LICENSE).
