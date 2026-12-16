# Data behind the charts

| File | What it does |
|---|---|
| `count-tokens.py` | Counts tokens and list price per prompt in your own logs, before and after a date |
| `chart-data.json` | The totals the charts use. No prompt text, no project names |
| `design.json` | Colours and text sizes for the banner, charts, flowchart and GIF |
| `build-charts.py` | Draws the SVG files in `docs/img`, light and dark, and `docs/index.html` from `page.html` |
| `build-demo.py` | Runs the real scripts and draws the terminal GIF. Needs Pillow |

## Design system

The look is [Primer](https://primer.style), GitHub's own design system, so the pictures match the page around them. `design.json` holds the values, copied from `@primer/primitives` 11.10.1 (MIT). Change one there, then run both build scripts.

| What | Value | Primer token |
|---|---|---|
| Corners | 12 for cards, 6 for bars, tiles and buttons, 3 for square markers | `borderRadius-large`, `-medium`, `-small` |
| Gaps and padding | 4, 8, 16, 24, 32 | `base-size-*` |
| Text in charts | 14, 16, 20, 32 | `text-*-size` |
| Card | 1 pixel border, muted footer for the caveats | `borderColor-default`, `bgColor-muted` |
| Banner and tiles | blue, purple, pink | `bgColor-accent-emphasis`, `-done-`, `-sponsors-` |
| Stay, compact, fresh | pine, coral, blue | `data-*-color-emphasis` |
| Repo A, Repo B | purple, pink. Pale with an outline is "before" | `data-*-color-emphasis`, `-muted` |
| Hover | 100 ms, a 1 or 2 pixel lift and a shadow | `motion-transition-hover`, `shadow-floating-small` |

In a chart, colour is never the only sign. Marks have labels, Repo B has square markers, and each line in a shared plot has its own style.

GitHub shows README images as plain pictures, so nothing in them can react to a pointer. `docs/index.html` is the same charts as a page, with hover, touch and keyboard. The README badges and flowchart cannot read `design.json`, so `scripts/check_repo.py` fails if they use a colour that is not in it.

## Method

- **Source:** Claude Code log files from one person, with a backup folder joined in. Each message counts once, even when a chat was copied.
- **Prompt:** a message a person typed. Messages the app writes by itself are left out.
- **Sub-agents:** their tokens count towards the prompt that was running.
- **Before:** up to 25 November 2026, 06:13 UTC. **With:** 3 December, 05:58 UTC to 16 December, 06:28 UTC. The days between ran early versions with too few prompts to compare.
- **Gaps:** the Repo A logs end on 9 December, so its "with" period is shorter than Repo B's.
- **Ranges:** whole chats are drawn again at random, 4,000 times in `count-tokens.py`. Ranges move by a few points with another random seed.
- **List price:** from the public price list, read on 16 December 2026. The prices are at the top of `count-tokens.py`. Check them before you use it later.

`count-tokens.py` gives the figures for tokens per prompt, price per prompt and price per 1,000 output tokens. The other three measures, the weekly table and the stay or fresh curves come from a longer private analysis of the same logs. Their totals are in `chart-data.json`, but the script for them is not published, so you cannot rerun those.

## Other checks on the Repo A fall

| Check | List price per prompt |
|---|---|
| As measured | -33% |
| Same mix of talking, reading, editing and delegating in both periods | -27% |
| Medium-effort prompts only | -16% |
| Leaving out any one of the three largest chats before the planner | -21% to -39% |

The five largest chats hold 73% of Repo A's spend before the planner, so a few chats decide the result.

## An earlier version of these numbers was wrong

On 16 December this repo showed -52% for a few hours. The count included copied chats twice and treated automatic messages as prompts. The corrected figure is -47%.
