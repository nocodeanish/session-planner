#!/usr/bin/env bash
# Writes a hand-off file with all 16 headings. Fills what a script can know (repo state,
# hand-off file candidates, effort source, running notes). Every other heading is marked TODO.
# Usage: handoff-new.sh [output-file]   Default: <repo or cwd>/.claude/handoffs/handoff-<time>.md
# Prints the path of the file as its last line. Never overwrites an existing file. Read-only otherwise.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
FIELDS="$HERE/handoff-fields.txt"
[ -f "$FIELDS" ] || { echo "handoff-new: missing $FIELDS" >&2; exit 2; }
# Project folder: the git root. Without git, the nearest parent that already has hand-offs, else this folder.
TOP="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$TOP" ]; then
  TOP="$(pwd)"; D="$TOP"
  while [ "$D" != "/" ] && [ "$D" != "$HOME" ]; do
    if [ -d "$D/.claude/handoffs" ]; then TOP="$D"; break; fi
    D="$(dirname "$D")"
  done
fi
OUT="${1:-$TOP/.claude/handoffs/handoff-$(date +%Y%m%d-%H%M%S).md}"
[ -e "$OUT" ] && { echo "handoff-new: $OUT exists, not overwriting" >&2; exit 2; }
mkdir -p "$(dirname "$OUT")" || exit 2
# A hand-off quotes the user, so the default folder stays out of git. Delete the .gitignore to share hand-offs.
if [ -z "${1:-}" ] && [ ! -e "$TOP/.claude/handoffs/.gitignore" ] && ! ls "$TOP"/.claude/handoffs/*.md >/dev/null 2>&1; then printf '*\n' > "$TOP/.claude/handoffs/.gitignore"; fi

FACTS="$(bash "$HERE/handoff-facts.sh" 2>/dev/null || echo 'unavailable')"
# Hand-off file candidates: the indented lines under that heading in the facts.
CANDS="$(printf '%s\n' "$FACTS" | awk '/^Hand-off file candidates/{f=1;next} /^[^ ]/{f=0} f')"
# Effort source: which of these files mention effort.
SRC=""
for f in "$TOP/.claude/session-planner.md" "$TOP/CLAUDE.md" "$TOP/.claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"; do
  [ -f "$f" ] && grep -qi 'effort' "$f" 2>/dev/null && SRC="$SRC  $f"$'\n'
done
[ -n "$SRC" ] || SRC="  none found: model default"$'\n'
# Running notes from notes.sh: copy each kind under its heading, newest last.
NOTES="$(bash "$HERE/notes.sh" path 2>/dev/null)"
notes_of() { [ -f "$NOTES" ] && grep -E "^- [0-9-]+ [0-9:]+ \| $1 \|" "$NOTES" || true; }
from_notes() {
  local L; L="$(notes_of "$1")"
  if [ -n "$L" ]; then echo "From $NOTES:"; printf '%s\n' "$L"
    echo "TODO: check these against this chat, add what is missing, then delete this line"
  else echo "TODO"; fi
}

{
  echo "# Hand-off $(date '+%Y-%m-%d %H:%M')"
  echo "Fill every heading. Lines that start with <!-- are instructions and are ignored by the check. Replace each TODO."
  echo "Then run: bash $HERE/handoff-check.sh <this file>"
  echo
  grep -v '^#' "$FIELDS" | grep -v '^$' | while IFS='|' read -r NAME MIN HELP; do
    echo "## $NAME"
    echo "<!-- $HELP -->"
    case "$NAME" in
      "Repo state")
        printf '%s\n' "$FACTS" ;;
      "Model and effort")
        echo "Effort source candidates:"; printf '%s' "$SRC"; echo "TODO: model, effort, and which source set them" ;;
      "Read first")
        if [ -n "$CANDS" ]; then echo "Hand-off file candidates (newest first):"; printf '%s\n' "$CANDS"; fi
        echo "TODO: files to read first, one line each on why" ;;
      "Decisions so far") from_notes decision ;;
      "Standing asks") from_notes ask ;;
      "Examples the user gave") from_notes example ;;
      *)
        echo "TODO" ;;
    esac
    echo
  done
} > "$OUT" || { echo "handoff-new: could not write $OUT" >&2; exit 2; }
echo "$OUT"
