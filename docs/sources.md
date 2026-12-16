# Sources

Read on 16 December 2026. Settings move, so check the current page.

**Official documentation**
- [Sub-agents](https://code.claude.com/docs/en/sub-agents): the model named in the call wins over the agent file. Without either, a sub-agent runs on the main chat's model.
- [Hooks](https://code.claude.com/docs/en/hooks): what a `UserPromptSubmit` hook receives, and that its plain output is added to the chat's context.
- [Plugins reference](https://code.claude.com/docs/en/plugins-reference): a plugin with `SKILL.md` at its root loads as one skill.

**Own measurement**
- Token counts and their limits: [docs/data](data/README.md).
- 11 hand-off prompts from December, checked against the 16 headings: a median of 7.

**Judgement, not measured**
- The minimum lengths in `scripts/handoff-fields.txt`.
- The 80-turn limit for a build lane.
- That the stranger test finds real gaps.
