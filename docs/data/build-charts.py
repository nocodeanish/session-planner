#!/usr/bin/env python3
"""Draws docs/img/*.svg (one light and one dark file per chart) and docs/index.html, the page with hover.
Numbers come from chart-data.json, every colour, corner and gap from design.json.
Standard library only. Run: python3 -I docs/data/build-charts.py [output-folder]"""
import datetime, json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "img")
PAGE = os.path.join(OUT, "index.html") if len(sys.argv) > 1 else os.path.join(HERE, "..", "index.html")
D = json.load(open(os.path.join(HERE, "chart-data.json")))
T = json.load(open(os.path.join(HERE, "design.json")))
BRAND, R, S, MOVE = T["brand"], T["radius"], T["space"], T["motion"]
BODY, HEADING, TITLE, FIGURE = (T["type"][k] for k in ("body", "heading", "title", "figure"))
FONT = "-apple-system,BlinkMacSystemFont,'Segoe UI','Noto Sans',Helvetica,Arial,sans-serif"
W, PAD, BAR = 760, S["l"], S["xl"]
LIVE = {k: f"var(--{k.replace('_', '-')})" for k in T["light"]}  # the page swaps light and dark itself


def esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace('"', "&quot;")


def gradient(name, y2=0):
    return (f'<linearGradient id="{name}" x1="0" y1="0" x2="1" y2="{y2}"><stop offset="0" stop-color="{BRAND["blue"]}"/>'
            f'<stop offset=".5" stop-color="{BRAND["purple"]}"/><stop offset="1" stop-color="{BRAND["pink"]}"/></linearGradient>')


# White 24 by 24 drawings for the coloured tiles.
GLYPH = {
    "bars": '<path d="M5 19V9M12 19V5M19 19v-7" stroke-width="3"/>',
    "line": '<path d="M4 17l5-6 4 3 7-9" stroke-width="2.5"/>',
    "range": '<path d="M4 8h16M4 16h16" stroke-width="2"/><circle cx="9" cy="8" r="2.5" fill="#ffffff"/><circle cx="15" cy="16" r="2.5" fill="#ffffff"/>',
    "split": '<path d="M12 20v-7M12 13L6 5M12 13l6-8" stroke-width="2.5"/>',
    "clock": '<circle cx="12" cy="12" r="8" stroke-width="2.5"/><path d="M12 8v4l3 2" stroke-width="2.5"/>',
    "stay": '<path d="M5 12l5 5 9-10" stroke-width="3"/>',
    "compact": '<path d="M12 3v6M9 6.500l3 3 3-3M12 21v-6M9 17.500l3-3 3 3M5 12h14" stroke-width="2.200"/>',
    "fresh": '<path d="M12 5v14M5 12h14" stroke-width="3"/>',
}


def tile(x, y, size, fill, glyph, r):
    k = size / 40
    return (f'<rect x="{x}" y="{y}" width="{size}" height="{size}" rx="{r}" fill="{fill}"/><g transform="translate({x + 8 * k:g} {y + 8 * k:g}) scale({k:g})" '
            f'fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round">{GLYPH[glyph]}</g>')


# Motion plays once, ends on the full chart, and is off for people who ask for less motion.
EASE, ENTER = MOVE["ease_out"], MOVE["enter_ms"]
CSS = ("@media (prefers-reduced-motion: no-preference){"
       f"@keyframes g{{from{{transform:scaleX(0)}}}}.g{{transform-box:fill-box;transform-origin:left;animation:g {ENTER * 3}ms {EASE} both}}"
       f"@keyframes f{{from{{opacity:0}}}}.f{{animation:f {ENTER}ms {EASE} both}}"
       f"@keyframes w{{from{{clip-path:inset(-8px 100% -8px -8px)}}to{{clip-path:inset(-8px)}}}}.w{{animation:w {ENTER * 5}ms {EASE} both}}}}")


