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
