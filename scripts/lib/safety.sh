# shellcheck shell=sh
# ScreenHop shared safety checks for shell tooling. POSIX sh. Sourced by
# scripts/dev.sh and scripts/package.sh.
#
# Rules (see docs/security.md):
#   * Nothing in ScreenHop's tooling deletes files or directories.
#   * Every write goes inside a validated workspace root.
#   * Checks fail closed.
#
# The check_* functions are pure: they only inspect strings and never touch
# the filesystem, so scripts/test-safety.sh can test them with fake paths.

# check_root_string ROOT HOME_REAL
# Prints a reason and returns 1 if ROOT is not an acceptable workspace root.
check_root_string() {
  _root=$1 _home=$2
  if [ -z "$_root" ]; then echo "empty workspace root"; return 1; fi
  if [ -z "$_home" ]; then echo "empty home directory"; return 1; fi
  case "$_root" in
    /*) ;;
    *) echo "workspace root '$_root' is not absolute"; return 1 ;;
  esac
  case "$_root" in
    */|*//*|*/./*|*/.|*/../*|*/..) echo "workspace root '$_root' is not canonical"; return 1 ;;
  esac
  case "$_root" in
    /|/System|/System/*|/Library|/Library/*|/Applications|/Applications/*|/usr|/usr/*|/bin|/bin/*|/sbin|/sbin/*|/etc|/etc/*|/private|/private/*|/var|/var/*|/tmp|/tmp/*|/opt|/opt/*|/Users|/Volumes|/Volumes/*|/cores|/cores/*|/dev|/dev/*)
      echo "workspace root '$_root' is a protected system location"; return 1 ;;
  esac
  # HOME itself or any ancestor of HOME.
  case "$_home/" in
    "$_root"/*) echo "workspace root '$_root' is HOME or an ancestor of HOME"; return 1 ;;
  esac
  # Must be strictly inside HOME (a user project checkout).
  case "$_root" in
    "$_home"/*) ;;
    *) echo "workspace root '$_root' is not inside HOME"; return 1 ;;
  esac
  # Sensitive locations inside HOME. Compared in lowercase because the default
  # macOS file system is case-insensitive (~/.SSH is ~/.ssh).
  _root_lc=$(printf '%s' "$_root" | tr '[:upper:]' '[:lower:]')
  _home=$(printf '%s' "$_home" | tr '[:upper:]' '[:lower:]')
  case "$_root_lc" in
    "$_home"/library|"$_home"/library/*|"$_home"/.ssh|"$_home"/.ssh/*|"$_home"/.aws|"$_home"/.aws/*|"$_home"/.gnupg|"$_home"/.gnupg/*|"$_home"/.claude|"$_home"/.claude/*|"$_home"/.hammerspoon|"$_home"/.hammerspoon/*|"$_home"/.config|"$_home"/.config/*)
      echo "workspace root '$_root' is a sensitive location in HOME"; return 1 ;;
  esac
  case "$_root" in
    *'<'*|*'>'*|*'&'*|*'"'*|*"'"*) echo "workspace root contains characters unsafe for generated files"; return 1 ;;
  esac
  return 0
}

# check_output_string ROOT PATH
# PATH must be strictly inside ROOT/build (or ROOT/.build-local) and canonical.
check_output_string() {
  _root=$1 _path=$2
  if [ -z "$_path" ]; then echo "empty output path"; return 1; fi
  case "$_path" in
    */|*//*|*/./*|*/.|*/../*|*/..) echo "output path '$_path' is not canonical"; return 1 ;;
  esac
  case "$_path" in
    "$_root"/build/?*|"$_root"/.build-local/?*) return 0 ;;
  esac
  echo "output path '$_path' is outside the workspace build directories"
  return 1
}

# check_version_string VERSION   (semantic version, optional prerelease)
check_version_string() {
  printf '%s\n' "$1" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta|rc)\.[0-9]+)?$' && return 0
  echo "version '$1' is not MAJOR.MINOR.PATCH[-(alpha|beta|rc).N]"
  return 1
}

# --- filesystem-aware helpers (used by the scripts, not by the pure tests) ---

safety_fail() { echo "${SAFETY_PROGRAM:-screenhop}: refusing to run: $*" >&2; exit 1; }

# resolve_workspace SCRIPT_DIR -> sets ROOT and HOME_REAL, or exits.
resolve_workspace() {
  ROOT=$(cd "$1/.." && pwd -P) || safety_fail "cannot resolve workspace root"
  [ -n "${HOME:-}" ] || safety_fail "HOME is not set"
  HOME_REAL=$(cd "$HOME" && pwd -P) || safety_fail "cannot resolve HOME"
  _reason=$(check_root_string "$ROOT" "$HOME_REAL") || safety_fail "$_reason"
  [ -f "$ROOT/Package.swift" ] || safety_fail "no Package.swift in '$ROOT'"
  [ -f "$ROOT/.screenhop-workspace" ] || safety_fail "no .screenhop-workspace marker in '$ROOT'"
}

# require_no_symlinks PATH... : every existing path must not be a symlink.
require_no_symlinks() {
  for _p in "$@"; do
    [ -L "$_p" ] && safety_fail "unexpected symlink at $_p"
  done
  return 0
}

# require_output_path PATH : canonical string check, plus the deepest existing
# ancestor must resolve (pwd -P) inside the workspace.
require_output_path() {
  _reason=$(check_output_string "$ROOT" "$1") || safety_fail "$_reason"
  _probe=$1
  while [ ! -e "$_probe" ]; do _probe=$(dirname "$_probe"); done
  _real=$(cd "$_probe" && pwd -P) || safety_fail "cannot resolve $_probe"
  case "$_real" in
    "$ROOT"|"$ROOT"/*) ;;
    *) safety_fail "output path '$1' resolves outside the workspace ($_real)" ;;
  esac
}
