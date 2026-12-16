# Changelog

## 1.0.0 (2026-12-16)

First public version. I used earlier versions in private from 25 November. Their token counts led to these changes:

- Three choices at a stage end: stay, `/compact` with a focus line, or fresh. It was stay or fresh.
- One size nudge at 300k tokens. The one at 150k is gone, because moving at that size did not cost less than staying.
- Advice to write the hand-off before a break of over an hour in a chat above 150k, and one line after such a break.
- The nudge reads the chat size from the chat log, so it no longer goes silent when the status line is stale.
- Running notes keep decisions, standing asks and examples in the user's words. The hand-off copies them in.
- Every sub-agent call names its model.
- A stranger test after the script check.
- The hand-off uses the `write-without-ai-slop` skill when it is installed. It is not required.
- The rework question is asked at the start of the next stage, when the answer is known.

Known gaps are in the [limits](README.md#limits) and the open issues.