class Chart:
    """A Primer card: thin border, large corners, header, plot, then a muted footer for the caveats."""

    def __init__(self, theme, name, glyph, title, sub):
        self.t, self.name, self.title, self.live = theme, name, title, theme is LIVE
        self.o, self.foot_at, self.h = [], None, 0
        self.id = f"b-{name}"
        self.o.append(tile(PAD, PAD, 40, f"url(#{self.id})", glyph, R["medium"]))
        self.text(PAD + 56, 41, title, TITLE, w=600)
        self.text(PAD + 56, 62, sub, BODY, "soft")

    def col(self, c):
        return self.t.get(c, c)

    def tip(self, tip):
        """Only the page can react to a pointer or the keyboard. GitHub shows the files as plain pictures."""
        return f' class="m" tabindex="0" role="img" aria-label="{esc(tip)}" data-tip="{esc(tip)}"' if self.live and tip else ""

    def text(self, x, y, s, size=BODY, c="ink", a="start", w=400, extra=""):
        self.o.append(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{self.col(c)}" text-anchor="{a}" font-weight="{w}" {extra}>{esc(s)}</text>')

    def halo(self, x, y, s, a="middle"):
        self.text(x, y, s, a=a, w=600, extra=f'stroke="{self.col("surface")}" stroke-width="4" stroke-linejoin="round" paint-order="stroke"')

    def line(self, x1, y1, x2, y2, c="border", w=1, dash="", extra=""):
        d = f' stroke-dasharray="{dash}" stroke-linecap="round"' if dash else ""
        self.o.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{self.col(c)}" stroke-width="{w}"{d} {extra}/>')

    def bar(self, x, y, w, c, delay=0, outline="", tip="", h=BAR):
        o = f'stroke="{self.col(outline)}" stroke-width="1"' if outline else ""
        self.o.append(f'<g class="g" style="animation-delay:{delay}ms"><rect x="{x:.1f}" y="{y}" width="{w:.1f}" height="{h}" rx="{min(R["medium"], w / 2):g}" fill="{self.col(c)}" {o}{self.tip(tip)}/></g>')

    def mark(self, x, y, c, square=False, tip=""):
        s = f'fill="{self.col(c)}" stroke="{self.col("surface")}" stroke-width="2"{self.tip(tip)}'
        self.o.append(f'<rect x="{x - 6:.1f}" y="{y - 6:.1f}" width="12" height="12" rx="{R["small"]}" {s}/>' if square else f'<circle cx="{x:.1f}" cy="{y:.1f}" r="6" {s}/>')

    def path(self, pts, c, dash=""):
        d = f'stroke-dasharray="{dash}"' if dash else ""
        self.o.append(f'<g class="w"><polyline fill="none" stroke="{self.col(c)}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round" {d} points="' + " ".join(f"{x:.1f},{y:.1f}" for x, y in pts) + '"/></g>')

    def foot(self, y, lines):
        self.foot_at, self.h = y, y + S["m"] * 2 + len(lines) * 20 - 4
        for i, s in enumerate(lines):
            self.text(PAD, y + 29 + i * 20, s, BODY, "soft")

    def svg(self):
        t, h, r = self.t, self.h, R["large"]
        css = "" if self.live else f"<style>{CSS}</style>"
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {h}" width="{W}" height="{h}" role="{"group" if self.live else "img"}" aria-label="{esc(self.title)}" font-family="{FONT}">'
                f'{css}<defs>{gradient(self.id, 1)}</defs>'
                f'<rect x=".5" y=".5" width="{W - 1}" height="{h - 1}" rx="{r}" fill="{t["surface"]}"/>'
                f'<path d="M.5 {self.foot_at} H{W - .5} V{h - .5 - r} a{r} {r} 0 0 1 -{r} {r} H{r + .5} a{r} {r} 0 0 1 -{r} -{r} z" fill="{t["footer"]}"/>'
                f'<path d="M0 {self.foot_at} H{W}" stroke="{t["border"]}"/>'
                f'<rect x=".5" y=".5" width="{W - 1}" height="{h - 1}" rx="{r}" fill="none" stroke="{t["border"]}"/>' + "\n".join(self.o) + "</svg>\n")


def before_and_with(t):
    c = Chart(t, "before", "bars", "Tokens re-read per prompt, before and with session-planner", "One repo fell, the other rose. My own Claude Code logs.")
    for i, (key, name) in enumerate((("repo_a", "Repo A: heavy repo, many sub-agents"), ("repo_b", "Repo B: lighter repo, mostly one chat"))):
        d = D["before_and_with"][key]
        p, lo, hi = D["change_percent_low_high"]["Tokens re-read per prompt"][key]
        y = 112 + i * 136
        c.text(PAD, y, name, HEADING, w=600)
        for j, label in enumerate(("Before", "With")):
            v, yy = d["reread_millions"][j], y + S["m"] + j * (BAR + S["s"])
            w, delay = v / 9 * 400, i * ENTER + j * ENTER // 2
            c.text(PAD, yy + 21, label, BODY, "soft")
            c.bar(88, yy, w, key + ("_before" if j == 0 else ""), delay, key, f"{name[:6]}, {label.lower()}: {v:.2f} million tokens per prompt, {d['prompts'][j]} prompts")
            c.text(88 + w + S["s"], yy + 23, f"{v:.2f}M", TITLE, w=600, extra=f'class="f" style="animation-delay:{delay + ENTER * 2}ms"')
        c.text(W - PAD, y + 47, f"{p:+d}%", FIGURE, a="end", w=600)
        c.text(W - PAD, y + 72, f"range {lo:+d}% to {hi:+d}%", BODY, "soft", "end")
    c.foot(360, ["This does not prove the skill caused the change. Quality is not measured. Ranges are 95%."])
    return c


