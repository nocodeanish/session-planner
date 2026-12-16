# Contributing

Bug reports, numbers from your own logs and small fixes are all welcome.

## Good first tasks

- Send a hand-off that the check gets wrong. Use the issue form, and change private details first.
- Run `docs/data/count-tokens.py` on your logs and share the result, whichever way it goes.
- Pick an issue labelled [good first issue](https://github.com/nocodeanish/session-planner/labels/good%20first%20issue).

## Before you open a pull request

```bash
bash scripts/test-handoff.sh
bash scripts/test-notes-nudge.sh
python3 -I scripts/check_repo.py
```

- If you change a file that the installer carries, run `python3 -I build-installer.py` and commit `install.sh` too.
- If you change `docs/data/chart-data.json` or `build-charts.py`, run `python3 -I docs/data/build-charts.py`.
- A new rule in `SKILL.md` needs a reason: a source, a measurement or a case where it would have helped.
- Examples are invented. No real names, clients or private text.
- Add a test for a changed script. Tests use made-up data and a temp folder.

## Written with an AI agent?

That is fine. Say so in the pull request, and say what you ran and read yourself.

Contributors are named in the changelog. Your contribution is under the Apache 2.0 licence.
