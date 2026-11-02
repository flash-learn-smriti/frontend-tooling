---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A19
---
# A19 · the role and its prompts

Given the roles map:
- `role('plan-amender')` has model `opus`, effort `medium`, `writes: false`, lessons `planner`, `maxTurns` 40 and the read tools;
- its schema requires `status` (`amended` or `cannot_amend`), `summary`, and `edits`, an array of `{path, content}` objects.

`prompts/plan-amender.md` names the limits (the 40-line cap, the keys it may change, the lists that only gain entries, `cannot_amend`) and never contains the stub marker text. `prompts/arbiter.md` says a `spec_wrong` ruling goes to the plan-amender, and no longer says the run halts for a human to fix the spec.

For a gate dispute:
- `prompts/arbiter.md` has a `## Gate disputes` section: `spec_wrong` only when `passes_at_red:` or `files:` must grow;
- `prompts/fixer.md` names `outside_files`, and a `test_dispute` for a file the **Do** list forces to change;
- `prompts/test-writer.md` disputes `already_passing` cases an earlier step built, rather than rewriting them to fail.

## Decisions

D2, D14, D19.
