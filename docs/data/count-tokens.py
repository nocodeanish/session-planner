#!/usr/bin/env python3
"""Counts tokens per prompt in your own Claude Code logs, before and after a date.

Reads the .jsonl log files of one project folder (sub-agents included). Keeps message ids, times and
usage counts in memory. Prints totals only: no prompt text, no file names. Writes nothing and makes
no network calls. Standard library only.

  python3 -I count-tokens.py --before 2026-11-25 --after 2026-12-03 ~/.claude/projects/<folder>

--before: the first period ends here. --after: the second period starts here. Times are UTC.
Give more than one folder to join copies of the same project's logs: each message counts once.
"""
import argparse, bisect, collections, glob, json, os, random

# US dollars per million tokens: input, cache read, output. List prices read on 16 December 2026.
# Cache writes cost 2x input when kept for an hour and 1.25x when kept for five minutes.
PRICES = {"claude-opus-5-5": (4, .2, 20), "claude-sonnet-5-5": (2, .1, 10), "claude-fable-5-2": (8, .2, 40),
          "claude-opus-5": (5, .5, 25), "claude-haiku-5-5": (.1, .01, .5)}
HAIKU_LONG = (.5, .05, 2.5)  # Haiku prompts above 100k tokens
# Messages the app writes by itself. They look like prompts in the log but nobody typed them.
AUTO = ("<command", "<local", "<task-notification", "[Request interrupted", "<system-reminder", "<bash",
        "This session is being continued", "<wake", "<coordinator", "<teammate", "<ci-monitor",
        "<side-sessions", "[SYSTEM NOTIFICATION")


def text_of(content):
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return "\n".join(c.get("text", "") for c in content if isinstance(c, dict) and c.get("type") == "text")
    return ""


def typed(entry):
    """True when a person typed this message."""
    content = entry["message"].get("content")
    if isinstance(content, list) and any(isinstance(c, dict) and c.get("type") == "tool_result" for c in content):
        return False
    if entry.get("isCompactSummary") or entry.get("isMeta"):
        return False
    text = text_of(content).strip()
    return bool(text) and not text.startswith(AUTO) and "<task-notification>" not in text[:400] \
        and "<command-name>" not in text[:400]


def dollars(model, inp, read, write, write_1h, out):
    if model not in PRICES:
        return 0.0
    a, r, b = PRICES[model]
    if model == "claude-haiku-5-5" and inp + read + write > 100_000:
        a, r, b = HAIKU_LONG
    return (inp * a + read * r + (write_1h * 2 + (write - write_1h) * 1.25) * a + out * b) / 1e6


def read_logs(folders):
    files = []
    for folder in folders:
        for path in glob.glob(os.path.join(os.path.expanduser(folder), "**", "*.jsonl"), recursive=True):
            sub = "/subagents/" in path
            chat = os.path.basename(path.split("/subagents/")[0] if sub else path[:-6])
            turns, prompts, last = {}, [], ""
            for line in open(path, errors="ignore"):
                try:
                    e = json.loads(line)
                except ValueError:
                    continue
                ts, msg = e.get("timestamp"), e.get("message")
                if not isinstance(ts, str):
                    continue
                last = max(last, ts)
                if not isinstance(msg, dict):
                    continue
                if e.get("type") == "assistant" and msg.get("usage"):
                    key = msg.get("id") or e.get("uuid")
                    first = turns[key][0] if key in turns else ts
                    turns[key] = (first, msg.get("model"), msg["usage"])  # the last line holds the final counts
                elif e.get("type") == "user" and not sub and typed(e):
                    prompts.append((ts, len(text_of(msg.get("content")))))
            files.append((last, chat, sub, turns, prompts))
    files.sort(key=lambda f: f[0])  # a copied chat is newer, so the original keeps the message
    return files


