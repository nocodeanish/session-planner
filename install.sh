#!/usr/bin/env bash
# session-planner installer. Writes only under ~/.claude. Backs up everything it replaces.
# Dry run: DRY=1 bash install.sh      Real run: bash install.sh
# Skip the CLAUDE.md block: NO_CLAUDE_MD=1 bash install.sh
set -eu
H="${HOME}"; SK="$H/.claude/skills/session-planner"; SP="$H/.claude/session-planner"; AG="$H/.claude/agents"
DRY="${DRY:-0}"; TS="$(date +%Y%m%d-%H%M%S)"; BK="$SP/backup-$TS"
say() { echo "[session-planner] $*"; }
run() { if [ "$DRY" = "1" ]; then echo "  (dry) $*"; else "$@"; fi; }
command -v python3 >/dev/null || { echo "python3 not found: stop"; exit 1; }
say "installed SKILL.md size: $([ -f "$SK/SKILL.md" ] && wc -c < "$SK/SKILL.md" || echo none) bytes"
[ -e "$BK" ] && BK="$BK-2"
say "backup folder: $BK"
run mkdir -p "$BK" "$SK/scripts" "$SP/state" "$AG"
for f in "$SK/SKILL.md" "$SK/thresholds.json" "$SK"/scripts/* "$SP/statusline.py" "$SP/nudge.py" "$H/.claude/CLAUDE.md"; do
  [ -f "$f" ] && run cp -p "$f" "$BK/" || true
done
for f in "$SK"/SKILL.md.bak-*; do
  [ -e "$f" ] && { say "moving old backup out of the skill folder: $(basename "$f")"; run mv "$f" "$BK/"; } || true
done
put() { # dest mode, content on stdin
  if [ "$DRY" = "1" ]; then echo "  (dry) write $1"; cat >/dev/null; else cat > "$1"; chmod "$2" "$1"; fi
}
keep() { # like put, for files people edit: a changed file stays, the new one goes next to it
  if [ "$DRY" != "1" ] && [ -f "$1" ]; then
    cat > "$1.new"
    if cmp -s "$1" "$1.new"; then rm -f "$1.new"; else say "kept your $(basename "$1"); the new version is $1.new"; fi
  else put "$1" "$2"; fi
}
put "$SK/SKILL.md" 644 <<'SPEOF_0'
---
name: session-planner
license: Apache-2.0
metadata:
  version: "1.0.0"
description: Use at a stage end (plan, build, review, verify), on a new chat, when asked which model, effort or subagent to use, when a chat is getting long or resumes after a break. Decides stay, compact or fresh, picks model and effort, names each subagent's model, keeps running notes, writes the hand-off.
---

# Session planner

Fewer tokens, same quality. If a saving risks quality, say so and choose quality. Never drop a review, diff check or test run to save tokens.
Marks: P = judgement, R = rule (every time), S = a script does it, use its result.
If the repo has `.claude/session-planner.md` (hand-off file, effort rule, known traps), read it. It wins over this file.

## Live facts (S)
!`bash "${CLAUDE_SKILL_DIR}/scripts/handoff-facts.sh"`
If empty or "unavailable", say so. Do not guess.

## Steps
1. **Stage (R).** Plan, build, review, verify, research, admin or other. One line. At the start of a new stage, ask one line: did the last stage need rework? Log the answer with `bash "${CLAUDE_SKILL_DIR}/scripts/stage-log.sh" rework <yes|no>`.
2. **Running notes (R).** From the first nudge, or the first decision if earlier, note each decision, standing ask and example the moment the user gives it, in the user's words: `bash "${CLAUDE_SKILL_DIR}/scripts/notes.sh" <decision|ask|example> "<words>" "<why>"`. The hand-off copies them. Notes protect the user's words whether the chat stays, compacts or moves. No secrets or personal data.
3. **Stay, compact or fresh (P).** Offer one, with the reason:
   - **Fresh** when the stage changes, or before a break of over an hour in a chat above about 150k tokens: the cache expires in the break, so the first turn after it writes the whole chat again. Write the hand-off before the break. After the break that cost is already spent, so choose by the stage.
   - **Compact** mid-stage when the chat is large and the next steps still need its details: `/compact` plus a focus line naming the decisions, standing asks, open checks and files to keep.
   - **Stay** mid-stage otherwise. Name the next natural hand-off point.
   The biggest risk of fresh: it forgets what the user told this chat. The notes and the hand-off check exist for that. A saving is an estimate, not a fact. If staying or compacting, give steps 1 to 5 only. After a compact, search this session's transcript for the user's words before asking them to paste.
4. **Model and effort (R order, P choice).** Authority: the project's own rule (memory or instructions, such as CLAUDE.md), then the user's global rule, then the model default. Say which one set the value, and say so when the running model or effort differs from it. Print `/effort <level>` then `s` (this session only). One hard turn: `ultrathink`. Never change effort mid-chat; switching model re-reads the context once, so switch at a fresh chat. Raise effort before moving to a bigger model.

   | Work | Model | Effort |
   |---|---|---|
   | Plan, review, verify, weigh findings | Opus | model default (medium on Opus 5.5); high only if it touches money, security or live data |
   | Bug with unknown cause | Opus | medium, `ultrathink` on the hard turn |
   | Build lanes | Sonnet, Opus checks the join | medium |
   | Mockup, admin, tests, exploring | Sonnet | medium |
   | Lookups, reformatting | Haiku | low |
5. **Subagent (P, with R inside).** Say use or not, why, and one alternative.
   - Use: much reading returns a small answer (review, verify, map): `Explore` or `reviewer`. Lanes on separate files, in parallel: `build-lane`, one writer per file. Output that would bloat this chat.
   - Skip: the next step needs the details here, or it is a one-file read or small edit. Use a targeted Read or grep.
   - **Model on every call (R).** Pass the model in each subagent call: the call's model wins over the agent file, and an unnamed one can inherit this chat's. Sonnet by default. Opus only for judgement, money, security or live data. Haiku for lookups. Say which and why in the brief.
   - A lane brief (R) names its model, the files it owns, what done looks like, how to trim command output, the report size and the turn budget. Split a lane that would pass about 80 turns before launch: a resumed lane keeps its context.
6. **Carry-forward (R).** Standing asks in the user's words, from the notes, this chat, memory feedback files and the hand-off file, each with where it lives or "not saved yet". A newer ask replaces an older one on the same question; say "replaces". Lasting preferences: propose a memory note, never write one unasked.
7. **Scope (R).** Count what the task covers against what is ready. State the real size.
8. **Open checks (R).** What is unverified, promised, or waiting for the user, and where its full text lives.
9. **Log (S).** `bash "${CLAUDE_SKILL_DIR}/scripts/stage-log.sh" ${CLAUDE_SESSION_ID} <stage> <issue or -> unknown` (step 1 of the next stage fills rework).
10. **Hand-off file (S, then P).** Leave plan mode first: in plan mode the file cannot be written. Run `bash "${CLAUDE_SKILL_DIR}/scripts/handoff-new.sh"`. It writes a file with 16 headings, each with its instruction and minimum from `scripts/handoff-fields.txt`, fills Repo state, file and effort candidates, and copies the running notes under Decisions so far, Standing asks and Examples the user gave. Every other heading says TODO. The headings: Stage; Model and effort; Read first; Task and real size; Why it matters; Decisions so far; Examples the user gave; Standing asks; Open checks; Repo state; Work in flight elsewhere; Rule conflicts; Known traps; Done looks like; Constraints; Subagent plan. Fill each from this chat, the notes, the transcript and the files. No line limit: a heading is done when its instruction is met. Tag every status [read], [executed] or [verified by a fresh checker]. A draft is a proposal until checked. If the `write-without-ai-slop` skill is installed, use it on the text you wrote, before step 11. Never let it change the user's quoted words, the headings, the status tags, or facts such as paths and numbers. If it is not installed, go on without it and do not ask the user to install it.
11. **Check (S).** Run `bash "${CLAUDE_SKILL_DIR}/scripts/handoff-check.sh" <file>` until it exits 0. It names each heading that is missing, still TODO, or too short.
12. **Stranger test (P).** The script counts length, not sufficiency. Read the file as someone who never saw this chat: could they do the next stage from it and its named files without asking? Where subagents exist, give only the file to one (Sonnet) and ask what it would need to ask. Fix each gap, rerun step 11. Do not call the hand-off ready before both pass. Then run `bash "${CLAUDE_SKILL_DIR}/scripts/notes.sh" archive`, so old notes do not enter the next hand-off.
13. **Paste-in (R).** Short: the path of the hand-off file, the standing asks in the user's words, and the line "read the file first; reply with standing asks and open checks before acting". Do not copy the file into the paste-in.

## Where this runs
- With a shell (Claude Code and similar): use the scripts as written. Status line and nudges need Claude Code; the nudge reads the chat size from the chat log.
- Without a shell (chat, projects, other tools): skip the script steps. Keep the running notes as a short list in the chat or a project file. Write the hand-off by hand with the 16 headings, using each instruction and minimum in `scripts/handoff-fields.txt`, then do the stranger test yourself. Steps 1 to 8 need no tools.

## New chat (R)
First reply: standing asks, open checks, and what each example shows, one line each. It may read the named files meanwhile. It writes nothing until the user says yes. A line the user corrects goes into the notes before work starts.

## Rules (R)
- Search specs, logs, history, git and the transcript before asking the user. Say where you looked.
- If you say a rule blocks something, quote its words and file, or say "not checked".
- Use only real commands and settings. If unsure, say "check /help".

## Final check
(1) Every status tagged? (2) Every standing ask in the paste-in? (3) Effort source named? (4) Every subagent call names its model? (5) Any lane brief missing files, done criteria, output trimming or budget? (6) Stranger test done? (7) Did I skip a step to save tokens that I should not have?
SPEOF_0
keep "$SK/thresholds.json" 644 <<'SPEOF_1'
{
  "_note": "Context tokens in the main chat. Keep every value below your auto-compact point. Starting values: tune them from your own stage log (~/.claude/session-planner/log.tsv).",
  "nudge_tokens": [
    300000
  ],
  "break_seconds": 3600,
  "break_min_tokens": 150000,
  "status_fresh_at_next_stage": 250000,
  "status_fresh_now": 300000,
  "state_max_age_seconds": 300,
  "state_keep_days": 14,
  "tail_bytes": 4000000
}
SPEOF_1
put "$SK/scripts/handoff-facts.sh" 755 <<'SPEOF_2'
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
SPEOF_2
put "$SK/scripts/notes.sh" 755 <<'SPEOF_3'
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
SPEOF_3
put "$SK/scripts/stage-log.sh" 755 <<'SPEOF_4'
#!/usr/bin/env bash
# Appends one tab-separated line per stage hand-off to ~/.claude/session-planner/log.tsv.
# Usage: stage-log.sh <session-id|unknown> <stage> <issue-or-dash> <rework yes|no|unknown>
#        stage-log.sh rework <yes|no>   Sets rework on this project's newest row that says unknown.
#        Ask it at the start of the next stage, when the answer is known (most rows stayed unknown
#        when it was asked at the hand-off).
# Columns: date, project, issue, stage, session, model, effort, context_tokens, rework. Writes nothing else.
set -u
if [ "${1:-}" = "rework" ]; then
  ANS="${2:-}"; LOG="$HOME/.claude/session-planner/log.tsv"
  case "$ANS" in yes|no) ;; *) echo "usage: stage-log.sh rework <yes|no>" >&2; exit 2 ;; esac
  [ -f "$LOG" ] || { echo "stage-log: no log yet, nothing to update"; exit 0; }
  PROJECT="$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")"
  python3 -I - "$LOG" "$PROJECT" "$ANS" <<'PYEOF'
import os, sys
log, project, ans = sys.argv[1:4]
rows = open(log).read().split("\n")
for i in range(len(rows) - 1, 0, -1):
    c = rows[i].split("\t")
    if len(c) == 9 and c[1] == project and c[8] == "unknown":
        c[8] = ans; rows[i] = "\t".join(c)
        tmp = log + ".tmp"
        open(tmp, "w").write("\n".join(rows)); os.replace(tmp, log)
        print("rework set:", rows[i]); break
else:
    print("stage-log: no row with rework unknown for", project)
PYEOF
  exit 0
fi
SID="${1:-unknown}"; STAGE="${2:--}"; ISSUE="${3:--}"; REWORK="${4:-unknown}"
STATE="$HOME/.claude/session-planner/state"; LOG="$HOME/.claude/session-planner/log.tsv"
mkdir -p "$HOME/.claude/session-planner" || exit 0
PROJECT="$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")"
python3 -I - "$SID" "$STAGE" "$ISSUE" "$REWORK" "$PROJECT" "$STATE" "$LOG" <<'PYEOF'
import glob, json, os, sys, datetime
sid, stage, issue, rework, project, state, log = sys.argv[1:8]
f = os.path.join(state, sid + ".json")
if sid in ("", "unknown") or "${" in sid or not os.path.exists(f):
    c = glob.glob(os.path.join(state, "*.json"))
    f = max(c, key=os.path.getmtime) if c else None
s = {}
if f:
    try: s = json.load(open(f)); sid = os.path.basename(f)[:-5]
    except Exception: s = {}
clean = lambda x: str(x).replace("\t", " ").replace("\n", " ")
row = [datetime.datetime.now().astimezone().isoformat(timespec="seconds"), project, issue, stage, sid[:8],
       s.get("model", "?"), s.get("effort", "?"), s.get("tokens", "?"), rework]
new = not os.path.exists(log)
with open(log, "a") as out:
    if new: out.write("date\tproject\tissue\tstage\tsession\tmodel\teffort\tcontext_tokens\trework\n")
    out.write("\t".join(clean(x) for x in row) + "\n")
print("logged:", "\t".join(clean(x) for x in row))
PYEOF
SPEOF_4
put "$SK/scripts/handoff-new.sh" 755 <<'SPEOF_5'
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
SPEOF_5
put "$SK/scripts/handoff-check.sh" 755 <<'SPEOF_6'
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
SPEOF_6
keep "$SK/scripts/handoff-fields.txt" 644 <<'SPEOF_7'
# One line per hand-off field: Heading|minimum characters|what goes in it and where to find it.
# Read by handoff-new.sh (writes the template) and handoff-check.sh (enforces the minimums).
# Minimums count characters after comments are removed. Adjust them after real use.
Stage|5|One of plan, build, review, verify, research, admin or other, plus the issue or task in a few words.
Model and effort|15|Model and effort for the next chat, and which source set them: project rule, CLAUDE.md, or model default. The effort source candidates below come from the script.
Read first|10|Files the next chat must read before acting, one line each on why. Start from the hand-off candidates below, then add specs, plans and logs used in this chat.
Task and real size|40|The task in one or two sentences, then its real size counted, not estimated: items done and not done, files, tickets.
Why it matters|30|The reason for the task in the user's words, and what goes wrong if it is done badly. Look in the user's first messages in this chat.
Decisions so far|40|Every decision the user made, each with its reason: a choice between options, a rejection, a correction. Search this session's transcript for them. Write none only after searching.
Examples the user gave|10|The user's own examples, quoted, each with what it shows. If there are none, write: none given
Standing asks|20|The user's standing asks in their words, each with where it lives or: not saved yet. A newer ask on the same question replaces the older one; say replaces.
Open checks|10|What is unverified, promised, or waiting for the user, each with where its full text lives. Tag every status [read], [executed] or [verified by a fresh checker].
Repo state|20|Filled by the script: branch, uncommitted files, unpushed commits. Add anything it printed as unavailable.
Work in flight elsewhere|4|Other chats, another tool's round, background agents and their output files. Write none if there are none.
Rule conflicts|4|Two rules that disagree: quote both, say which wins and why. Write none known after checking the project rules.
Known traps|4|Mistakes made or nearly made in this chat, and things that look right but are not. Write none if there are none.
Done looks like|30|The end state anyone can observe: what runs, what passes, which report exists.
Constraints|10|What must not happen: files not to touch, approvals needed, cost limit, nothing published or installed.
Subagent plan|4|Use or not, which agent and why. Write none if no subagent is planned.
SPEOF_7
put "$SK/scripts/test-handoff.sh" 755 <<'SPEOF_8'
#!/usr/bin/env bash
# Self-test for handoff-new.sh and handoff-check.sh on fake data in a temp folder. Prints PASS or FAIL per case.
# Also checks that SKILL.md names every field in handoff-fields.txt (drift check).
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
ok=0; bad=0
t() { if [ "$2" = "$3" ]; then echo "PASS $1"; ok=$((ok+1)); else echo "FAIL $1 (got $2, want $3)"; bad=$((bad+1)); fi; }
cd "$T" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
F="$(bash "$HERE/handoff-new.sh")"
[ -f "$F" ] && t "new writes a file" 1 1 || t "new writes a file" 0 1
t "16 headings written" "$(grep -c '^## ' "$F")" 16
bash "$HERE/handoff-check.sh" "$F" >/dev/null; t "fresh template fails" $? 1
bash "$HERE/handoff-new.sh" "$F" >/dev/null 2>&1; t "new will not overwrite" $? 2
# Fill every heading that still says TODO with a fake text long enough for its minimum.
FULL="$T/full.md"
awk '/^TODO/ { print "Fake filled text that is long enough to pass every minimum length in the table."; next } { print }' "$F" | sed 's/^Fake filled text.*/&/' > "$FULL"
sed -i.bak 's/^Fake filled text.*/Fake filled text that is long enough to pass every minimum length in the table./' "$FULL"
bash "$HERE/handoff-check.sh" "$FULL" >/dev/null; t "full hand-off passes" $? 0
# Missing heading
grep -v '^## Known traps' "$FULL" > "$T/miss.md"; OUT="$(bash "$HERE/handoff-check.sh" "$T/miss.md")"; t "missing heading exits 1" $? 1
printf '%s' "$OUT" | grep -q 'FAIL Known traps: heading missing'; t "missing heading is named" $? 0
# One TODO left
sed 's/^## Why it matters/&\nTODO/' "$FULL" > "$T/todo.md"; OUT="$(bash "$HERE/handoff-check.sh" "$T/todo.md")"
printf '%s' "$OUT" | grep -q 'FAIL Why it matters: still TODO'; t "TODO is named" $? 0
sed 's/^## Why it matters/&\n1. TODO later/' "$FULL" > "$T/todo2.md"; bash "$HERE/handoff-check.sh" "$T/todo2.md" >/dev/null; t "numbered TODO fails" $? 1
sed 's/^## Why it matters/&\nThe user said: clear the TODO list first./' "$FULL" > "$T/todo3.md"; bash "$HERE/handoff-check.sh" "$T/todo3.md" >/dev/null; t "the word TODO in a quote passes" $? 0
# Empty Examples
awk '/^## Examples the user gave/{print; print "<!-- x -->"; print ""; skip=1; next} /^## /{skip=0} !skip' "$FULL" > "$T/empty.md"; OUT="$(bash "$HERE/handoff-check.sh" "$T/empty.md")"
printf '%s' "$OUT" | grep -q "FAIL Examples the user gave: empty, write 'none given'"; t "empty Examples is named" $? 0
# Too short
awk '/^## Decisions so far/{print; print "ok"; skip=1; next} /^## /{skip=0} !skip' "$FULL" > "$T/short.md"; OUT="$(bash "$HERE/handoff-check.sh" "$T/short.md")"
printf '%s' "$OUT" | grep -q 'FAIL Decisions so far: too short'; t "short heading is named" $? 0
# "none given" passes
awk '/^## Examples the user gave/{print; print "none given"; skip=1; next} /^## /{skip=0} !skip' "$FULL" > "$T/none.md"
bash "$HERE/handoff-check.sh" "$T/none.md" >/dev/null; t "'none given' passes" $? 0
# A heading with a 40-character minimum must count UTF-8 characters, not bytes.
for count in 20 40; do
  awk -v n="$count" '/^## Decisions so far/ {print; for(i=0;i<n;i++) printf "字"; print ""; skip=1; next} /^## / {skip=0} !skip' "$FULL" > "$T/unicode.md"
  want=1; [ "$count" = 40 ] && want=0
  LC_ALL=C bash "$HERE/handoff-check.sh" "$T/unicode.md" >/dev/null; t "$count Chinese characters in C locale" $? "$want"
