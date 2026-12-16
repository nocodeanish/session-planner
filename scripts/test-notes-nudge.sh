#!/usr/bin/env bash
# Self-test on made-up data in a temp folder: notes.sh, notes copied by
# handoff-new.sh, nudge.py reading the chat log, and stage-log.sh rework. HOME is a temp folder,
# so nothing real is read or written. Prints PASS or FAIL per case.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME"
ok=0; bad=0
t() { if [ "$2" = "$3" ]; then echo "PASS $1"; ok=$((ok+1)); else echo "FAIL $1 (got $2, want $3)"; bad=$((bad+1)); fi; }
has() { printf '%s' "$2" | grep -q -- "$3" && t "$1" 1 1 || t "$1" 0 1; }
mkdir -p "$T/repo" && cd "$T/repo" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init

# Notes
bash "$HERE/notes.sh" bogus "x" >/dev/null 2>&1; t "notes rejects unknown kind" $? 2
N="$(bash "$HERE/notes.sh" decision "Use the blue chart, not the table" "easier to read on a phone")"
bash "$HERE/notes.sh" ask "Always run the tests before a commit" >/dev/null
bash "$HERE/notes.sh" example "Like the March report: one number per line" "shows the layout wanted" >/dev/null
t "notes writes 3 lines" "$(grep -c '^- ' "$N")" 3
F="$(bash "$HERE/handoff-new.sh")"
D="$(awk '/^## Decisions so far/{f=1;next} /^## /{f=0} f' "$F")"
has "decision copied into hand-off" "$D" "blue chart"
has "copied notes still need a check" "$D" "TODO: check these"
E="$(awk '/^## Examples the user gave/{f=1;next} /^## /{f=0} f' "$F")"
has "example copied into hand-off" "$E" "March report"
S="$(awk '/^## Standing asks/{f=1;next} /^## /{f=0} f' "$F")"
has "ask copied into hand-off" "$S" "run the tests"
bash "$HERE/handoff-check.sh" "$F" >/dev/null; t "template with notes still fails until filled" $? 1

t "notes folder is kept out of git" "$(git status --short | wc -l | tr -d ' ')" 0
A="$(bash "$HERE/notes.sh" archive)"; t "archive renames the notes" "$([ -f "$A" ] && [ ! -f "$N" ] && echo yes)" yes
G="$(bash "$HERE/handoff-new.sh" "$T/second.md")"; t "archived notes stay out of the next hand-off" "$(grep -c 'blue chart' "$G")" 0

# Nudge: made-up chat logs
mkdir -p "$HOME/.claude/skills/session-planner" && cp "$HERE/../thresholds.json" "$HOME/.claude/skills/session-planner/"
iso() { python3 -c "import datetime,sys;print(datetime.datetime.fromtimestamp(float(sys.argv[1]),datetime.timezone.utc).isoformat().replace('+00:00','Z'))" "$1"; }
log() { # log <file> <tokens> <seconds ago> [sidechain tokens]
  local now; now=$(date +%s)
  { echo '{"type":"user","timestamp":"'"$(iso $((now-$3-5)))"'","message":{"role":"user","content":"hi"}}'
    echo '{"type":"assistant","timestamp":"'"$(iso $((now-$3)))"'","message":{"model":"claude-opus-5-5","usage":{"input_tokens":5,"cache_read_input_tokens":'"$(( $2 - 1005 ))"',"cache_creation_input_tokens":1000}}}'
    [ -n "${4:-}" ] && echo '{"type":"assistant","isSidechain":true,"timestamp":"'"$(iso $now)"'","message":{"usage":{"input_tokens":'"$4"'}}}'
  } > "$1"; }
run() { printf '{"session_id":"%s","transcript_path":"%s","permission_mode":"%s"}' "$1" "$2" "${3:-default}" | python3 -I "$HERE/nudge.py"; }
log "$T/a.jsonl" 120000 30;  t "silent below 300k" "$(run s1 "$T/a.jsonl")" ""
log "$T/a.jsonl" 310000 30;  O="$(run s1 "$T/a.jsonl")"; has "nudges at 310k" "$O" "about 310k"
has "nudge names the three choices" "$O" "stay, /compact with a focus line, or fresh"
t "nudges only once" "$(run s1 "$T/a.jsonl")" ""
log "$T/a.jsonl" 90000 30;   run s1 "$T/a.jsonl" >/dev/null
log "$T/a.jsonl" 305000 30;  has "re-arms after a compact" "$(run s1 "$T/a.jsonl")" "about 305k"
log "$T/b.jsonl" 200000 4000; O="$(run s2 "$T/b.jsonl")"; has "break nudge after an hour at 200k" "$O" "That cost is already spent"
t "break nudge only once per break" "$(run s2 "$T/b.jsonl")" ""
log "$T/c.jsonl" 100000 4000; t "no break nudge in a small chat" "$(run s3 "$T/c.jsonl")" ""
log "$T/d.jsonl" 100000 30 900000; t "sub-agent lines ignored" "$(run s4 "$T/d.jsonl")" ""
log "$T/e.jsonl" 320000 30;  has "plan mode reminder" "$(run s5 "$T/e.jsonl" plan)" "leave it before writing the hand-off"
t "silent with no log and no state" "$(run s6 "$T/none.jsonl")" ""

{ cat "$T/b.jsonl"; echo '{"type":"system","subtype":"compact_boundary","timestamp":"'"$(iso "$(date +%s)")"'"}'; } > "$T/f.jsonl"
t "no nudge on the old size after a compact" "$(run s7 "$T/f.jsonl")" ""
echo '{"nudge_tokens": []}' > "$HOME/.claude/skills/session-planner/thresholds.json"
t "an empty list turns the size nudge off" "$(run s8 "$T/e.jsonl" 2>&1)" ""

# Without git, a note saved in the project folder is found from a subfolder
mkdir -p "$T/plain/sub" && cd "$T/plain" && bash "$HERE/notes.sh" decision "Keep the green button" >/dev/null && cd sub
t "note found from a subfolder without git" "$(grep -c 'green button' "$(bash "$HERE/handoff-new.sh")")" 1
chmod a-w "$T/plain/.claude/handoffs/notes.md"; bash "$HERE/notes.sh" ask "x" >/dev/null 2>&1; C=$?
t "a failed write is reported" "$([ "$(id -u)" = 0 ] && echo 2 || echo $C)" 2
cd "$T/repo"

# Stage log rework
bash "$HERE/stage-log.sh" unknown build - unknown >/dev/null
O="$(bash "$HERE/stage-log.sh" rework yes)"; has "rework fills the open row" "$O" "rework set"
t "row now says yes" "$(tail -1 "$HOME/.claude/session-planner/log.tsv" | cut -f9)" yes
has "no open row left" "$(bash "$HERE/stage-log.sh" rework no)" "no row with rework unknown"
echo "passed $ok, failed $bad"; [ "$bad" -eq 0 ]