def per_prompt(files):
    """One record per typed prompt: time, chat, tokens re-read and dollars for main chat and sub-agents."""
    seen_turns, seen_prompts, prompts, turns = set(), set(), collections.defaultdict(list), []
    for _, chat, sub, t, p in files:
        for key, (ts, model, u) in t.items():
            if key not in seen_turns:
                seen_turns.add(key)
                turns.append((ts, chat, sub, model, u))
        for item in p:
            if item not in seen_prompts:
                seen_prompts.add(item)
                prompts[chat].append({"ts": item[0], "chat": chat, "main": 0, "sub": 0, "usd": 0.0, "out": 0, "unpriced": collections.Counter()})
    for chat in prompts:
        prompts[chat].sort(key=lambda r: r["ts"])
    for ts, chat, sub, model, u in turns:
        rows = prompts.get(chat)
        i = bisect.bisect_right([r["ts"] for r in rows], ts) - 1 if rows else -1
        if i < 0:
            continue  # work before the first typed prompt
        g = lambda k: u.get(k) or 0
        read, write = g("cache_read_input_tokens"), g("cache_creation_input_tokens")
        write_1h = (u.get("cache_creation") or {}).get("ephemeral_1h_input_tokens") or 0
        rows[i]["sub" if sub else "main"] += read
        rows[i]["usd"] += dollars(model, g("input_tokens"), read, write, write_1h, g("output_tokens"))
        rows[i]["out"] += g("output_tokens")
        if model not in PRICES and g("input_tokens") + read + write + g("output_tokens"):
            rows[i]["unpriced"][model] += 1
    return [r for rows in prompts.values() for r in rows]


def change(a, b, value, base, rounds, seed=1):
    """Change from period a to b in percent, with a 95% range from redrawing whole chats."""
    def chats(rows):
        c = collections.defaultdict(lambda: [0.0, 0.0])
        for r in rows:
            c[r["chat"]][0] += value(r)
            c[r["chat"]][1] += base(r)
        return list(c.values())
    if not sum(value(r) for r in a) or not sum(base(r) for r in a) or not sum(base(r) for r in b):
        return None
    ratio = lambda c: sum(x for x, _ in c) / max(1e-9, sum(y for _, y in c))
    ca, cb, rng = chats(a), chats(b), random.Random(seed)
    draws = sorted(100 * (ratio(rng.choices(cb, k=len(cb))) / max(1e-9, ratio(rng.choices(ca, k=len(ca)))) - 1)
                   for _ in range(rounds))
    return 100 * (ratio(cb) / ratio(ca) - 1), draws[int(.025 * rounds)], draws[int(.975 * rounds)]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--before", required=True)
    ap.add_argument("--after", required=True)
    ap.add_argument("--until", default="9", help="ignore prompts from this time on")
    ap.add_argument("--rounds", type=int, default=4000)
    ap.add_argument("folders", nargs="+")
    o = ap.parse_args()
    rows = per_prompt(read_logs(o.folders))
    a, b = [r for r in rows if r["ts"] < o.before], [r for r in rows if o.after <= r["ts"] < o.until]
    if not a or not b:
        raise SystemExit(f"Need prompts in both periods. Found {len(a)} before and {len(b)} after.")
    unpriced = sum((r["unpriced"] for r in a + b), collections.Counter())
    for name, x in (("before", a), ("after", b)):
        n = len(x)
        print(f"{name}: {n} prompts in {len({r['chat'] for r in x})} chats | re-read per prompt "
              f"{sum(r['main'] + r['sub'] for r in x) / n / 1e6:.2f}M (main {sum(r['main'] for r in x) / n / 1e6:.2f}M, "
              f"sub-agents {sum(r['sub'] for r in x) / n / 1e6:.2f}M)"
              + ("" if unpriced else f" | list price per prompt ${sum(r['usd'] for r in x) / n:.2f}"))
    for name, v, base in (("re-read tokens per prompt", lambda r: r["main"] + r["sub"], lambda r: 1),
                          ("list price per prompt", lambda r: r["usd"], lambda r: 1),
                          ("list price per 1,000 output tokens", lambda r: r["usd"], lambda r: r["out"] / 1e3)):
        if unpriced and "price" in name:
            continue
        got = change(a, b, v, base, o.rounds)
        if got is None:
            print(f"{name}: not enough data")
            continue
        p, lo, hi = got
        print(f"{name}: {p:+.0f}% (95% range {lo:+.0f}% to {hi:+.0f}%)")
    if unpriced:
        print("No price lines, because these models are not in PRICES at the top of this script: "
              + ", ".join(f"{m} ({n} turns)" for m, n in unpriced.most_common()) + ". Add their prices to get them.")
    if len(a) < 100 or len(b) < 100:
        print("Fewer than 100 prompts in a period: treat the change as noise.")


if __name__ == "__main__":
    main()
