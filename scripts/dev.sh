#!/bin/sh
# ScreenHop development wrapper: build / test / run the proof of concept.
#
# Safety properties:
#   * Never deletes anything.
#   * Every path it writes to is derived from the workspace root, and the
#     workspace root is validated first (fails closed).
#   * SwiftPM caches, config and TMPDIR are redirected into the workspace so
#     nothing is written to ~/Library/Caches or other user locations.
set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd -P) || { echo "dev.sh: cannot resolve script directory" >&2; exit 1; }
SAFETY_PROGRAM=dev.sh
# shellcheck source=lib/safety.sh
. "$SCRIPT_DIR/lib/safety.sh"
resolve_workspace "$SCRIPT_DIR"   # sets ROOT and HOME_REAL, or exits
fail() { safety_fail "$@"; }

LOCAL="$ROOT/.build-local"
mkdir -p "$LOCAL/tmp" "$LOCAL/cache" "$LOCAL/config" "$LOCAL/security"
export TMPDIR="$LOCAL/tmp/"

# Known limitation (verified): SwiftPM still creates empty housekeeping dirs
# ~/.swiftpm, ~/Library/org.swift.swiftpm and ~/Library/Caches/org.swift.swiftpm
# (it resolves the home directory from the user database, ignoring $HOME and
# these flags). They hold no files. See docs/security.md.
swiftpm() {
  sub=$1; shift
  swift "$sub" \
    --package-path "$ROOT" \
    --scratch-path "$ROOT/.build" \
    --cache-path "$LOCAL/cache" \
    --config-path "$LOCAL/config" \
    --security-path "$LOCAL/security" \
    --manifest-cache local \
    "$@"
}

APP="$ROOT/build/dev/ScreenHop.app"
APP_BIN="$APP/Contents/MacOS/ScreenHop"

# Assembles a development app bundle at a fixed path inside the workspace.
# Files are replaced in place; nothing is deleted.
make_app() {
  swiftpm build --product ScreenHop
  require_no_symlinks "$ROOT/build" "$ROOT/build/dev" "$APP" "$APP/Contents" "$APP/Contents/MacOS" \
           "$APP/Contents/Resources" "$LOCAL/appdata"
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$LOCAL/appdata"

  # Stop a running dev instance first: matched by the exact dev binary path,
  # so no other process (including any Hammerspoon) can be affected.
  if pkill -f "^$APP_BIN" 2>/dev/null; then sleep 1; fi

  # Copy to a temp name, then rename over the old binary (atomic replace).
  cp "$ROOT/.build/debug/ScreenHop" "$APP/Contents/MacOS/.ScreenHop.new"
  mv -f "$APP/Contents/MacOS/.ScreenHop.new" "$APP_BIN"
  cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE.txt"
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
  cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>io.github.screenhop.dev</string>
  <key>CFBundleName</key><string>ScreenHop</string>
  <key>CFBundleDisplayName</key><string>ScreenHop</string>
  <key>CFBundleExecutable</key><string>ScreenHop</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.4.0</string>
  <key>CFBundleVersion</key><string>dev</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>MIT License. Free and open source.</string>
  <key>ScreenHopDevWorkspaceRoot</key><string>$ROOT</string>
  <key>ScreenHopDevSettingsDirectory</key><string>$LOCAL/appdata</string>
</dict>
</plist>
PLIST
  codesign --force --sign - --identifier io.github.screenhop.dev "$APP" >/dev/null
  echo "Built $APP"
}

cmd=${1:-}
[ $# -gt 0 ] && shift
case "$cmd" in
  build)  swiftpm build "$@" ;;
  test)   swiftpm test "$@" ;;
  poc)    swiftpm build --product screenhop-poc >/dev/null && "$ROOT/.build/debug/screenhop-poc" "$@" ;;
  app)    make_app ;;
  launch) make_app && open "$APP" --args --show-settings ;;
  render) # dev renders for docs: scripts/dev.sh render <name> -> .build-local/shots/<name>
          name=${1:-}
          case "$name" in ''|*/*|.*) fail "render needs a simple directory name" ;; esac
          make_app
          require_output_path "$LOCAL/shots/$name"
          [ -e "$LOCAL/shots/$name" ] && fail "$LOCAL/shots/$name already exists; pick a new name"
          "$APP_BIN" --render-snapshots "$LOCAL/shots/$name"
          echo "Rendered to $LOCAL/shots/$name" ;;
  *) echo "usage: scripts/dev.sh build|test|poc|app|launch|render [args...]" >&2; exit 2 ;;
esac
