#!/usr/bin/env bash
# Adds, updates, removes or checks the kit's block in an agent instructions file.
# Everything outside the two marker lines is left as it was.
# Usage: rules.sh add|remove|check <file>
set -euo pipefail
KIT="$(cd "$(dirname "$0")/.." && pwd)"
START='<!-- claude-bot:start (managed by the claude-bot kit; edits inside are replaced) -->'
END='<!-- claude-bot:end -->'
[ $# -eq 2 ] || { echo "usage: rules.sh add|remove|check <file>" >&2; exit 2; }
action="$1"; file="$2"

starts=0; ends=0
if [ -f "$file" ]; then
  starts="$(grep -cxF -- "$START" "$file" || true)"
  ends="$(grep -cxF -- "$END" "$file" || true)"
fi
if [ "$starts" != "$ends" ] || [ "$starts" -gt 1 ]; then
  echo "error: $file has damaged claude-bot markers. Delete that block by hand, then re-run." >&2; exit 1
fi

block() { printf '%s\n' "$START"; cat "$KIT/rules/browser-tools.md"; printf '%s\n' "$END"; }
current() { awk -v s="$START" -v e="$END" '$0==s{p=1} p{print} $0==e{p=0}' "$file"; }

if [ "$action" = check ]; then
  [ "$starts" = 1 ] && [ "$(current)" = "$(block)" ]; exit
fi

tmp="$(mktemp)"; blk="$(mktemp)"; trap 'rm -f "$tmp" "$blk"' EXIT
block > "$blk"
case "$action" in
  add)
    if [ "$starts" = 1 ]; then   # replace in place
      awk -v s="$START" -v e="$END" -v b="$blk" '
        $0==s{while((getline l < b)>0) print l; skip=1}
        !skip{print}
        $0==e{skip=0}' "$file" > "$tmp"
    else                         # append, separated by one blank line
      if [ -s "$file" ]; then
        cat "$file" > "$tmp"
        [ -z "$(tail -c 1 "$file")" ] || echo >> "$tmp"
        echo >> "$tmp"
      fi
      cat "$blk" >> "$tmp"
    fi ;;
  remove)
    [ "$starts" = 1 ] || exit 0
    awk -v s="$START" -v e="$END" '$0==s{skip=1} !skip{print} $0==e{skip=0}' "$file" > "$tmp" ;;
  *) echo "usage: rules.sh add|remove|check <file>" >&2; exit 2 ;;
esac

if [ -f "$file" ]; then
  cmp -s "$tmp" "$file" && exit 0
  cp -p "$file" "$file.claude-bot-backup"
fi
mkdir -p "$(dirname "$file")"
cat "$tmp" > "$file"   # write through, so a symlinked file stays a symlink