def weekly(t):
    c = Chart(t, "weekly", "line", "Week by week, the average hides a climb", "Millions of tokens re-read per prompt, main chat plus sub-agents.")
    X = lambda day: 56 + day / 62 * 672
    start = datetime.date(2026, 10, 19)
    for n, (key, name, ymax) in enumerate((("repo_a", "Repo A", 24), ("repo_b", "Repo B", 6))):
        top, h = 136 + n * 224, 144
        Y = lambda v: top + h - v / ymax * h
        c.text(PAD, top - 24, name, HEADING, w=600)
        for i in range(3):
            c.line(56, Y(ymax * i / 2), W - PAD, Y(ymax * i / 2))
            c.text(48, Y(ymax * i / 2) + 5, f"{ymax * i / 2:g}", BODY, "soft", "end")
        for day, label in ((37, "planner"), (44, "400k cap")):
            c.line(X(day), top - 8, X(day), top + h, "soft", 1, "1 4")
            if n == 0:
                c.text(X(day) + (-4 if day == 37 else 4), top - 12, label, BODY, "soft", "end" if day == 37 else "start")
        rows = D["weekly"][key]
        c.path([(X(r["mean_day"]), Y(r["reread_millions"])) for r in rows], key)
        for r in rows:
            m = datetime.date.fromisoformat(r["monday"])
            c.mark(X(r["mean_day"]), Y(r["reread_millions"]), key, n == 1, f"{name}, week of {m.day} {m:%b}: {r['reread_millions']:.1f} million tokens per prompt, {r['prompts']} prompts")
            if r in (rows[0], rows[-1], max(rows, key=lambda q: q["reread_millions"])):
                c.halo(X(r["mean_day"]) + (12 if r is rows[-1] else -10), Y(r["reread_millions"]) + (5 if r is not rows[0] else -10), f'{r["reread_millions"]:.1f}', "start" if r is rows[-1] else "end")
            c.text(X((m - start).days + 3), top + h + 22, f"{m.day} {m:%b}", BODY, "soft", "middle")
    c.foot(552, ["Each dot sits at the average time of that week's prompts. Dates are Mondays."])
    return c


def six_measures(t):
    c = Chart(t, "six", "range", "Six ways to measure it, with the uncertainty", "Change from before to with the planner. Marker: estimate. Line: 95% range.")
    X = lambda v: 264 + (min(v, 220) + 80) / 300 * 472
    c.mark(30, 102, "repo_a"); c.text(44, 107, "Repo A"); c.mark(116, 102, "repo_b", True); c.text(130, 107, "Repo B")
    for v in (0, 100, 200):
        c.line(X(v), 128, X(v), 496, "soft" if v == 0 else "border", 2 if v == 0 else 1)
        c.text(X(v), 518, f"{v:+d}%" if v else "no change", BODY, "soft", "middle")
    for i, (name, d) in enumerate(D["change_percent_low_high"].items()):
        y = 154 + i * 60
        c.text(248, y + 16, name, a="end")
        for k, key in enumerate(("repo_a", "repo_b")):
            (p, lo, hi), yy = d[key], y + k * 24
            tip = f"{name}, {'Repo A' if k == 0 else 'Repo B'}: {p:+d}%, range {lo:+d}% to {hi:+d}%"
            if p > 220:
                c.line(X(lo), yy, 734, yy, key, 2, extra=c.tip(tip))
                c.o.append(f'<path d="M729 {yy - 5} L735 {yy} L729 {yy + 5}" fill="none" stroke="{c.col(key)}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>')
                c.halo(736, yy - 8, f"{p:+d}%, off the chart", "end")
                continue
            c.line(X(lo), yy, X(hi), yy, key, 2)
            c.mark(X(p), yy, key, k == 1, tip)
            c.halo(X(p), yy - 9, f"{p:+d}%")
    c.foot(540, ["A line that crosses \"no change\" means the data cannot tell. Left is cheaper, right costs more."])
    return c


