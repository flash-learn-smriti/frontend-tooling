---
id: 02-03
title: Migrate the eight app specs
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D4, D5, D3]
read: []
verify:
  - "for t in custom_keybindings custom_themes export_data general_settings import_data improve_identification settings_shell sync_data; do dart run tool/agentctl/bin/agentctl.dart migrate-notes $t > /dev/null || exit 1; done"
  - "! grep -l '^| D[0-9]' docs/specs/{custom_keybindings,custom_themes,export_data,general_settings,import_data,improve_identification,settings_shell,sync_data}/plan.md"
  - "! grep -lE '^\\s*[-*]\\s*(~~)?\\*\\*A[0-9]' docs/specs/{custom_keybindings,custom_themes,export_data,general_settings,import_data,improve_identification,settings_shell,sync_data}/requirements.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_finish
commit: "docs(specs): migrate notes"
---
# 02-03 · App specs

Part of [[specs/agentctl_finish/plan|plan]] · a [[specs/agentctl_finish/notes/human_chain|human chain]] step · [[specs/agentctl_finish/notes/migrate_notes|migrate-notes]].

## Goal

The finished specs `custom_keybindings`, `custom_themes`, `export_data`, `general_settings`, `import_data`, `improve_identification`, `settings_shell` and `sync_data` hold their examples and decisions as notes.

## Do

- Per spec, in that order: `just migrate-notes TOPIC=<t>`; read the changed files' diff.
- `general_settings` step `01-01` repeats a line of its `reduce_motion_cubit` note: the migration links it; check the step still reads.
- `improve_identification` gains its first `notes/` folder; its void entries migrate verbatim (A2).
- Any other note issue left: fix it by hand in the spec and re-run until it exits 0 with nothing changed.
- `just docs-check`, then commit that spec alone: the step's `commit:` subject with ` (<t>)` appended, and the human-chain trailers.

## Don't

- Don't fix the specs' other `plan-check` issues (D13).
- Don't migrate `orchestrator_v4`: it is an audit folder, not a spec.
