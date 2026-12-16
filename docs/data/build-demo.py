#!/usr/bin/env python3
"""Builds docs/img/demo.gif and demo-still.png. Runs the real scripts in a temp folder and draws what
they print. Typing speed and pauses are made up; the output is not.
Needs Pillow and a monospace font. Run: python3 docs/data/build-demo.py [font-file]"""
import json, os, shutil, subprocess, sys, tempfile
from PIL import Image, ImageColor, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
FONT = ImageFont.truetype(sys.argv[1] if len(sys.argv) > 1 else "/System/Library/Fonts/Menlo.ttc", 19)
W, H, PAD, STEP, ROWS, TOP = 960, 608, 32, 27, 18, 72  # gaps in multiples of 8
D = json.load(open(os.path.join(ROOT, "docs", "data", "design.json")))
BG, INK, RED, GREEN, BLUE, PINK, YELLOW = (D["terminal"][k] for k in ("surface", "ink", "fail", "pass", "note", "prompt", "argument"))
BAR = [ImageColor.getrgb(D["brand"][k]) for k in ("blue", "purple", "pink")]  # the same gradient as the banner and the charts
DOTS = ("#ff5f57", "#febc2e", "#28c840")
STEPS = [
    ("# 1. Note a decision the moment it is made", None),
    ('notes.sh decision "Search titles only" "descriptions gave wrong hits"', ["notes.sh", "decision", "Search titles only", "descriptions gave wrong hits"]),
    ("# 2. A quick hand-off does not pass", None),
    ("handoff-check.sh handoff-thin.md", ["handoff-check.sh", "handoff-thin.md"]),
    ("clear", None),
    ("# 3. A full one does", None),
    ("handoff-check.sh handoff-full.md", ["handoff-check.sh", "handoff-full.md"]),
]


def run(cmd, cwd):
    p = subprocess.run(["bash", os.path.join(ROOT, "scripts", cmd[0])] + cmd[1:], cwd=cwd, capture_output=True, text=True)
    return (p.stdout + p.stderr).replace(os.path.realpath(cwd) + "/", "").replace(cwd + "/", "").rstrip().splitlines()


def mix(a, b, part):
    return tuple(round(x + (y - x) * part) for x, y in zip(a, b))


def bar(i):
    """Step i of 96 in the title bar, with purple in the middle."""
    return mix(BAR[0], BAR[1], i / 48) if i < 48 else mix(BAR[1], BAR[2], (i - 48) / 47)


def palette():
    """One fixed palette for every frame, so the text colours stay bright: the title bar, then each colour fading into the background."""
    rgb = [bar(i) for i in range(96)]
    for c in (INK, RED, GREEN, BLUE, PINK, YELLOW) + DOTS:
        rgb += [mix(ImageColor.getrgb(BG), ImageColor.getrgb(c), i / 9) for i in range(10)]
    im = Image.new("P", (1, 1))
    im.putpalette([v for c in rgb + [(0, 0, 0)] * (256 - len(rgb)) for v in c])
    return im


def pieces(text, colour):
    """Colours a command line: prompt, script name, then the rest."""
    if not text.startswith("$ "):
        return [(text, colour)]
    name, space, rest = text[2:].partition(" ")
    return [("$ ", PINK), (name, GREEN), (space + rest, YELLOW)]


def frame(lines, cursor=False):
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    for x in range(W):
        d.line((x, 0, x, 40), fill=bar(x * 96 // W))
    for i, dot in enumerate(DOTS):
        d.ellipse((PAD + i * 24, 13, PAD + 14 + i * 24, 27), fill=dot)
    for i, (text, colour) in enumerate(lines[-ROWS:]):
        x = PAD
        for part, fill in pieces(text, colour):
            d.text((x, TOP + i * STEP), part, font=FONT, fill=fill)
            x += d.textlength(part, font=FONT)
        if cursor and i == len(lines[-ROWS:]) - 1:
            x = PAD + d.textlength(text, font=FONT)
            d.rectangle((x + 2, TOP + i * STEP + 1, x + 12, TOP + i * STEP + 22), fill=INK)
    im = im.quantize(palette=PALETTE, dither=Image.Dither.NONE)
    im.paste(CLEAR, mask=CORNERS)
    return im


def colour(line):
    return RED if line.startswith("FAIL") or " headings fail" in line else GREEN if line.endswith("headings pass") else INK


PALETTE = palette()
CLEAR = 255  # see-through palette entry, so the corners show the page behind
CORNERS = Image.new("L", (W, H), 255)
ImageDraw.Draw(CORNERS).rounded_rectangle((0, 0, W - 1, H - 1), D["radius"]["large"] * 5 // 4, fill=0)  # shown at 80%
CORNERS = CORNERS.convert("1")
tmp = tempfile.mkdtemp()
for n in ("handoff-thin.md", "handoff-full.md"):
    shutil.copy(os.path.join(ROOT, "examples", n), tmp)
lines, frames = [], []
for shown, cmd in STEPS:
    if shown == "clear":
        lines = []
        continue
    if cmd is None:
        lines.append((shown, BLUE)); frames.append((frame(lines), 900))
        continue
    for n in range(0, len(shown) + 1, 3):
        frames.append((frame(lines + [("$ " + shown[:n], INK)], True), 50))
    lines.append(("$ " + shown, INK)); frames.append((frame(lines), 350))
    for out in run(cmd, tmp):
        lines.append((out, colour(out))); frames.append((frame(lines), 110))
    still = frame(lines)
    frames.append((still, 3200 if "thin" in shown else 1300))
    if "thin" in shown:
        still.save(os.path.join(ROOT, "docs", "img", "demo-still.png"), optimize=True, transparency=CLEAR)
    lines.append(("", INK))
frames.append((frame(lines), 2500))
frames[0][0].save(os.path.join(ROOT, "docs", "img", "demo.gif"), save_all=True, append_images=[f for f, _ in frames[1:]],
                  duration=[t for _, t in frames], loop=0, optimize=False, transparency=CLEAR, disposal=1)
shutil.rmtree(tmp)
print("frames", len(frames), "seconds", sum(t for _, t in frames) / 1000)
