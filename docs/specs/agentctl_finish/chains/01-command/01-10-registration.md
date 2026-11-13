---
id: 01-10
title: Register migrate-notes in the container
packages: [tool/agentctl]
tdd: strict
decisions: [D16]
read: []
files:
  - tool/agentctl/lib/src/plan/presentation/commands/migrate_notes_command.dart
tests:
  - file: tool/agentctl/test/core/cli/command_table_test.dart
    cases:
      - "the container registers exactly the 34 commands of the CLI"
      - "migrate-notes is registered and declares only --force (A8)"
exemplar: tool/agentctl/test/core/cli/command_table_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/core/cli/command_table_test.dart"
forbid: ['\bprint\(', '\bdart:io\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): register migrate-notes"
---
# 01-10 · Registration

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/migrate_notes|migrate-notes]].

## Goal

`agentctl migrate-notes` is a command of the CLI.

## Do

- Annotate `MigrateNotesCommand` with `@Injectable(as: AgentctlCommand)`, as `PlanCheckCommand` is; the orchestrator's `build_runner` regenerates `lib/src/core/di/injection.config.dart`.
- Tests: in `command_table_test.dart`, add `'migrate-notes': _row(flags: {'force'})` to `_rows`; rewrite the existing case that expects 33 registered commands as the first case above, expecting 34; add the second case calling `expectOptions(['migrate-notes'])`.

## Don't

- Red changes no lib file: the test-writer only edits `command_table_test.dart`; green adds the annotation.
- Don't edit `injection.config.dart` by hand.
- Don't change any other row or case of `command_table_test.dart`.
