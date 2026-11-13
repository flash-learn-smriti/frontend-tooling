---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: tokens
priority: P1
depends_on: []
---
# 16. Lower the context every turn re-sends

Read `README.md` in this folder first, then W52 to W54 in
`docs/workflow/workflow_decisions.md`.

## What

1. A repeatable probe that measures an agent session's starting context, and the
   `system_prompt: replace` decision W53 left open, settled with it.
2. A hook that blocks an agent from re-reading a file its brief already inlines **(P)**.
3. Remove per-attempt noise from briefs.

## Why

- A run's cost is turns × context (W52). Red and green average about 500k tokens per run at a
  30-turn cap: roughly 17k tokens re-sent on every turn.
- W53 measured the floor before the brief at 11.1k tokens with `--strict-mcp-config`. Briefs
  are capped at 15k. So the fixed part is as large as the useful part, on every turn of all
  ~430 launches measured.
- `budgets.system_prompt: replace` exists (`_spec` in `run_chain.dart`,
  `prompts/_base.md`) but W53 says it "stays `append` until a probe chain shows quality
  holds". No probe was run.
- Every prompt tells the agent not to re-open what the brief inlines. Nothing enforces it, and
  a re-read file is paid for again on each later turn.

## How it works

### `agentctl probe-context`

New command (`lib/src/commands/probe_context.dart`), run by a human from a feature worktree:

```
agentctl probe-context <topic> <step id> [--role=implementer] [--model=haiku]
```

For each variant below it launches one real `claude -p` through `ClaudeCli` with the role's
generated settings, the real brief for that step, and `--max-turns 1`, and prints a table of
`firstContext` (already parsed by `StreamParser`), the count of tools, agents and skills in
the `init` event, and whether `CLAUDE.md` content was loaded (the probe prompt asks the agent
to reply with the first heading of its project instructions, or `none`).

| Variant | Flags |
| --- | --- |
| `append` | today's |
| `replace` | `--system-prompt` with `_base.md` + role prompt |
| `replace-nosettings` | `replace`, and `--setting-sources` set to the empty value |

Extend `StreamParser` to keep the `init` event's `agents`, `skills` and `slash_commands`
lists when present.

This command talks to the real API and is never run by a test; its table builder is unit
tested with canned transcripts.

### Settle W53

With the probe's numbers recorded as a finding:

1. Run one small real chain (three or four steps) with `system_prompt: replace` and compare,
   from the ledger, against a similar chain run with `append`: gate failures per step, rungs
   used, disputes, tokens per run.
2. If tokens per run fall and gate failures do not rise, set `system_prompt: replace` in
   `config.yaml` and mark W53 revised. If quality drops, leave `append`, and record why.

The spec's implementer builds the probe and reports the table. **The owner runs step 1 and
decides.** Do not flip the default in the same change.

For `replace-nosettings`: adopt it only if the probe shows `CLAUDE.md` still loads, the hooks
in the `--settings` file still fire, and the first context is lower. If adopted, the generated
settings must carry the deny rules for generated files that `.claude/settings.json` has today
(`Edit(**/*.g.dart)` and the rest).

### Block re-reads of inlined files

- When `climb` and `runFixed` write a brief, also write
  `<state>/briefs/<session>.inlined`: one absolute path per line for every file the brief
  inlines **whole**: the step file, whole-file `read:` entries, linked spec notes, the
  exemplar (spec 11), and for the implementer the step's test files. `stepContext` returns
  this list alongside the text.
- New hook `tool/agentctl/hooks/pre_read.sh`, registered in `agentSettings` as a `PreToolUse`
  hook with matcher `Read`: if `tool_input.file_path` is in `$AGENT_INLINED_FILE` and the call
  has no `offset`/`limit`, exit 2 with: "`<path>` is already in your brief, in full. Use it
  from there." Pass `AGENT_INLINED_FILE` in `_spec`'s env.
- `pre_bash.sh`: for writer roles, block `cat`/`head`/`tail`/`sed -n` whose only file
  argument is in the list, with the same message.
- Never list a file the role may edit: Claude Code requires a `Read` before an `Edit`. The
  implementer's inlined tests are frozen and the step file is protected, so they qualify; the
  test-writer's own test files do not.

### Brief hygiene

- Remove "Rung $rung of 5" from every brief header in `run_chain.dart` (it tells the agent
  nothing it can act on).
- `workSoFar`: when the diff is cut at the cap, list the files cut off by name so the agent
  reads only those.
- `groundRules`: delete the sentences that repeat `prompts/_base.md` once `replace` is the
  default (not before).

## Tests

- `probe_context` table builder: from three canned transcripts, prints the three
  `firstContext` values and init counts.
- `orchestrator_units_test.dart`:
  - `stepContext` returns the inlined list: step file and tests for the implementer; no test
    files for the test-writer;
  - `agentSettings` registers `pre_read.sh` for every role.
- Hook tests (bash driven from Dart, as for the other hooks):
  - a `Read` of a listed path is blocked with the message; with `offset` it is allowed;
  - a `Read` of an unlisted path is allowed; a missing `AGENT_INLINED_FILE` allows everything;
  - `cat <listed path>` is blocked for a writer role.
- `run_chain_test.dart`: the `.inlined` file exists for a launched session and no brief
  contains "of 5".

## Acceptance

- `agentctl probe-context` output for one real step is pasted into the new finding.
- In one real agent run after the change, the ledger's `tools` count for `Read` shows no read
  of the step file or of an inlined test (check the transcript with `grep`).

## Do

- Keep `--strict-mcp-config` and the `tool_leak` halt exactly as they are.
- Make the hook's message name the file, so the agent does not retry with a different path
  spelling.
- Record the probe result as a finding and the outcome of the W53 trial as a decision.

## Don't

- Don't change `budgets.system_prompt` in `config.yaml` in this change.
- Don't block partial reads (`offset`/`limit`) or `Grep`: an agent may need one line.
- Don't block reads for read-only roles through `pre_bash.sh`; their allowlist already limits
  them, and reviewers legitimately open code around a hunk.
- Don't add brief content to compensate for a blocked read; if agents need something that is
  not inlined, that is a plan problem (`read:`).