def stay_or_fresh(t):
    c = Chart(t, "fresh", "line", "Starting fresh did not save money by itself", "Average running list price of the main chat, in US dollars.")
    L, RIGHT, TOP, B = 64, 520, 104, 392
    X, Y = lambda n: L + n / 100 * (RIGHT - L), lambda v: B - v / 10 * (B - TOP)
    for v in (0, 5, 10):
        c.line(L, Y(v), RIGHT, Y(v)); c.text(L - 8, Y(v) + 5, f"${v}", BODY, "soft", "end")
    for n in (0, 50, 100):
        c.text(X(n), B + 22, n, BODY, "soft", "middle")
    c.text((L + RIGHT) / 2, B + 44, "turns after the decision", BODY, "soft", "middle")
    # A different line style for each line, so the colour is never the only sign.
    rows = (("stayed_above_300k", "stay_long", "Stayed above 300k", "1 6"), ("fresh", "fresh", "Fresh chat", ""), ("stayed_140k_to_300k", "stay", "Stayed, 140k to 300k", "8 6"))
    for i, (key, col, name, dash) in enumerate(rows):
        d = D["stay_or_fresh_usd"][key]; v = d["turn_mean_low_high"]
        c.o.append(f'<polygon fill="{c.col(col)}" fill-opacity=".12" points="' + " ".join(f"{X(a[0]):.1f},{Y(a[3]):.1f}" for a in v) + " " + " ".join(f"{X(a[0]):.1f},{Y(a[2]):.1f}" for a in reversed(v)) + '"/>')
        c.path([(X(a[0]), Y(a[1])) for a in v], col, dash)
        if c.live:
            for a in v[::4] + v[-1:]:
                c.mark(X(a[0]), Y(a[1]), col, i == 2, f"{name}, turn {a[0]}: ${a[1]:.2f}, range ${a[2]:.2f} to ${a[3]:.2f}")
        y = 124 + i * 56
        c.line(544, y - 5, 568, y - 5, col, 3, dash and dash.replace("8", "6"))
        c.text(580, y, name, w=600)
        c.text(580, y + 20, f"${v[-1][1]:.2f}, {d['chats']} chats", BODY, "soft")
    c.foot(456, ["Prices are at turn 100. Shaded: 90% range. This shows a link, not a cause."])
    return c


def after_nudge(t):
    d = D["after_first_nudge"]
    c = Chart(t, "nudge", "split", "Staying did not protect the context either", f"What happened in {d['chats']} chats after the first \"this chat is long\" nudge.")
    x, gap = PAD, S["xs"]
    for i, (key, col, lines) in enumerate((("moved_to_new_chat", "fresh", ("Moved to a new chat", "within 2 more prompts")),
                                           ("kept_going_then_auto_compacted", "compact", ("Kept going, then", "auto-compacted")),
                                           ("kept_going_no_compaction", "stay", ("Kept going,", "no compaction")), ("ended", "other", ()))):
        w = d[key] / d["chats"] * (W - 2 * PAD - 3 * gap)
        c.bar(x, 96, w, col, i * 150, tip=f"{d[key]} of {d['chats']} chats: {' '.join(lines) or 'ended'}", h=56)
        if lines:
            c.text(x + S["m"], 132, d[key], TITLE, "#ffffff", w=600, extra='pointer-events="none"')
            c.text(x, 178, lines[0], w=600); c.text(x, 198, lines[1], BODY, "soft")
        x += w + gap
    c.text(W - PAD, 178, "2 ended", BODY, "soft", "end")
    c.foot(224, [f"Auto-compaction came at the median {d['median_prompts_to_compaction']} prompts after the nudge."])
    return c


def break_cost(t):
    d = D["next_turn_300k_chat_usd"]
    c = Chart(t, "break", "clock", "A break of over an hour makes the next turn expensive", "Context cost of one turn in a 300k-token chat on Opus 5.5, at list price.")
    for i, (key, label, col) in enumerate((("cache_warm", "Cache warm", "repo_a_before"), ("cache_expired", "Cache expired", "repo_a"))):
        y, w = 96 + i * (BAR + S["s"]), max(12, d[key] / 2.4 * 500)
        c.text(PAD, y + 21, label, BODY, "soft")
        c.bar(128, y, w, col, i * ENTER, "repo_a", f"{label}: ${d[key]:.2f} for the next turn")
        c.text(128 + w + S["s"], y + 23, f"${d[key]:.2f}", TITLE, w=600)
    c.foot(192, ["From the price list: 300k tokens at $0.20 per million to re-read, $8 to write for one hour."])
    return c


