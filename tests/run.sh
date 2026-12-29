#!/usr/bin/env bash
# Runs the kit against a throwaway home folder and fake tools. Touches nothing real.
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" STATE="$T/state"
unset CODEX_HOME
mkdir -p "$HOME/.claude" "$HOME/.codex" "$STATE" "$T/bin" "$HOME/.local/bin"
export PATH="$T/bin:/usr/bin:/bin:/usr/sbin:/sbin"
n=0
pass() { n=$((n + 1)); echo "ok $n - $1"; }
fail() { echo "FAILED - $1"; exit 1; }

# Fakes. The two agents remember which servers were added.
for a in claude codex; do
cat > "$T/bin/$a" <<'F'
#!/bin/bash
me="$(basename "$0")"; echo "$me $*" >> "$STATE/calls"
case "$2" in
  get) test -e "$STATE/$me.$3" ;;
  add) shift 2; while [ $# -gt 0 ]; do case "$1" in --scope) shift 2 ;; *) touch "$STATE/$me.$1"; exit 0 ;; esac; done ;;
  remove) rm "$STATE/$me.$3" ;;
esac
F
done
cat > "$T/cua-driver" <<'F'
#!/bin/bash
echo "cua-driver $*" >> "$STATE/calls"
case "$1 $2" in
  "connect --client") touch "$STATE/$3.cua-driver" ;;
  "permissions status") echo '{ "accessibility": true, "screen_recording": '"$(test -e "$STATE/noscreen" && echo false || echo true)"' }' ;;
esac
F
cat > "$T/browse" <<'F'
#!/bin/bash
echo "browse $*" >> "$STATE/calls"
case "$1" in
  status) test -e "$STATE/paired" && echo '{ "browserConnected": true }' || echo '{ "browserConnected": false }' ;;
  install) shift; while [ $# -gt 0 ]; do [ "$1" = --agent ] && touch "$STATE/$2.browse"; shift; done
    test -e "$STATE/pairfails" && exit 1; touch "$STATE/paired" ;;
esac
F
cat > "$T/bin/curl" <<'F'
#!/bin/bash
echo "curl $*" >> "$STATE/calls"
test -e "$STATE/offline" && exit 22
case "$2" in *cua.ai*) t=cua-driver ;; *) t=browse ;; esac
echo "cp '$FAKES/$t' \"\$HOME/.local/bin/$t\"" > "$4"
F
printf '#!/bin/bash\n' > "$T/bin/npx"
chmod +x "$T"/bin/* "$T/cua-driver" "$T/browse"; export FAKES="$T"
printf 'Keep me first\n\nno newline at end' > "$HOME/.claude/CLAUDE.md"
cp "$HOME/.claude/CLAUDE.md" "$T/original"

"$KIT/install.sh" --dry-run </dev/null > "$T/out"
cmp -s "$T/original" "$HOME/.claude/CLAUDE.md" || fail "dry run edited the rules"
! grep -qE '^curl|mcp add|connect|browse install' "$STATE/calls" || fail "dry run ran something"
[ -z "$(ls "$HOME/.local/bin")" ] || fail "dry run installed something"
pass "dry run changes nothing"

touch "$STATE/offline"
if "$KIT/install.sh" </dev/null > "$T/out" 2>&1; then fail "failed download reported success"; fi
rm "$STATE/offline"
pass "a failed download stops the install"

"$KIT/install.sh" </dev/null > "$T/out" || { cat "$T/out"; fail "fresh install"; }
for a in claude codex; do for s in browse cua-driver playwright; do
  [ -e "$STATE/$a.$s" ] || fail "$a is missing $s"; done; done
grep -q 'All good' "$T/out" || fail "doctor not clean after install"
pass "fresh install connects all three tools to both agents"

head -c "$(wc -c < "$T/original" | tr -d ' ')" "$HOME/.claude/CLAUDE.md" | cmp -s - "$T/original" || fail "existing instructions changed"
grep -q 'Browser & desktop tools' "$HOME/.codex/AGENTS.md" || fail "Codex file not created"
pass "existing instructions are kept"

cp "$HOME/.claude/CLAUDE.md" "$T/once"; : > "$STATE/calls"
"$KIT/install.sh" </dev/null > "$T/out"
cmp -s "$T/once" "$HOME/.claude/CLAUDE.md" || fail "second run changed the rules"
! grep -qE '^curl|mcp add|connect|browse install' "$STATE/calls" || fail "second run repeated work"
pass "second run changes nothing"

echo 'Keep me last' >> "$HOME/.claude/CLAUDE.md"
sed -i '' 's/^Pick the tool by the job:$/stale line/' "$HOME/.claude/CLAUDE.md"
"$KIT/install.sh" </dev/null > "$T/out"
! grep -q 'stale line' "$HOME/.claude/CLAUDE.md" || fail "old rules not updated"
[ "$(tail -1 "$HOME/.claude/CLAUDE.md")" = 'Keep me last' ] || fail "text after the block moved"
[ "$(grep -c 'claude-bot:start' "$HOME/.claude/CLAUDE.md")" = 1 ] || fail "block duplicated"
pass "old rules are replaced in place"

touch "$STATE/noscreen"
if "$KIT/doctor.sh" > "$T/out"; then fail "doctor missed a permission that is off"; fi
rm "$STATE/noscreen"; rm "$STATE/codex.browse"
if "$KIT/doctor.sh" > "$T/out"; then fail "doctor missed a disconnected tool"; fi
grep -q 'FIX   Codex has browse' "$T/out" || fail "doctor named the wrong problem"
pass "doctor catches problems"

rm "$STATE/paired"; touch "$STATE/pairfails"
if "$KIT/install.sh" </dev/null > "$T/out"; then fail "unpaired browser reported as done"; fi
grep -q 'browse pair' "$T/out" || fail "no pairing help shown"
pass "an unpaired browser is reported"

mv "$HOME/.codex/AGENTS.md" "$T/shared.md"; ln -s "$T/shared.md" "$HOME/.codex/AGENTS.md"
"$KIT/uninstall.sh" > "$T/out"
! grep -rq 'claude-bot:' "$HOME/.claude/CLAUDE.md" "$T/shared.md" || fail "rules left behind"
[ -L "$HOME/.codex/AGENTS.md" ] || fail "symlink replaced"
[ ! -e "$STATE/claude.browse" ] || fail "tool left connected"
pass "uninstall removes the rules and connections"

printf '%s\n' '<!-- claude-bot:end -->' >> "$HOME/.claude/CLAUDE.md"
if "$KIT/scripts/rules.sh" add "$HOME/.claude/CLAUDE.md" 2>/dev/null; then fail "damaged markers accepted"; fi
pass "damaged markers are refused"
echo "All $n tests passed."
