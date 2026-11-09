---
id: 02-02
title: Migrate the ten tooling specs
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D4, D5]
read: []
verify:
  - "for t in agentctl_commands agentctl_dep agentctl_filesys agentctl_linked_notes agentctl_repo agentctl_unit_tests app_style_structure break_chain_runner edit_agentctl orchestrator_v3; do dart run tool/agentctl/bin/agentctl.dart migrate-notes $t > /dev/null || exit 1; done"
  - "! grep -l '^| D[0-9]' docs/specs/{agentctl_commands,agentctl_dep,agentctl_filesys,agentctl_linked_notes,agentctl_repo,agentctl_unit_tests,app_style_structure,break_chain_runner,edit_agentctl,orchestrator_v3}/plan.md"
  - "! grep -lE '^\\s*[-*]\\s*(~~)?\\*\\*A[0-9]' docs/specs/{agentctl_commands,agentctl_dep,agentctl_filesys,agentctl_linked_notes,agentctl_repo,agentctl_unit_tests,app_style_structure,break_chain_runner,edit_agentctl,orchestrator_v3}/requirements.md"
  - just docs-check
commit: "docs(specs): migrate notes"
---
# 02-02 · Tooling specs

Part of [[specs/agentctl_finish/plan|plan]] · a [[specs/agentctl_finish/notes/human_chain|human chain]] step · [[specs/agentctl_finish/notes/migrate_notes|migrate-notes]].

## Goal

The finished specs `agentctl_commands`, `agentctl_dep`, `agentctl_filesys`, `agentctl_linked_notes`, `agentctl_repo`, `agentctl_unit_tests`, `app_style_structure`, `break_chain_runner`, `edit_agentctl` and `orchestrator_v3` hold their examples and decisions as notes.

## Do

- Per spec, in that order: `just migrate-notes TOPIC=<t>`; read the changed files' diff.
- Where it exits 1 on `cites A<n>`, delete the foreign `(A<n>)` from the quoted test name in that step file (`agentctl_unit_tests`: 20 sites, `agentctl_commands` `09-06`, `break_chain_runner` `06-03`), then re-run until it exits 0 with nothing changed.
- `just docs-check`, then commit that spec alone: the step's `commit:` subject with ` (<t>)` appended, and the human-chain trailers.

## Don't

- Don't fix the specs' other `plan-check` issues (D13).
- Don't use `FORCE=1`: every one of these PRs is merged.
