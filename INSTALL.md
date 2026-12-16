# Install

## With the installer (tested)

Needs bash and python3. Writes only under `~/.claude`.

1. Preview: `DRY=1 bash install.sh`. It prints every action and writes nothing.
2. Install: `bash install.sh`. It backs up the files it replaces to `~/.claude/session-planner/backup-<time>/`, and leaves agents with the same name alone. If you changed `thresholds.json` or `handoff-fields.txt`, yours stay and the new ones are saved next to them as `.new`.
   It adds one marked block of eight rules to `~/.claude/CLAUDE.md`, which applies to all your projects. Skip it with `NO_CLAUDE_MD=1 bash install.sh`.
3. Optional: the installer prints two `settings.json` entries, one for the status line and one for the nudges. It never edits that file. Add them yourself if you want them.
4. Check your chat size limit. The size nudge comes at 300k tokens. If your chats auto-compact earlier, for example in a 200k window, set `nudge_tokens` in `~/.claude/skills/session-planner/thresholds.json` to a lower number such as `[150000]`. An empty list turns it off.
5. Open a new Claude Code session. Run `/reload-skills` if the skill looks old. Claude Code may ask for permission the first time the skill runs each script.

Check it: ask for the session-planner skill. The "Live facts" part should show your branch and uncommitted files.

## As a plugin (not tested yet)

The repo also carries plugin files. The plugin adds the skill, the two sub-agents and the nudge hook, with no change to `settings.json`. It does not add the `CLAUDE.md` block or the status line.

```bash
claude plugin marketplace add nocodeanish/session-planner
claude plugin install session-planner@session-planner
```

Use the plugin or the installer, not both.

## Uninstall

1. Remove the folders `~/.claude/skills/session-planner` and `~/.claude/session-planner`. The second one holds your stage log and the backups, so copy those first if you want them.
2. Remove `~/.claude/agents/build-lane.md` and `~/.claude/agents/reviewer.md`, if they came from here.
3. In `~/.claude/CLAUDE.md`, delete the lines from `<!-- session-planner:start -->` to `<!-- session-planner:end -->`.
4. Remove the two entries from `settings.json`, if you added them.

## What is tested

- The installer, on an empty home folder: dry run, install, and a second run. The automatic checks repeat this on Linux and macOS.
- The scripts, on made-up data. The nudge was also run read-only on 203 real chat logs, and it did what a full count of each log said it should.

Not tested: Windows, the `maxTurns` limit in `build-lane`, and the memory folder path in `handoff-facts.sh`, which prints "unavailable" when the folder is missing.
