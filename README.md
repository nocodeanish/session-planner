<h1><img src="docs/img/hero.svg" width="100%" alt="session-planner. A stage ends in Claude Code. What now? Stay, compact or start fresh."></h1>

A skill for Claude Code that answers one question at the end of each stage: stay in this chat, compact it, or start fresh? It then picks the model and effort, and writes a hand-off file that a script checks, so the next chat does not forget what you said.

[![Checks](https://github.com/nocodeanish/session-planner/actions/workflows/check.yml/badge.svg)](https://github.com/nocodeanish/session-planner/actions/workflows/check.yml)
[![Licence: Apache 2.0](https://img.shields.io/badge/licence-Apache%202.0-0969da)](LICENSE)
[![Version 1.0.0](https://img.shields.io/badge/version-1.0.0-8250df)](CHANGELOG.md)

[Try it](#try-it) · [See it work](#see-it-work) · [How it decides](#how-it-decides) · [Results](#results) · [Limits](#limits) · [Measure your own](#measure-your-own) · [FAQ](#faq)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/before-and-with-dark.svg">
    <img src="docs/img/before-and-with-light.svg" width="760" alt="Tokens re-read per prompt, before and with session-planner. Repo A fell 47 percent, from 8.91 to 4.71 million. Repo B rose 35 percent, from 1.65 to 2.22 million. This does not prove the skill caused the change.">
  </picture>
</p>

> [!NOTE]
> Measured on the private version I used before this one. 1.0.0 carries the fixes that came out of it, and has not been measured yet.

## Try it

You need Claude Code, bash and python3.

```bash
git clone https://github.com/nocodeanish/session-planner
cd session-planner
DRY=1 bash install.sh   # prints every action, writes nothing
bash install.sh
```

Then open a new Claude Code session and paste:

```text
Use the session-planner skill. We just finished the plan. Should I stay, compact or start fresh?
```

The installer writes only under `~/.claude`, backs up what it replaces and never edits `settings.json`.

> [!IMPORTANT]
> The installer also adds a block of eight short rules to your global `~/.claude/CLAUDE.md`, which applies to all your projects. To skip that, run `NO_CLAUDE_MD=1 bash install.sh`.

Other ways to install, the optional nudges, and how to uninstall are in [INSTALL.md](INSTALL.md).

## See it work

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/img/demo-still.png">
    <img src="docs/img/demo.gif" width="760" alt="Terminal: a decision is saved with notes.sh. A quick hand-off file then fails the check, with 12 of 16 headings named. A full hand-off passes all 16.">
  </picture>
</p>

The output is what the scripts print. The typing is simulated and the bookshop is invented. Compare the two files: [the thin one](examples/handoff-thin.md) and [the full one](examples/handoff-full.md).

Why a check? By my own count of 11 hand-off prompts I had pasted into new chats in December, the median one carried 7 of the 16 headings. Decisions, reasons and examples were missing most often, so the new chat asked me again or guessed.

## How it decides

```mermaid
%%{init: {"flowchart": {"nodeSpacing": 32, "rankSpacing": 32, "padding": 16, "wrappingWidth": 320}}}%%
flowchart TD
    A(A stage ends, or the chat passes 300k tokens) --> B(Is the next stage different?)
    B -- yes --> F(Start fresh with a hand-off file)
    B -- no --> C("Long break ahead, in a chat above 150k?")
    C -- yes --> F
    C -- no --> D("Large chat, and the next steps need its details?")
    D -- yes --> E("/compact with a focus line")
    D -- no --> S("Stay, and name the next hand-off point")
    classDef ask fill:#8250df,stroke:#8250df,color:#ffffff
    classDef stay fill:#167e53,stroke:#167e53,color:#ffffff
    classDef compact fill:#d43511,stroke:#d43511,color:#ffffff
    classDef fresh fill:#006edb,stroke:#006edb,color:#ffffff
    class A,B,C,D ask
    class S stay
    class E compact
    class F fresh
```

- **Running notes.** It saves decisions, standing asks and examples in your words as you give them. They survive a compact, and the hand-off copies them in.
- **Model and effort.** Your project's rule comes first, then your own global rule, then the model default. It says which one it used.
- **Sub-agents.** Every call names its model. Sonnet is the default. Opus is for judgement, money, security and live data.
- **Hand-off.** 16 headings. A script names each one that is missing, unfinished or too short. Then comes a stranger test: could someone who never saw this chat carry on from the file alone?

> [!TIP]
> It should never skip a review or a test to save tokens.

## Results

These charts are also on [a page where you can point at each mark](https://nocodeanish.github.io/session-planner/).

I counted tokens in my own Claude Code logs, from 19 October to 16 December 2026. Repo A is heavy work with many sub-agents. Repo B is lighter and mostly one chat.

| Measure | Repo A before | Repo A with | Repo B before | Repo B with |
|---|---|---|---|---|
| Tokens re-read per prompt | 8.91M | 4.71M (-47%) | 1.65M | 2.22M (+35%) |
| List price per prompt | $3.12 | $2.09 (-33%) | $0.55 | $0.97 (+76%) |
| Prompts counted | 879 | 734 | 729 | 353 |

The list-price range for Repo A runs from -58% to +15%, so the data cannot rule out no change. In Repo B, more sub-agent use explains a good part of the rise.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/six-measures-dark.svg">
    <img src="docs/img/six-measures-light.svg" width="760" alt="Six measures with 95 percent ranges for both repos. Only list price per 1,000 output tokens fell in both. List price per prompt: Repo A down 33 percent, Repo B up 76 percent.">
  </picture>
</p>

<details>
<summary><b>Week by week: use was climbing before the planner</b></summary>
<br>
<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/weekly-dark.svg">
    <img src="docs/img/weekly-light.svg" width="760" alt="Weekly tokens re-read per prompt. Repo A climbs from 2.2 to 21.5 million before the planner, then falls to 4.3. Repo B moves between 1.0 and 3.6 million with no clear trend.">
  </picture>
</p>

The week of 23 November pulls the "before" average up. In October, Repo A cost less per prompt than it did with the planner. The Repo A logs end on 9 December, so it has no dot for the last week.
</details>

### What the numbers changed

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/stay-or-fresh-dark.svg">
    <img src="docs/img/stay-or-fresh-light.svg" width="760" alt="Running cost over 100 turns: 8.81 dollars when staying above 300k, 8.62 for a fresh chat, 8.06 when staying at 140k to 300k. The ranges overlap.">
  </picture>
</p>

I expected a fresh chat to be cheaper. Over 100 turns it cost about the same as staying. So the nudge at 150k is gone, and the one that is left comes at 300k.

<details>
<summary><b>Two more findings: long chats get compacted, and breaks cost</b></summary>
<br>
<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/after-nudge-dark.svg">
    <img src="docs/img/after-nudge-light.svg" width="760" alt="After the first nudge in 110 chats: 37 moved to a new chat, 29 kept going and were auto-compacted, 42 kept going without compaction, 2 ended.">
  </picture>
</p>

Staying was not safe either. Of the 71 chats that kept going, 29 were auto-compacted later. That is why the running notes start at the first nudge and not at the hand-off.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/img/break-cost-dark.svg">
    <img src="docs/img/break-cost-light.svg" width="760" alt="Context cost of the next turn in a 300k-token chat: 6 cents while the cache is warm, 2 dollars 40 after it expires.">
  </picture>
</p>

After a break of over an hour the cache has expired, and the first turn writes the whole chat again. So the skill says to write the hand-off before a long break and come back to a fresh chat. If you come back to the old chat anyway, it tells you once that the cost is already spent.
</details>

## Limits

- One person, two repos, no control group. The work before and after was not matched.
- A 400k auto-compact cap arrived one day before the measured version. It explains part of the fall in Repo A.
- Quality is not measured. I logged whether a stage needed rework, and by my count 49 of 58 answers were "unknown".
- The check counts headings and length. It cannot tell whether what you wrote is true.
- The 300k, 150k and one-hour steps are starting values from my logs. Change them in `thresholds.json`. If your chats compact before 300k, lower the nudge first, or it will never fire.
- List price is a way to weigh token types. It is not my bill: I pay for a plan.

## Measure your own

The counting script reads your local logs and prints totals. It makes no network calls and prints no prompt text.

```bash
python3 -I docs/data/count-tokens.py --before 2026-11-25 --after 2026-12-03 ~/.claude/projects/<your-project-folder>
```

Use the dates around your own install. If you share the result, good or bad, use the [share your numbers](https://github.com/nocodeanish/session-planner/issues/new?template=share-numbers.yml) form. Two repos from one person is a small sample, and yours would help.

The data, the method, the chart code and the design system are in [docs/data](docs/data/README.md).

## FAQ

**Will it save me tokens?** Maybe. One of my repos fell and the other rose. The reason I keep it is the hand-off: the next chat starts with my decisions in it.

**Does anything leave my computer?** The scripts make no network calls. Notes and hand-offs are files in your project, in `.claude/handoffs/`, kept out of git by default. They quote you, so do not put secrets in them.

**Does it work outside Claude Code?** The text of the skill does. Paste `SKILL.md` into a chat or project, keep the notes as a list, and use the headings in [handoff-fields.txt](scripts/handoff-fields.txt). The nudges and the status line need Claude Code. I have not tested other agents.

**Can I change the headings?** Yes. Edit `scripts/handoff-fields.txt`. The template and the check both read it.

**Why not just use /compact?** Sometimes it is the right choice, and the skill will say so. A compact decides what to keep for you. The notes keep your own words next to it.

## Help out

[CONTRIBUTING.md](CONTRIBUTING.md) has first tasks. The most useful thing you can send is a hand-off the check passes but should not, with private details changed.

If the skill helps you, a star makes it easier for others to find.

## Licence

Apache 2.0, see [LICENSE](LICENSE). Made by Anish Gandhi. Changes are in the [changelog](CHANGELOG.md), sources in [docs/sources.md](docs/sources.md).