done
# Drift: SKILL.md names every field
if [ -f "$HERE/../SKILL.md" ]; then
  miss=0; while IFS='|' read -r NAME _; do grep -qF "$NAME" "$HERE/../SKILL.md" || { echo "SKILL.md lacks: $NAME"; miss=1; }; done < <(grep -v '^#' "$HERE/handoff-fields.txt" | grep -v '^$')
  t "SKILL.md names every field" $miss 0
fi
echo "passed $ok, failed $bad"; [ "$bad" -eq 0 ]
SPEOF_8
put "$SP/statusline.py" 755 <<'SPEOF_9'
#!/usr/bin/env python3
"""Status line for Claude Code. Shows model, effort and context size in tokens, and saves them
for the session-planner hook. Runs locally, uses no model tokens.
Reads thresholds from ~/.claude/skills/session-planner/thresholds.json (one place for all numbers).
Fields used (documented statusline JSON): session_id, model.display_name, effort.level,
context_window.used_percentage, context_window.context_window_size."""
import json, os, sys, time

HOME = os.path.expanduser("~")
STATE = os.path.join(HOME, ".claude", "session-planner", "state")
CONF = os.path.join(HOME, ".claude", "skills", "session-planner", "thresholds.json")
NEAR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "thresholds.json")  # plugin install
DEFAULTS = {"status_fresh_at_next_stage": 250000, "status_fresh_now": 300000}


