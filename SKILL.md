---
name: session-planner
license: Apache-2.0
metadata:
  version: "1.0.0"
description: Use at a stage end (plan, build, review, verify), on a new chat, when asked which model, effort or subagent to use, when a chat is getting long or resumes after a break. Decides stay, compact or fresh, picks model and effort, names each subagent's model, keeps running notes, writes the hand-off.
---

# Session planner

Fewer tokens, same quality. If a saving risks quality, say so and choose quality. Never drop a review, diff check or test run to save tokens.
Marks: P = judgement, R = rule (every time), S = a script does it, use its result.
If the repo has `.claude/session-planner.md` (hand-off file, effort rule, known traps), read it. It wins over this file.

## Live facts (S)
!`bash "${CLAUDE_SKILL_DIR}/scripts/handoff-facts.sh"`
If empty or "unavailable", say so. Do not guess.

## Steps
1. **Stage (R).** Plan, build, review, verify, research, admin or other. One line. At the start of a new stage, ask one line: did the last stage need rework? Log the answer with `bash "${CLAUDE_SKILL_DIR}/scripts/stage-log.sh" rework <yes|no>`.
2. **Running notes (R).** From the first nudge, or the first decision if earlier, note each decision, standing ask and example the moment the user gives it, in the user's words: `bash "${CLAUDE_SKILL_DIR}/scripts/notes.sh" <decision|ask|example> "<words>" "<why>"`. The hand-off copies them. Notes protect the user's words whether the chat stays, compacts or moves. No secrets or personal data.
3. **Stay, compact or fresh (P).** Offer one, with the reason:
   - **Fresh** when the stage changes, or before a break of over an hour in a chat above about 150k tokens: the cache expires in the break, so the first turn after it writes the whole chat again. Write the hand-off before the break. After the break that cost is already spent, so choose by the stage.
   - **Compact** mid-stage when the chat is large and the next steps still need its details: `/compact` plus a focus line naming the decisions, standing asks, open checks and files to keep.
   - **Stay** mid-stage otherwise. Name the next natural hand-off point.
   The biggest risk of fresh: it forgets what the user told this chat. The notes and the hand-off check exist for that. A saving is an estimate, not a fact. If staying or compacting, give steps 1 to 5 only. After a compact, search this session's transcript for the user's words before asking them to paste.
4. **Model and effort (R order, P choice).** Authority: the project's own rule (memory or instructions, such as CLAUDE.md), then the user's global rule, then the model default. Say which one set the value, and say so when the running model or effort differs from it. Print `/effort <level>` then `s` (this session only). One hard turn: `ultrathink`. Never change effort mid-chat; switching model re-reads the context once, so switch at a fresh chat. Raise effort before moving to a bigger model.

   | Work | Model | Effort |
   |---|---|---|
   | Plan, review, verify, weigh findings | Opus | model default (medium on Opus 5.5); high only if it touches money, security or live data |
   | Bug with unknown cause | Opus | medium, `ultrathink` on the hard turn |
   | Build lanes | Sonnet, Opus checks the join | medium |
   | Mockup, admin, tests, exploring | Sonnet | medium |
   | Lookups, reformatting | Haiku | low |
5. **Subagent (P, with R inside).** Say use or not, why, and one alternative.
   - Use: much reading returns a small answer (review, verify, map): `Explore` or `reviewer`. Lanes on separate files, in parallel: `build-lane`, one writer per file. Output that would bloat this chat.
   - Skip: the next step needs the details here, or it is a one-file read or small edit. Use a targeted Read or grep.
   - **Model on every call (R).** Pass the model in each subagent call: the call's model wins over the agent file, and an unnamed one can inherit this chat's. Sonnet by default. Opus only for judgement, money, security or live data. Haiku for lookups. Say which and why in the brief.
   - A lane brief (R) names its model, the files it owns, what done looks like, how to trim command output, the report size and the turn budget. Split a lane that would pass about 80 turns before launch: a resumed lane keeps its context.
6. **Carry-forward (R).** Standing asks in the user's words, from the notes, this chat, memory feedback files and the hand-off file, each with where it lives or "not saved yet". A newer ask replaces an older one on the same question; say "replaces". Lasting preferences: propose a memory note, never write one unasked.
7. **Scope (R).** Count what the task covers against what is ready. State the real size.
8. **Open checks (R).** What is unverified, promised, or waiting for the user, and where its full text lives.
9. **Log (S).** `bash "${CLAUDE_SKILL_DIR}/scripts/stage-log.sh" ${CLAUDE_SESSION_ID} <stage> <issue or -> unknown` (step 1 of the next stage fills rework).
10. **Hand-off file (S, then P).** Leave plan mode first: in plan mode the file cannot be written. Run `bash "${CLAUDE_SKILL_DIR}/scripts/handoff-new.sh"`. It writes a file with 16 headings, each with its instruction and minimum from `scripts/handoff-fields.txt`, fills Repo state, file and effort candidates, and copies the running notes under Decisions so far, Standing asks and Examples the user gave. Every other heading says TODO. The headings: Stage; Model and effort; Read first; Task and real size; Why it matters; Decisions so far; Examples the user gave; Standing asks; Open checks; Repo state; Work in flight elsewhere; Rule conflicts; Known traps; Done looks like; Constraints; Subagent plan. Fill each from this chat, the notes, the transcript and the files. No line limit: a heading is done when its instruction is met. Tag every status [read], [executed] or [verified by a fresh checker]. A draft is a proposal until checked. If the `write-without-ai-slop` skill is installed, use it on the text you wrote, before step 11. Never let it change the user's quoted words, the headings, the status tags, or facts such as paths and numbers. If it is not installed, go on without it and do not ask the user to install it.
11. **Check (S).** Run `bash "${CLAUDE_SKILL_DIR}/scripts/handoff-check.sh" <file>` until it exits 0. It names each heading that is missing, still TODO, or too short.
12. **Stranger test (P).** The script counts length, not sufficiency. Read the file as someone who never saw this chat: could they do the next stage from it and its named files without asking? Where subagents exist, give only the file to one (Sonnet) and ask what it would need to ask. Fix each gap, rerun step 11. Do not call the hand-off ready before both pass. Then run `bash "${CLAUDE_SKILL_DIR}/scripts/notes.sh" archive`, so old notes do not enter the next hand-off.
13. **Paste-in (R).** Short: the path of the hand-off file, the standing asks in the user's words, and the line "read the file first; reply with standing asks and open checks before acting". Do not copy the file into the paste-in.

## Where this runs
- With a shell (Claude Code and similar): use the scripts as written. Status line and nudges need Claude Code; the nudge reads the chat size from the chat log.
- Without a shell (chat, projects, other tools): skip the script steps. Keep the running notes as a short list in the chat or a project file. Write the hand-off by hand with the 16 headings, using each instruction and minimum in `scripts/handoff-fields.txt`, then do the stranger test yourself. Steps 1 to 8 need no tools.

## New chat (R)
First reply: standing asks, open checks, and what each example shows, one line each. It may read the named files meanwhile. It writes nothing until the user says yes. A line the user corrects goes into the notes before work starts.

## Rules (R)
- Search specs, logs, history, git and the transcript before asking the user. Say where you looked.
- If you say a rule blocks something, quote its words and file, or say "not checked".
- Use only real commands and settings. If unsure, say "check /help".

## Final check
(1) Every status tagged? (2) Every standing ask in the paste-in? (3) Effort source named? (4) Every subagent call names its model? (5) Any lane brief missing files, done criteria, output trimming or budget? (6) Stranger test done? (7) Did I skip a step to save tokens that I should not have?
