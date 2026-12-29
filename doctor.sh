#!/usr/bin/env bash
# Checks that the kit works. Changes nothing. Exit 1 if something needs fixing.
# --full also runs cua-driver's own test, which types in a background TextEdit window.
set -uo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$KIT/scripts/lib.sh"
FULL=0
case "${1:-}" in "") ;; --full) FULL=1 ;; *) say "Usage: ./doctor.sh [--full]"; exit 2 ;; esac

bad=0
check() { # check <label> <fix> <command...>
  local label="$1" fix="$2"; shift 2
  if "$@" >/dev/null 2>&1; then ok "$label"; else printf '  FIX   %s -> %s\n' "$label" "$fix"; bad=$((bad + 1)); fi
}

say "Checking your setup"
A="$(agents)"
check "an agent is installed" "install Claude Code" test -n "$A"
check "cua-driver installed" "./install.sh" have cua-driver
check "Mac permissions on" "cua-driver permissions grant" mac_permissions_on
check "browse installed" "./install.sh" have browse
check "browser paired and open" "open your browser, or run: browse pair" browser_connected
check "Node.js installed" "install from https://nodejs.org" have npx
for a in $A; do
  for s in browse cua-driver playwright; do
    check "$(agent_name "$a") has $s" "./install.sh" registered "$a" "$s"
  done
  check "$(agent_name "$a") has the rules" "./install.sh" "$KIT/scripts/rules.sh" check "$(rules_file "$a")"
done
if [ "$FULL" = 1 ]; then check "cua-driver self-test" "cua-driver test" cua-driver test; fi

if [ "$bad" = 0 ]; then say "All good."; else say "$bad to fix."; exit 1; fi
