"""Builds install.sh (one paste in Terminal) from the files in this folder. Run: python3 -I build-installer.py"""
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
# (source relative to this folder, destination variable and path under it, mode)
FILES = [
    ("SKILL.md", "$SK/SKILL.md", "644"),
    ("thresholds.json", "$SK/thresholds.json", "644"),
    ("scripts/handoff-facts.sh", "$SK/scripts/handoff-facts.sh", "755"),
    ("scripts/notes.sh", "$SK/scripts/notes.sh", "755"),
    ("scripts/stage-log.sh", "$SK/scripts/stage-log.sh", "755"),
    ("scripts/handoff-new.sh", "$SK/scripts/handoff-new.sh", "755"),
    ("scripts/handoff-check.sh", "$SK/scripts/handoff-check.sh", "755"),
    ("scripts/handoff-fields.txt", "$SK/scripts/handoff-fields.txt", "644"),
    ("scripts/test-handoff.sh", "$SK/scripts/test-handoff.sh", "755"),
    ("scripts/statusline.py", "$SP/statusline.py", "755"),
    ("scripts/nudge.py", "$SP/nudge.py", "755"),
]
EDITABLE = {"thresholds.json", "scripts/handoff-fields.txt"}
AGENTS = ["agents/build-lane.md", "agents/reviewer.md"]
head = r'''#!/usr/bin/env bash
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
'''
parts = [head]
for i, (src, dest, mode) in enumerate(FILES):
    body = open(os.path.join(here, src)).read()
    delim = f"SPEOF_{i}"
    assert delim not in body
    fn = "keep" if src in EDITABLE else "put"
    parts.append(f"{fn} \"{dest}\" {mode} <<'{delim}'\n{body}{'' if body.endswith(chr(10)) else chr(10)}{delim}\n")
for i, src in enumerate(AGENTS):
    body = open(os.path.join(here, src)).read(); delim = f"SPAGENT_{i}"; name = os.path.basename(src)
    parts.append(f"if [ -e \"$AG/{name}\" ]; then say \"agent {name} already exists: left as is\"; else put \"$AG/{name}\" 644 <<'{delim}'\n{body}{delim}\nfi\n")
block = open(os.path.join(here, "claude-md-block.md")).read()
assert "SPBLOCK" not in block
parts.append(r'''
# CLAUDE.md block: replace between the markers, or append if absent. Everything else stays.
BLOCKFILE="$(mktemp)"
cat > "$BLOCKFILE" <<'SPBLOCK'
''' + block + r'''SPBLOCK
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
''')
open(os.path.join(here, "install.sh"), "w").write("".join(parts))
print("built", os.path.getsize(os.path.join(here, "install.sh")), "bytes")
