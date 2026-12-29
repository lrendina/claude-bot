#!/usr/bin/env bash
# Sets up browser and desktop control for Claude Code and Codex on a Mac.
# Safe to re-run: anything already in place is skipped.
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$KIT/scripts/lib.sh"

DRY=0; ARDIA=0
for a in "$@"; do
  case "$a" in
    --dry-run) DRY=1 ;;
    --with-ardia) ARDIA=1 ;;
    -h|--help)
      say "Usage: ./install.sh [--dry-run] [--with-ardia]"
      say "  --dry-run     show what would change, change nothing"
      say "  --with-ardia  also install the Ardia browser (needs Homebrew, about 400 MB)"
      exit 0 ;;
    *) die "unknown option $a (try --help)" ;;
  esac
done

run() { if [ "$DRY" = 1 ]; then printf '  would run: %s\n' "$*"; else "$@"; fi; }

# vendor_install <url> [args]: download the maker's official installer in full, then run it.
vendor_install() {
  local url="$1" f rc=0; shift
  if [ "$DRY" = 1 ]; then say "  would run the official installer: $url $*"; return 0; fi
  f="$(mktemp)"
  curl -fsSL "$url" -o "$f" || { rm -f "$f"; die "could not download $url"; }
  bash "$f" "$@" || rc=$?
  rm -f "$f"
  [ "$rc" = 0 ] || die "the installer from $url failed (exit $rc)"
}

say "1/6 Checking this Mac"
[ "$(uname -s)" = Darwin ] || die "this kit is for macOS"
[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 14 ] || die "macOS 14 or newer is needed"
AGENTS="$(agents)"
[ -n "$AGENTS" ] || die "install Claude Code first (https://claude.com/claude-code), then re-run"
for a in $AGENTS; do ok "found $(agent_name "$a")"; done

say "2/6 Mac app control (cua-driver)"
if have cua-driver; then ok "already installed"
else vendor_install https://cua.ai/driver/install.sh --no-connect --no-permissions --no-test; fi
for a in $AGENTS; do
  if registered "$a" cua-driver; then ok "connected to $(agent_name "$a")"
  else run cua-driver connect --client "$a" || warn "could not connect cua-driver to $(agent_name "$a")"; fi
done
if have cua-driver && mac_permissions_on; then ok "Mac permissions are on"
elif [ -t 0 ] || [ "$DRY" = 1 ]; then
  say "  A guide opens now. Turn on Accessibility and Screen Recording for Cua Driver."
  run cua-driver permissions grant || warn "finish later with: cua-driver permissions grant"
else warn "run this yourself: cua-driver permissions grant"; fi

say "3/6 Your signed-in browser (browse)"
if have browse; then ok "already installed"
else vendor_install https://opencode.ai/browse/install --no-setup; fi
missing=()
for a in $AGENTS; do
  if registered "$a" browse; then ok "connected to $(agent_name "$a")"; else missing+=(--agent "$a"); fi
done
if [ "${#missing[@]}" -gt 0 ] || ! browser_connected; then
  say "  The Chrome Web Store page may open. Click Add to Chrome and keep the browser open."
  if [ "${#missing[@]}" -eq 0 ]; then
    for a in $AGENTS; do missing+=(--agent "$a"); done
  fi
  run browse install "${missing[@]}" || warn "browser not paired yet. Run: browse pair (see README, Pairing)"
else ok "browser is paired"; fi

say "4/6 Clean test browser (Playwright)"
if have npx; then
  for a in $AGENTS; do
    if registered "$a" playwright; then ok "connected to $(agent_name "$a")"; continue; fi
    case "$a" in
      claude) run claude mcp add --scope user playwright -- npx @playwright/mcp@latest --headless ;;
      codex)  run codex mcp add playwright -- npx @playwright/mcp@latest --headless ;;
    esac || warn "could not connect Playwright to $(agent_name "$a")"
  done
else warn "Node.js is missing. Install it from https://nodejs.org, then re-run"; fi

say "5/6 Rules that tell agents which tool to use"
for a in $AGENTS; do
  f="$(rules_file "$a")"
  if "$KIT/scripts/rules.sh" check "$f"; then ok "up to date for $(agent_name "$a")"
  elif [ "$DRY" = 1 ]; then say "  would add the rules block to $f"
  else "$KIT/scripts/rules.sh" add "$f"; ok "added to $f"; fi
done

say "6/6 Ardia browser (optional)"
if [ "$ARDIA" = 0 ]; then ok "skipped (add --with-ardia to include it)"
elif have ardia || [ -d /Applications/Ardia.app ]; then ok "already installed"
elif have brew; then
  run brew install ardia-browser/tap/ardia
  warn "open Ardia, then approve Settings > Plugins > Command Line"
else warn "Homebrew is missing. Install it from https://brew.sh, then re-run"; fi

say ""
if [ "$DRY" = 1 ]; then say "Dry run finished. Nothing was changed."; exit 0; fi
if "$KIT/doctor.sh"; then
  say "Restart Claude Code and Codex, then try: use browse to open example.com and tell me the heading"
else exit 1; fi