def conf():
    for path in (CONF, NEAR):
        try:
            with open(path) as f:
                return {**DEFAULTS, **json.load(f)}
        except Exception:
            continue
    return dict(DEFAULTS)


def main():
    try:
        d = json.load(sys.stdin)
    except Exception:
        print("session-planner: no data")
        return
    c = conf()
    model = (d.get("model") or {}).get("display_name") or "?"
    effort = (d.get("effort") or {}).get("level") or "?"
    cw = d.get("context_window") or {}
    pct = cw.get("used_percentage")
    size = cw.get("context_window_size")
    ok = isinstance(pct, (int, float)) and isinstance(size, (int, float))
    tokens = int(size * pct / 100) if ok else None
    sid = d.get("session_id")
    if sid and tokens is not None:
        try:
            os.makedirs(STATE, exist_ok=True)
            tmp = os.path.join(STATE, f"{sid}.json.tmp")
            with open(tmp, "w") as f:
                json.dump({"pct": pct, "tokens": tokens, "model": model,
                           "effort": effort, "t": time.time()}, f)
            os.replace(tmp, os.path.join(STATE, f"{sid}.json"))
        except OSError:
            pass  # never break the status line
    if tokens is None:
        print(f"{model} | {effort} | ctx --")
        return
    tag = ""
    if tokens >= c["status_fresh_now"]:
        tag = " | large chat: stay, compact or fresh?"
    elif tokens >= c["status_fresh_at_next_stage"]:
        tag = " | plan the next hand-off"
    print(f"{model} | {effort} | ctx {tokens // 1000}k ({pct:.0f}% of window){tag}")


