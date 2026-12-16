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
