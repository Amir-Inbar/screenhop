#!/bin/sh
# ScreenHop release packaging.
#
#   scripts/package.sh VERSION        e.g. scripts/package.sh 1.0.0-beta.1
#
# Produces, in a NEW directory build/release-VERSION-TIMESTAMP/:
#   ScreenHop.app                  universal (arm64 + x86_64), ad-hoc signed
#   ScreenHop-VERSION.dmg          drag-to-Applications disk image
#   ScreenHop-VERSION.dmg.sha256   SHA-256 checksum (shasum -c compatible)
#
# Safety properties (see docs/security.md):
#   * Never deletes anything. Each run writes a fresh, timestamped directory and
#     refuses to run if it already exists. Old outputs are left for a human.
#   * The workspace root and every output path are validated first; the
#     script fails closed on empty, system, HOME, sensitive or symlinked paths.
#   * The only symlink it creates is the "Applications" alias inside the DMG
#     staging folder. Nothing is ever written through it.
#   * The verification mount is read-only and lives inside the output folder.
set -eu

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd -P) || { echo "package.sh: cannot resolve script directory" >&2; exit 1; }
SAFETY_PROGRAM=package.sh
# shellcheck source=lib/safety.sh
. "$SCRIPT_DIR/lib/safety.sh"
resolve_workspace "$SCRIPT_DIR"   # sets ROOT and HOME_REAL, or exits
fail() { safety_fail "$@"; }

VERSION=${1:-}
reason=$(check_version_string "$VERSION") || fail "$reason"
SHORT_VERSION=${VERSION%%-*}               # CFBundleShortVersionString: 1.0.0
BUILD_NUMBER=$(git -C "$ROOT" rev-list --count HEAD 2>/dev/null || echo 0)
COMMIT=$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo unknown)
BUNDLE_ID=io.github.screenhop
MIN_MACOS=13.0

LOCAL="$ROOT/.build-local"
STAMP=$(date -u +%Y%m%d-%H%M%S)
OUT="$ROOT/build/release-$VERSION-$STAMP"

require_no_symlinks "$ROOT/build" "$ROOT/.build" "$LOCAL"
require_output_path "$OUT"
[ -e "$OUT" ] && fail "$OUT already exists"
mkdir -p "$LOCAL/tmp" "$LOCAL/cache" "$LOCAL/config" "$LOCAL/security" "$ROOT/build"
mkdir "$OUT"     # no -p: fails if it appeared in the meantime
export TMPDIR="$LOCAL/tmp/"

echo "==> ScreenHop $VERSION (build $BUILD_NUMBER, $COMMIT) -> $OUT"

# 1. Release builds for both architectures. SwiftPM writes only to .build/.
for arch in arm64 x86_64; do
  echo "==> Building $arch"
  swift build -c release --product ScreenHop \
    --package-path "$ROOT" --scratch-path "$ROOT/.build" \
    --cache-path "$LOCAL/cache" --config-path "$LOCAL/config" --security-path "$LOCAL/security" \
    --manifest-cache local --triple "$arch-apple-macosx$MIN_MACOS"
done
BIN_ARM="$ROOT/.build/arm64-apple-macosx/release/ScreenHop"
BIN_X86="$ROOT/.build/x86_64-apple-macosx/release/ScreenHop"
if [ ! -f "$BIN_ARM" ] || [ ! -f "$BIN_X86" ]; then fail "release binaries not found"; fi

# 2. App bundle.
APP="$OUT/ScreenHop.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create -output "$APP/Contents/MacOS/ScreenHop" "$BIN_ARM" "$BIN_X86"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE.txt"
cp "$ROOT/THIRD-PARTY-NOTICES.md" "$APP/Contents/Resources/THIRD-PARTY-NOTICES.txt"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>ScreenHop</string>
  <key>CFBundleDisplayName</key><string>ScreenHop</string>
  <key>CFBundleExecutable</key><string>ScreenHop</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleShortVersionString</key><string>$SHORT_VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>ScreenHopReleaseLabel</key><string>$VERSION</string>
  <key>ScreenHopCommit</key><string>$COMMIT</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Copyright © 2026 ScreenHop contributors. MIT License.</string>
</dict>
</plist>
PLIST
plutil -lint "$APP/Contents/Info.plist" >/dev/null

# 3. Ad-hoc signature with the hardened runtime. No Apple Developer ID is
#    used, so the app is not notarized (see docs/release.md).
codesign --force --sign - --options runtime --identifier "$BUNDLE_ID" "$APP"
codesign --verify --strict --verbose=2 "$APP"
lipo -info "$APP/Contents/MacOS/ScreenHop"

# 4. Disk image: the app plus an alias to /Applications.
STAGE="$OUT/dmg-root"
mkdir "$STAGE"
ditto "$APP" "$STAGE/ScreenHop.app"
ln -s /Applications "$STAGE/Applications"
DMG="$OUT/ScreenHop-$VERSION.dmg"
hdiutil create -quiet -volname "ScreenHop" -srcfolder "$STAGE" -fs HFS+ \
  -format UDZO -imagekey zlib-level=9 "$DMG"
hdiutil verify -quiet "$DMG"

# 5. Checksum, written next to the DMG, in `shasum -c` format.
( cd "$OUT" && shasum -a 256 "ScreenHop-$VERSION.dmg" > "ScreenHop-$VERSION.dmg.sha256" )

# 6. Verify the distributed artifact itself: mount read-only, check the app.
MNT="$OUT/verify-mount"
mkdir "$MNT"
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$MNT" "$DMG"
verify_status=0
codesign --verify --strict "$MNT/ScreenHop.app" || verify_status=1
cmp -s "$MNT/ScreenHop.app/Contents/MacOS/ScreenHop" "$APP/Contents/MacOS/ScreenHop" || verify_status=1
[ -L "$MNT/Applications" ] || verify_status=1
hdiutil detach -quiet "$MNT" || fail "could not detach the verification mount at $MNT; eject it in Finder"
[ "$verify_status" -eq 0 ] || fail "verification of the mounted DMG failed"

echo "==> Done"
echo "App:      $APP"
echo "DMG:      $DMG"
cat "$OUT/ScreenHop-$VERSION.dmg.sha256"
