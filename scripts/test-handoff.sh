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