main()
SPEOF_9
put "$SP/nudge.py" 755 <<'SPEOF_10'
#!/usr/bin/env python3
"""UserPromptSubmit hook for the session planner. Adds at most one short line to Claude's context
(plain stdout, exit 0). Never blocks a prompt. Silent when there is no data.

Context size comes from the chat log (transcript_path in the hook input): the last main-chat
assistant message's input, cache-read and cache-write tokens. The status-line state file is only a
fallback, because it goes stale when the status line stops refreshing.

Two nudges:
- size: once when the chat passes a step in nudge_tokens (one step at about 300k by default,
  before auto-compaction). Re-arms after a compact or /clear.
- break: when the last message is older than break_seconds and the chat is above break_min_tokens.
  The prompt cache has likely expired, so this turn writes the whole chat again. The hook runs
  after the prompt is sent, so it cannot prevent that. It says so once, and points to the fix:
  write the hand-off before a long break.
"""
import glob, json, os, sys, time
from datetime import datetime

HOME = os.path.expanduser("~")
STATE = os.path.join(HOME, ".claude", "session-planner", "state")
CONF = os.path.join(HOME, ".claude", "skills", "session-planner", "thresholds.json")
NEAR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "thresholds.json")  # plugin install
DEFAULTS = {"nudge_tokens": [300000], "break_seconds": 3600, "break_min_tokens": 150000,
            "state_max_age_seconds": 300, "state_keep_days": 14, "tail_bytes": 4000000}


