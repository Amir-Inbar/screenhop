#!/bin/sh
# Tests for scripts/lib/safety.sh.
#
# Only the pure check_* functions are tested, with FAKE path strings. Nothing
# here creates, changes or deletes files, and no path below is ever passed to
# a command that writes. The fake home "/Users/example-home" is never touched.
set -u

# shellcheck source=lib/safety.sh
. "$(cd "$(dirname "$0")" && pwd -P)/lib/safety.sh"

H=/Users/example-home
W=$H/code/screenhop
pass=0 failures=0

expect_ok() {    # expect_ok DESCRIPTION FUNCTION ARGS...
  desc=$1; shift
  if out=$("$@"); then pass=$((pass + 1)); else failures=$((failures + 1)); echo "FAIL (expected accept): $desc: $out"; fi
}
expect_reject() {
  desc=$1; shift
  if out=$("$@"); then failures=$((failures + 1)); echo "FAIL (expected reject): $desc"; else pass=$((pass + 1)); fi
}

# Workspace roots
expect_ok     "project inside home"            check_root_string "$W" "$H"
expect_reject "empty root"                     check_root_string "" "$H"
expect_reject "empty home"                     check_root_string "$W" ""
expect_reject "relative root"                  check_root_string "code/screenhop" "$H"
expect_reject "filesystem root"                check_root_string "/" "$H"
expect_reject "home itself"                    check_root_string "$H" "$H"
expect_reject "parent of home"                 check_root_string "/Users" "$H"
expect_reject "Applications"                   check_root_string "/Applications" "$H"
expect_reject "Library"                        check_root_string "/Library/Caches" "$H"
expect_reject "System"                         check_root_string "/System/Library" "$H"
expect_reject "usr"                            check_root_string "/usr/local/src" "$H"
expect_reject "private var"                    check_root_string "/private/var/folders/x" "$H"
expect_reject "tmp"                            check_root_string "/tmp/screenhop" "$H"
expect_reject "Volumes"                        check_root_string "/Volumes/Data/screenhop" "$H"
expect_reject "outside home"                   check_root_string "/Users/someone-else/screenhop" "$H"
expect_reject "home Library"                   check_root_string "$H/Library/screenhop" "$H"
expect_reject "ssh"                            check_root_string "$H/.ssh" "$H"
expect_reject "aws"                            check_root_string "$H/.aws/x" "$H"
expect_reject "claude"                         check_root_string "$H/.claude/projects" "$H"
expect_reject "hammerspoon"                    check_root_string "$H/.hammerspoon" "$H"
expect_reject "ssh, other case"                check_root_string "$H/.SSH/project" "$H"
expect_reject "Library, other case"            check_root_string "$H/LIBRARY/x" "$H"
expect_reject "config"                         check_root_string "$H/.config/screenhop" "$H"
expect_reject "dot-dot component"              check_root_string "$H/code/../.." "$H"
expect_reject "dot component"                  check_root_string "$H/./code" "$H"
expect_reject "trailing slash"                 check_root_string "$W/" "$H"
expect_reject "double slash"                   check_root_string "$H//code" "$H"
expect_reject "xml special characters"         check_root_string "$H/a&b" "$H"
expect_reject "home prefix lookalike"          check_root_string "/Users/example-home2/x" "$H"

# Output paths
expect_ok     "release dir"                    check_output_string "$W" "$W/build/release-1.0.0-x"
expect_ok     "local shots"                    check_output_string "$W" "$W/.build-local/shots/a"
expect_reject "empty output"                   check_output_string "$W" ""
expect_reject "workspace root"                 check_output_string "$W" "$W"
expect_reject "build dir itself"               check_output_string "$W" "$W/build"
expect_reject "build dir trailing slash"       check_output_string "$W" "$W/build/"
expect_reject "sources"                        check_output_string "$W" "$W/Sources/x"
expect_reject "escape with dot-dot"            check_output_string "$W" "$W/build/../../x"
expect_reject "home"                           check_output_string "$W" "$H"
expect_reject "Applications"                   check_output_string "$W" "/Applications/ScreenHop.app"
expect_reject "lookalike workspace"            check_output_string "$W" "${W}2/build/x"

# Versions
expect_ok     "stable"                         check_version_string "1.0.0"
expect_ok     "beta"                           check_version_string "1.0.0-beta.1"
expect_ok     "rc"                             check_version_string "2.10.3-rc.12"
expect_reject "empty version"                  check_version_string ""
expect_reject "v prefix"                       check_version_string "v1.0.0"
expect_reject "path in version"                check_version_string "1.0.0/../../x"
expect_reject "two parts"                      check_version_string "1.0"
expect_reject "unknown prerelease"             check_version_string "1.0.0-foo"

echo "safety tests: $pass passed, $failures failed"
[ "$failures" -eq 0 ]
