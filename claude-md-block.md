<!-- session-planner:start -->
## Session planner
- At the start of a task and when a stage ends, say in one short block: stage, model and effort, and whether to stay, compact or start fresh. Use the `session-planner` skill for the steps and the hand-off.
- At a hand-off, run `~/.claude/skills/session-planner/scripts/handoff-new.sh`, fill every heading of the file it writes, and run `handoff-check.sh` until it passes. Without the skill, write all 16 headings the script lists in `handoff-fields.txt` (same folder); a short list of fields is not a hand-off.
- From the first `[session-planner]` nudge, note each decision, standing ask and example I give, in my words, with `~/.claude/skills/session-planner/scripts/notes.sh`. The hand-off copies them.
- A fresh chat restates the standing asks and open checks, one line each, and waits for my yes.
- Before starting or skipping a subagent, say which and why, with one other option. Reading and review: `Explore` or `reviewer`. Build lanes: `build-lane`. Name the model in every subagent call: Sonnet by default, Opus only for judgement, money, security or live data.
- Effort: the project's rule first, then this file, then the model default.
- When a `[session-planner]` line appears, offer stay, `/compact` with a focus line, or fresh. Never interrupt mid-stage. After the hand-off check passes, do the stranger test.
- Quality first. Never drop a review or test step to save tokens.
<!-- session-planner:end -->
