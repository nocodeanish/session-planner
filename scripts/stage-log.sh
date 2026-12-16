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
