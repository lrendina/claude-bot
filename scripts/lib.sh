# shellcheck shell=bash
# Shared helpers. Works with the bash 3.2 that ships with macOS.
export PATH="$HOME/.local/bin:$PATH"

have() { command -v "$1" >/dev/null 2>&1; }
say()  { printf '%s\n' "$*"; }
ok()   { printf '  ok    %s\n' "$*"; }
warn() { printf '  todo  %s\n' "$*"; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

# The agents on this computer that the kit sets up.
agents() {
  if have claude; then echo claude; fi
  if have codex; then echo codex; fi
}

agent_name() { case "$1" in claude) echo "Claude Code" ;; codex) echo "Codex" ;; esac; }

rules_file() {
  case "$1" in
    claude) echo "$HOME/.claude/CLAUDE.md" ;;
    codex)  echo "${CODEX_HOME:-$HOME/.codex}/AGENTS.md" ;;
  esac
}

# registered <agent> <server>: is the MCP server set up for this agent?
# Run from $HOME so a project's own MCP servers don't count as the user's.
registered() { (cd "$HOME" && "$1" mcp get "$2") >/dev/null 2>&1; }

browser_connected() {
  browse status --json 2>/dev/null | tr -d ' \n' | grep -q '"browserConnected":true'
}

mac_permissions_on() {
  local s
  s="$(cua-driver permissions status --json 2>/dev/null | tr -d ' \n')"
  case "$s" in *'"accessibility":true'*) ;; *) return 1 ;; esac
  case "$s" in *'"screen_recording":true'*) ;; *) return 1 ;; esac
}
