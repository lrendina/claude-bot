#!/usr/bin/env bash
# Removes the kit's rules and disconnects its tools from Claude Code and Codex.
# Leaves the apps installed; the README says how to remove those.
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$KIT/scripts/lib.sh"
for a in $(agents); do
  "$KIT/scripts/rules.sh" remove "$(rules_file "$a")"
  for s in browse cua-driver playwright; do
    registered "$a" "$s" || continue
    case "$a" in
      claude) claude mcp remove "$s" -s user ;;
      codex)  codex mcp remove "$s" ;;
    esac || warn "could not remove $s from $(agent_name "$a")"
  done
  ok "$(agent_name "$a") disconnected"
done