CHOICES = (("stay", "Stay", "same work, details still needed"), ("compact", "Compact", "long chat, keep the key points"), ("fresh", "Start fresh", "new stage, with a hand-off file"))


def put(x, y, s, size, w=400, fill="#ffffff"):
    return f'<text x="{x:g}" y="{y:g}" font-size="{size}" fill="{fill}" font-weight="{w}">{esc(s)}</text>'


def banner(h, r, body):
    """Gradient picture with its own background, so one file works on light and dark pages."""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 {h}" width="1280" height="{h}" role="img" font-family="{FONT}">'
            "<title>session-planner: stay, compact or start fresh</title>"
            f"<style>@media (prefers-reduced-motion: no-preference){{@keyframes p{{from{{opacity:0;transform:translateY(16px)}}}}.p{{animation:p {ENTER * 2}ms {EASE} both}}}}</style>"
            f'<defs>{gradient("brand", 1)}</defs><rect width="1280" height="{h}" rx="{r}" fill="url(#brand)"/>{body}</svg>\n')


def cards(y, h, size, note):
    out = ""
    for i, (key, label, text) in enumerate(CHOICES):
        x, icon = 64 + i * 392, 64
        ty = y + (h - icon) / 2
        out += (f'<g class="p" style="animation-delay:{150 + i * 150}ms"><rect x="{x}" y="{y}" width="368" height="{h}" rx="18" fill="#ffffff"/>'
                + tile(x + 24, ty, icon, T["light"][key], key, 12)
                + (put(x + 108, y + h / 2 - 4, label, size, 600, BRAND["ink"]) + put(x + 108, y + h / 2 + 26, text, 17, 400, T["light"]["soft"]) if note
                   else put(x + 108, y + h / 2 + size * .35, label, size, 600, BRAND["ink"])) + "</g>")
    return out


def hero():  # big text: a phone shrinks the picture to about a quarter
    return banner(408, 18, put(64, 128, "session-planner", 96, 600) + put(64, 200, "A stage ends in Claude Code. What now?", 46) + cards(248, 112, 46, False))


def social_preview():
    """1280 by 640 image for link previews. Exported to PNG by hand with a browser."""
    d = [D["change_percent_low_high"]["Tokens re-read per prompt"][r][0] for r in ("repo_a", "repo_b")]
    return banner(640, 0, put(64, 160, "session-planner", 92, 600) + put(64, 232, "A stage ends in Claude Code. What now?", 44) + cards(288, 136, 40, True)
                  + put(64, 504, "Then a hand-off file that a script checks.", 38, 600)
                  + put(64, 560, f"My own logs, tokens re-read per prompt: {d[0]:+d}% in one repo, {d[1]:+d}% in the other.", 28))


CHARTS = (before_and_with, weekly, six_measures, stay_or_fresh, after_nudge, break_cost)


def page():
    css = {m: "".join(f"--{k.replace('_', '-')}:{v};" for k, v in T[m].items()) for m in ("light", "dark")}
    html = open(os.path.join(HERE, "page.html")).read()
    choices = "".join(f'<a class="card" href="https://github.com/nocodeanish/session-planner#how-it-decides"><svg width="40" height="40" aria-hidden="true">{tile(0, 0, 40, LIVE[k], k, R["medium"])}</svg>'
                      f"<span><b>{esc(label)}</b><small>{esc(note)}</small></span></a>" for k, label, note in CHOICES)
    values = {"LIGHT": css["light"], "DARK": css["dark"], "MOTION": CSS, "CHOICES": choices, "CHARTS": "".join(f"<figure>{f(LIVE).svg()}</figure>" for f in CHARTS),
              "BLUE": BRAND["blue"], "PURPLE": BRAND["purple"], "PINK": BRAND["pink"], "HOVER": f"{MOVE['hover_ms']}ms ease", "FONT": FONT,
              "RADIUS": f"{R['large']}px", "CORNER": f"{R['medium']}px"}
    for k, v in values.items():
        html = html.replace("{{" + k + "}}", v)
    return html


def save(path, text):
    with open(path, "w") as f:
        f.write(text)


os.makedirs(OUT, exist_ok=True)
save(os.path.join(OUT, "social-preview.svg"), social_preview())
save(os.path.join(OUT, "hero.svg"), hero())
for fn in CHARTS:
    for mode in ("light", "dark"):
        save(os.path.join(OUT, f"{fn.__name__.replace('_', '-')}-{mode}.svg"), fn(T[mode]).svg())
save(PAGE, page())
