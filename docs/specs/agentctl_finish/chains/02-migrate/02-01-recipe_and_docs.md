---
id: 02-01
title: The just recipe and the docs name migrate-notes
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.93.1
decisions: [D12, D13, D14]
read: []
verify:
  - "grep -q '^migrate-notes' justfile"
  - "grep -q 'just migrate-notes TOPIC=' AGENTS.md"
  - "grep -q 'migrate-notes' docs/guides/planning.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_finish
commit: "docs: just migrate-notes and the planning guide"
---
# 02-01 · Recipe and docs

Part of [[specs/agentctl_finish/plan|plan]] · a [[specs/agentctl_finish/notes/human_chain|human chain]] step · [[specs/agentctl_finish/notes/migrate_notes|migrate-notes]].

## Goal

`just migrate-notes TOPIC=<t> [FORCE=1]` runs the command, and the guides say when to use it.

## Do

- `justfile`, beside `plan-check`: a `migrate-notes *ARGS` recipe in the same shape (`TOPIC=` and `FORCE=1` parsed from `ARGS`, usage on a missing topic) running `{{AGENTCTL}} migrate-notes "$topic"` plus `--force` under `FORCE=1`, piped through `jq` to print the summary or the error, then each changed path, then each issue, with `set -o pipefail` keeping the exit status.
- Root `AGENTS.md`, the Commands block: `just migrate-notes TOPIC=<topic>` with a one-line comment (finished old-format spec → notes; `FORCE=1` skips the merged-PR check).
- `docs/guides/planning.md#The spec folder`: after the sentence about plans from before these workflows, add one saying a finished spec in format 3 or older is converted by `just migrate-notes`, which refuses an unmerged one and is judged by the note rules only.

## Don't

- Don't run it through `{{TRUSTED}}`: it is not a topic command (D16).
- Don't rewrite the milestone note: its briefs are a record.
