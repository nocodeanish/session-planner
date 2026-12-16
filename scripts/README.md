# Scripts

| File | What it does |
|---|---|
| `handoff-new.sh` | Writes a hand-off file with 16 headings, the repo state and your running notes |
| `handoff-check.sh` | Names each heading that is missing, unfinished or too short |
| `handoff-fields.txt` | The headings, their minimum lengths and what goes in each. The only place to change them |
| `handoff-facts.sh` | Prints branch, uncommitted files and hand-off candidates. Read-only |
| `notes.sh` | Saves a decision, a standing ask or an example in your words |
| `nudge.py` | The hook that adds one line when a chat is long or resumes after a break |
| `stage-log.sh` | Adds one line per stage to `~/.claude/session-planner/log.tsv` |
| `statusline.py` | Optional status line with model, effort and chat size |
| `test-handoff.sh`, `test-notes-nudge.sh` | Self-tests on made-up data in a temp folder |
| `check_repo.py` | Checks that versions, links, counts and built files in this repo agree |
