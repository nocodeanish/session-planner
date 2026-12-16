#!/usr/bin/env bash
# Running notes for the session planner: decisions, standing asks and examples, in the user's words.
# Appends one dated line to <repo or cwd>/.claude/handoffs/notes.md (or $SP_NOTES if set).
# handoff-new.sh copies these lines into the hand-off file, so nothing depends on memory at the end.
# Usage: notes.sh <decision|ask|example> "<the user's words>" ["<why or what it shows>"]
#        notes.sh path      prints the notes file path
#        notes.sh archive   after a finished hand-off: renames the file, so old notes do not enter the next one
# The default folder gets a .gitignore, because notes hold the user's words. Delete it to share hand-offs in git.
set -u
# Project folder: the git root. Without git, the nearest parent that already has hand-offs, else this folder.
TOP="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$TOP" ]; then
  TOP="$(pwd)"; D="$TOP"
  while [ "$D" != "/" ] && [ "$D" != "$HOME" ]; do
    if [ -d "$D/.claude/handoffs" ]; then TOP="$D"; break; fi
    D="$(dirname "$D")"
  done
fi
NOTES="${SP_NOTES:-$TOP/.claude/handoffs/notes.md}"
KIND="${1:-}"
if [ "$KIND" = "path" ]; then echo "$NOTES"; exit 0; fi
if [ "$KIND" = "archive" ]; then
  [ -f "$NOTES" ] || { echo "notes.sh: no notes to archive"; exit 0; }
  TO="${NOTES%.md}-$(date +%Y%m%d-%H%M%S).md"
  [ -e "$TO" ] && { echo "notes.sh: $TO exists, not overwriting" >&2; exit 2; }
  mv "$NOTES" "$TO" && echo "$TO"; exit $?
fi
case "$KIND" in decision|ask|example) ;; *) echo "usage: notes.sh <decision|ask|example> \"<user's words>\" [\"<why>\"]" >&2; exit 2 ;; esac
TEXT="${2:-}"; WHY="${3:-}"
[ -n "$TEXT" ] || { echo "notes.sh: empty text" >&2; exit 2; }
mkdir -p "$(dirname "$NOTES")" || exit 2
if [ -z "${SP_NOTES:-}" ] && [ ! -f "$NOTES" ] && [ ! -e "$(dirname "$NOTES")/.gitignore" ]; then printf '*\n' > "$(dirname "$NOTES")/.gitignore"; fi
if [ ! -f "$NOTES" ]; then
  printf '# Running notes\nOne line each: date | kind | the user'"'"'s words | why. Newer lines on the same question replace older ones.\n\n' > "$NOTES" || exit 2
fi
# One line per note: tabs and newlines become spaces so the line format holds.
one() { printf '%s' "$1" | tr '\t\n\r' '   '; }
LINE="- $(date '+%Y-%m-%d %H:%M') | $KIND | $(one "$TEXT")"
[ -n "$WHY" ] && LINE="$LINE | $(one "$WHY")"
printf '%s\n' "$LINE" >> "$NOTES" || { echo "notes.sh: could not write $NOTES" >&2; exit 2; }
echo "$NOTES"
