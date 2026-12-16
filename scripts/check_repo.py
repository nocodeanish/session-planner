#!/usr/bin/env python3
"""Checks that this repo agrees with itself: versions, links, images, counts and built files.
Standard library only. Run from anywhere: python3 -I scripts/check_repo.py"""
import filecmp, glob, json, os, re, shutil, subprocess, sys, tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
bad = []


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def need(ok, message):
    if not ok:
        bad.append(message)


files = [os.path.relpath(p, ROOT) for p in glob.glob(os.path.join(ROOT, "**", "*"), recursive=True) if os.path.isfile(p)]
files += [os.path.relpath(p, ROOT) for d in (".github", ".claude-plugin") for p in glob.glob(os.path.join(ROOT, d, "**", "*"), recursive=True) if os.path.isfile(p)]
skill, readme = read("SKILL.md"), read("README.md")

# Versions
version = re.search(r'^  version: "([\d.]+)"', skill, re.M).group(1)
need(json.loads(read(".claude-plugin/plugin.json"))["version"] == version, "plugin.json and SKILL.md versions differ")
need(re.search(r"^## ([\d.]+)", read("CHANGELOG.md"), re.M).group(1) == version, "newest changelog entry is not the SKILL.md version")

# The skill
need(len(re.search(r"^description: (.+)$", skill, re.M).group(1)) <= 1024, "SKILL.md description is over 1024 characters")
need(skill.count("\n") <= 150, "SKILL.md is over 150 lines")
fields = [l.split("|")[0] for l in read("scripts/handoff-fields.txt").splitlines() if l and not l.startswith("#")]
for name in fields:
    need(name in skill, f"SKILL.md does not name the heading: {name}")
for path in ("README.md", "SKILL.md", "claude-md-block.md"):
    for n in re.findall(r"(\d+) headings", read(path)):
        need(int(n) in (len(fields), 12 if path == "README.md" else len(fields)), f"{path} says {n} headings, the list has {len(fields)}")

# Links and images
for path in [f for f in files if f.endswith(".md")]:
    text = read(path)
    for link in re.findall(r"\]\(([^)\s]+)\)", text) + re.findall(r'(?:src|srcset)="([^"]+)"', text):
        target = link.split("#")[0]
        if target and not re.match(r"[a-z]+:", target):
            need(os.path.exists(os.path.join(ROOT, os.path.dirname(path), target)), f"{path}: broken link {link}")
for tag in re.findall(r"<img[^>]*>", readme):
    need(re.search(r'alt="[^"]{20,}"', tag), "README image without a useful alt text")
for path in files:
    if path.startswith(os.path.join("docs", "img")) and "social-preview" not in path:
        need(path.replace(os.sep, "/") in readme, f"{path} is not used in the README")

# README numbers against the data
data = json.loads(read("docs/data/chart-data.json"))
for repo in ("repo_a", "repo_b"):
    d = data["before_and_with"][repo]
    for k in (0, 1):
        need(f"{d['reread_millions'][k]:.2f}M" in readme, f"README lacks {repo} tokens {d['reread_millions'][k]:.2f}M")
        need(f"${d['list_price_usd'][k]:.2f}" in readme, f"README lacks {repo} price ${d['list_price_usd'][k]:.2f}")
    for name in ("Tokens re-read per prompt", "List price per prompt"):
        need(f"({data['change_percent_low_high'][name][repo][0]:+d}%)" in readme, f"README lacks the {repo} change for: {name}")

# README colours come from the shared design file. GitHub cannot load it there, so they are copied by hand.
design = {c.lower() for c in re.findall(r"#([0-9a-fA-F]{6})", read("docs/data/design.json"))}
badges = re.findall(r"img\.shields\.io/badge/[^)\s]*-([0-9a-fA-F]{6})\)", readme)
flowchart = re.findall(r"(?:fill|stroke|color):#([0-9a-fA-F]{6})", readme)
need(badges and flowchart, "README badges or flowchart have no colours to check")
for c in badges + flowchart:
    need(c.lower() in design, f"README colour #{c} is not in docs/data/design.json")

# Built files are current
tmp = tempfile.mkdtemp()
subprocess.run([sys.executable, "-I", os.path.join(ROOT, "docs/data/build-charts.py"), tmp], check=True)
for name in os.listdir(tmp):
    committed = os.path.join("docs", name) if name == "index.html" else os.path.join("docs", "img", name)
    need(os.path.exists(os.path.join(ROOT, committed)) and filecmp.cmp(os.path.join(tmp, name), os.path.join(ROOT, committed), False), f"{committed} is stale: run build-charts.py")
for name in [f for f in files if not f.startswith("docs")]:
    os.makedirs(os.path.join(tmp, "r", os.path.dirname(name)), exist_ok=True)
    shutil.copy(os.path.join(ROOT, name), os.path.join(tmp, "r", name))
subprocess.run([sys.executable, "-I", os.path.join(tmp, "r", "build-installer.py")], check=True, stdout=subprocess.DEVNULL)
need(filecmp.cmp(os.path.join(tmp, "r", "install.sh"), os.path.join(ROOT, "install.sh"), False), "install.sh is stale: run build-installer.py")
shutil.rmtree(tmp)

# Text rules, and no network calls in any script
for path in [f for f in files if f.endswith((".md", ".py", ".sh", ".yml", ".json", ".txt", ".svg", ".html"))]:
    text = read(path)
    need(chr(0x2014) not in text and chr(0x2013) not in text, f"{path} has a long dash")
    if path.endswith((".py", ".sh")) and not path.endswith("check_repo.py"):
        need(not re.search(r"\b(curl|wget|urllib|requests|socket|http\.client)\b", text), f"{path} may use the network")
        if path.endswith(".py"):
            compile(text, path, "exec")

print("\n".join("FAIL " + b for b in bad) or f"repo check: all good, version {version}")
sys.exit(1 if bad else 0)
