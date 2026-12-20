#!/usr/bin/env bash
# Checks a hand-off file against handoff-fields.txt. Exit 0 only if every heading is present,
# has no line starting with TODO, and meets its minimum length. Exit 1 and name each failing heading otherwise.
# Usage: handoff-check.sh <file>      Read-only. Needs bash and awk.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
FIELDS="$HERE/handoff-fields.txt"
FILE="${1:-}"
[ -f "$FIELDS" ] || { echo "handoff-check: missing $FIELDS" >&2; exit 2; }
[ -n "$FILE" ] && [ -f "$FILE" ] || { echo "usage: handoff-check.sh <hand-off file>" >&2; exit 2; }
fail=0; total=0
while IFS='|' read -r NAME MIN HELP; do
  total=$((total+1))
  # Body of "## NAME": lines up to the next "## ", without instruction comments, CR and blank lines.
  BODY="$(awk -v n="## $NAME" '
    { sub(/\r$/, "") }
    $0==n { f=1; found=1; next }
    /^## / { f=0 }
    f && !/^[[:space:]]*<!--/ && NF { print }
    END { if (!found) print "\001MISSING" }
  ' "$FILE")"
  if [ "$BODY" = $'\001MISSING' ]; then echo "FAIL $NAME: heading missing"; fail=$((fail+1)); continue; fi
  if [ -z "$BODY" ]; then
    if [ "$NAME" = "Examples the user gave" ]; then echo "FAIL $NAME: empty, write 'none given' if there are none"
    else echo "FAIL $NAME: empty"; fi
    fail=$((fail+1)); continue
  fi
  if printf '%s\n' "$BODY" | grep -qE '^[[:space:]]*(([-*]|[0-9]+[.)])[[:space:]]+)?TODO'; then echo "FAIL $NAME: still TODO"; fail=$((fail+1)); continue; fi
  if [ "$NAME" = "Examples the user gave" ] && [ "$(printf '%s' "$BODY" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')" = "nonegiven" ]; then continue; fi
  # In UTF-8 each code point has one leading byte. Strip continuation
  # bytes in the C locale so the count also works without a UTF-8 locale.
  LEN=$(printf '%s' "$BODY" | tr -d '[:space:]' | LC_ALL=C tr -d '\200-\277' | wc -c | tr -d ' ')
  if [ "$LEN" -lt "$MIN" ]; then echo "FAIL $NAME: too short ($LEN of $MIN characters)"; fail=$((fail+1)); fi
done < <(grep -v '^#' "$FIELDS" | grep -v '^$')
if [ "$fail" -gt 0 ]; then echo "hand-off check: $fail of $total headings fail"; exit 1; fi
echo "hand-off check: all $total headings pass"
