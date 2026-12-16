#!/usr/bin/env bash
# Read-only facts for the session-planner hand-off. Prints plain text, under 3,000 characters.
# Prints "unavailable" for anything it cannot read. Never prints file contents, only names.
set -u
# Portable modified time: GNU stat first (Linux), then BSD stat (macOS).
mtime() { if stat -c %Y / >/dev/null 2>&1; then stat -c %Y "$1"; else stat -f %m "$1"; fi; }
echo "Date: $(date '+%Y-%m-%d %H:%M %Z')"
if git rev-parse --show-toplevel >/dev/null 2>&1; then
  TOP="$(git rev-parse --show-toplevel)"
  echo "Repo: $(basename "$TOP")"
  BR="$(git symbolic-ref --short -q HEAD || git rev-parse --short HEAD 2>/dev/null || echo unavailable)"
  UP="$(git rev-parse --abbrev-ref '@{upstream}' 2>/dev/null || true)"
  if [ -n "$UP" ]; then
    COUNTS="$(git rev-list --left-right --count "$UP"...HEAD 2>/dev/null || echo '? ?')"
    echo "Branch: $BR (upstream $UP, behind $(echo "$COUNTS" | cut -f1), ahead $(echo "$COUNTS" | cut -f2))"
  else
    echo "Branch: $BR (no upstream set)"
  fi
  N="$(git status --short 2>/dev/null | wc -l | tr -d ' ')"
  echo "Uncommitted files: $N"
  git status --short 2>/dev/null | head -20 | sed 's/^/  /'
  [ "$N" -gt 20 ] && echo "  ... and $((N-20)) more"
  if [ -n "$UP" ]; then
    echo "Unpushed commits:"
    git log --oneline "$UP"..HEAD 2>/dev/null | head -10 | sed 's/^/  /'
  fi
  echo "Hand-off file candidates (newest first):"
  ( cd "$TOP" && find . -type f \( -iname '*handoff*.md' -o -iname '*hand-off*.md' -o -iname 'RESUME*.md' \) \
      -not -path './node_modules/*' -not -path './.git/*' -print 2>/dev/null | head -2000 | \
      while read -r f; do printf '%s %s\n' "$(mtime "$f")" "$f"; done | \
      sort -rn | head -8 | cut -d' ' -f2- | sed 's/^/  /' )
else
  echo "Repo: unavailable (not inside a git repository)"
fi
SLUG="$(pwd | sed 's#/#-#g')"
MEM="$HOME/.claude/projects/$SLUG/memory"
echo "Memory feedback files:"
if [ -d "$MEM" ]; then
  ls "$MEM" 2>/dev/null | grep -i 'feedback' | head -20 | sed 's/^/  /'
  [ -f "$MEM/MEMORY.md" ] && echo "  (index: $MEM/MEMORY.md)"
else
  echo "  unavailable (no memory folder at $MEM)"
fi