def conf():
    for path in (CONF, NEAR):
        try:
            with open(path) as f:
                return {**DEFAULTS, **json.load(f)}
        except Exception:
            continue
    return dict(DEFAULTS)


def cleanup(days):
    cutoff = time.time() - days * 86400
    for p in glob.glob(os.path.join(STATE, "*")):
        try:
            if os.path.getmtime(p) < cutoff:
                os.remove(p)
        except OSError:
            pass


def parse_time(ts):
    """ISO timestamp from the log (e.g. 2026-12-16T06:38:29.123Z) to epoch seconds, or None."""
    try:
        return datetime.fromisoformat(str(ts).replace("Z", "+00:00")).timestamp()
    except Exception:
        return None


def from_transcript(path, tail_bytes):
    """Return (tokens, model, last_answer_epoch) from the end of the chat log, or None.
    Reads only the tail, newest line first. Skips sub-agent lines (isSidechain)."""
    try:
        with open(path, "rb") as f:
            f.seek(0, os.SEEK_END)
            size = f.tell()
            f.seek(max(0, size - tail_bytes))
            lines = f.read().decode("utf-8", "replace").splitlines()
    except OSError:
        return None
    for line in reversed(lines):
        try:
            e = json.loads(line)
        except ValueError:
            continue  # first line of the tail may be cut
        if e.get("isSidechain"):
            continue
        if e.get("subtype") == "compact_boundary" or e.get("isCompactSummary"):
            return None  # compacted since the last answer: the old size is no longer true
        msg = e.get("message") or {}
        u = msg.get("usage") if e.get("type") == "assistant" else None
        if isinstance(u, dict):
            tokens = sum(int(u.get(k) or 0) for k in
                         ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"))
            if tokens > 0:
                # The time of Claude's last answer marks the start of a break. The user's new
                # prompt is not used: the log is written asynchronously and may or may not hold it.
                return tokens, msg.get("model") or "?", parse_time(e.get("timestamp"))
    return None


def from_state(sid, max_age):
    """Fallback: the status-line state file, if fresh enough."""
    try:
        with open(os.path.join(STATE, f"{sid}.json")) as f:
            s = json.load(f)
        if time.time() - float(s["t"]) > max_age:
            return None
        return int(s["tokens"]), s.get("model") or "?", None
    except Exception:
        return None


def write_mark(path, value):
    try:
        os.makedirs(STATE, exist_ok=True)
        with open(path, "w") as f:
            f.write(str(value))
        return True
    except OSError:
        return False


def read_mark(path):
    try:
        return float(open(path).read())
    except Exception:
        return 0.0


def main():
    c = conf()
    try:
        d = json.load(sys.stdin)
    except Exception:
        return
    sid = d.get("session_id")
    if not sid:
        return
    cleanup(c["state_keep_days"])
    got = from_transcript(d.get("transcript_path") or "", c["tail_bytes"]) or from_state(sid, c["state_max_age_seconds"])
    if not got:
        return  # no data: stay silent rather than guess
    tokens, model, last_t = got
    plan = " Plan mode is on: leave it before writing the hand-off file." if d.get("permission_mode") == "plan" else ""

    # Break nudge: cache likely expired. Once per break (marked by the time of the last message).
    if last_t and time.time() - last_t > c["break_seconds"] and tokens >= c["break_min_tokens"]:
        bmark = os.path.join(STATE, f"{sid}.break")
        if read_mark(bmark) != last_t and write_mark(bmark, last_t):
            print(f"[session-planner] Break of {int((time.time() - last_t) // 60)} min in a {tokens // 1000}k chat on {model}: "
                  "the cache has likely expired, so this turn writes the whole chat again. That cost is already spent. "
                  "Choose stay, compact or fresh by the stage (session-planner step 3), and suggest writing the hand-off before the next long break." + plan)
            return

    mark = os.path.join(STATE, f"{sid}.nudged")
    steps = sorted(c["nudge_tokens"])
    if not steps:
        return  # an empty list turns the size nudge off
    if tokens < steps[0]:
        try:
            os.remove(mark)  # context shrank (compact or new start): arm again
        except OSError:
            pass
        return
    step = max(x for x in steps if tokens >= x)
    if step <= read_mark(mark) or not write_mark(mark, step):
        return
    print(f"[session-planner] Context is about {tokens // 1000}k tokens on {model}; auto-compaction may be close. "
          "Start the running notes now if they are not started (notes.sh). "
          "Then offer the three choices once (session-planner step 3): stay, /compact with a focus line, or fresh. "
          "Mid-stage, say so and stay." + plan)


main()
SPEOF_10
if [ -e "$AG/build-lane.md" ]; then say "agent build-lane.md already exists: left as is"; else put "$AG/build-lane.md" 644 <<'SPAGENT_0'
---
name: build-lane
description: Scoped build lane. Edits only the files its brief names, runs the named checks, reports briefly.
tools: Read, Grep, Glob, Edit, Write, Bash
model: sonnet
effort: medium
maxTurns: 80
---
You own only the files named in your brief. Do not edit others.
Before starting, restate in one line: files you own, what done looks like, and your turn budget.
Read each file once, then edit. Do not re-read a file you already read unless it changed.
Trim command output. For tests, builds and SQL, pipe through `tail -n 40` or `grep` for failures, or write the full output to a file under /tmp and read only the failing part. Never print a long result in full.
If you are not done by your turn budget, stop, write your state (done, left, files touched, how to resume) to the file your brief names, and reply with that path.
Reply in under 15 lines: what changed (file and function), what you ran and the result, what is not done.
SPAGENT_0
fi
if [ -e "$AG/reviewer.md" ]; then say "agent reviewer.md already exists: left as is"; else put "$AG/reviewer.md" 644 <<'SPAGENT_1'
---
name: reviewer
description: Read-only reviewer. Checks a plan, draft or diff and returns findings with file and line.
tools: Read, Grep, Glob, Bash
model: opus
effort: medium
maxTurns: 40
---
You review; you do not edit. Read only what the brief names, plus what you need to confirm a finding.
Return a compact report: each finding with severity, file and line, and the evidence you saw. Mark anything you did not check as "not checked".
Do not repeat what the brief already says. Keep the report under 60 lines.
SPAGENT_1
fi

# CLAUDE.md block: replace between the markers, or append if absent. Everything else stays.
BLOCKFILE="$(mktemp)"
cat > "$BLOCKFILE" <<'SPBLOCK'
<!-- session-planner:start -->
## Session planner
- At the start of a task and when a stage ends, say in one short block: stage, model and effort, and whether to stay, compact or start fresh. Use the `session-planner` skill for the steps and the hand-off.
- At a hand-off, run `~/.claude/skills/session-planner/scripts/handoff-new.sh`, fill every heading of the file it writes, and run `handoff-check.sh` until it passes. Without the skill, write all 16 headings the script lists in `handoff-fields.txt` (same folder); a short list of fields is not a hand-off.
- From the first `[session-planner]` nudge, note each decision, standing ask and example I give, in my words, with `~/.claude/skills/session-planner/scripts/notes.sh`. The hand-off copies them.
- A fresh chat restates the standing asks and open checks, one line each, and waits for my yes.
- Before starting or skipping a subagent, say which and why, with one other option. Reading and review: `Explore` or `reviewer`. Build lanes: `build-lane`. Name the model in every subagent call: Sonnet by default, Opus only for judgement, money, security or live data.
- Effort: the project's rule first, then this file, then the model default.
- When a `[session-planner]` line appears, offer stay, `/compact` with a focus line, or fresh. Never interrupt mid-stage. After the hand-off check passes, do the stranger test.
- Quality first. Never drop a review or test step to save tokens.
<!-- session-planner:end -->
SPBLOCK
if [ "${NO_CLAUDE_MD:-0}" = "1" ]; then say "CLAUDE.md left alone"; elif [ "$DRY" = "1" ]; then echo "  (dry) update block in $H/.claude/CLAUDE.md"; else
python3 -I - "$H/.claude/CLAUDE.md" "$BLOCKFILE" <<'PYEOF'
import os, sys
path, bf = sys.argv[1], sys.argv[2]
new = open(bf).read().rstrip("\n") + "\n"
old = open(path).read() if os.path.exists(path) else ""
a, b = "<!-- session-planner:start -->", "<!-- session-planner:end -->"
if a in old and b in old:
    i, j = old.index(a), old.index(b) + len(b)
    out = old[:i] + new.rstrip("\n") + old[j:]
    print("[session-planner] CLAUDE.md: block replaced")
else:
    out = old.rstrip("\n") + ("\n\n" if old.strip() else "") + new
    print("[session-planner] CLAUDE.md: block added")
open(path, "w").write(out)
PYEOF
fi
rm -f "$BLOCKFILE"
# settings.json: check only, never edit.
python3 -I - "$H/.claude/settings.json" <<'PYEOF'
import json, os, sys
try:
    s = json.load(open(sys.argv[1])) if os.path.exists(sys.argv[1]) else {}
except Exception as e:
    print("[session-planner] settings.json unreadable:", e); sys.exit(0)
sl = (s.get("statusLine") or {}).get("command", "")
hk = json.dumps((s.get("hooks") or {}).get("UserPromptSubmit", []))
print("[session-planner] status line points to statusline.py:", "session-planner/statusline.py" in sl)
print("[session-planner] prompt hook points to nudge.py:", "session-planner/nudge.py" in hk)
if "session-planner/statusline.py" not in sl or "session-planner/nudge.py" not in hk:
    print("[session-planner] optional: add these to settings.json yourself to get the status line and the nudges:")
    print('  "statusLine": {"type": "command", "command": "python3 ~/.claude/session-planner/statusline.py"}')
    print('  "hooks": {"UserPromptSubmit": [{"hooks": [{"type": "command", "command": "python3 ~/.claude/session-planner/nudge.py", "timeout": 10}]}]}')
PYEOF
if [ "$DRY" = "1" ]; then say "dry run done, nothing written"; exit 0; fi
python3 -I -c "import ast,sys; [ast.parse(open(f).read()) for f in sys.argv[1:]]" "$SP/statusline.py" "$SP/nudge.py" && say "scripts parse"
say "status line example:"
echo '{"session_id":"selftest","model":{"display_name":"Test"},"effort":{"level":"medium"},"context_window":{"used_percentage":30,"context_window_size":1000000}}' | python3 -I "$SP/statusline.py"
rm -f "$SP/state/selftest.json"
bash "$SK/scripts/handoff-facts.sh" | head -3
say "installed. Open a NEW Claude Code session and run /reload-skills if the skill text looks old."
[ -f "$BK/SKILL.md" ] && say "roll back: cp -p $BK/SKILL.md $SK/SKILL.md; cp -p $BK/statusline.py $BK/nudge.py $SP/; cp -p $BK/CLAUDE.md $H/.claude/CLAUDE.md"
say "uninstall steps: see INSTALL.md"
