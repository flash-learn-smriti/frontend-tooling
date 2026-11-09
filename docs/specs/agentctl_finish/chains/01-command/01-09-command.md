---
id: 01-09
title: The migrate-notes command
packages: [tool/agentctl]
tdd: strict
decisions: [D12, D16]
read: []
files:
  - tool/agentctl/lib/src/plan/presentation/commands/migrate_notes_command.dart
stubs: |
  // migrate_notes_command.dart — no @Injectable yet: 01-10 registers it.
  class MigrateNotesCommand extends GateCommand {
    MigrateNotesCommand();
    @override String get name => 'migrate-notes';
    @override String get description => 'convert a finished spec into behaviour and decision notes; --force: skip the merged-PR check';
    @override Future<GateResult> gate() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/plan/presentation/commands/migrate_notes_command_test.dart
    cases:
      - "migrate-notes without a topic exits 2 with 'migrate-notes: missing <topic>'"
      - "migrate-notes topic exits 2 with the not-merged refusal when GitHub has no merged PR (A8)"
      - "migrate-notes topic --force exits 2 naming the conflicting note without asking GitHub (A7, A8)"
      - "migrate-notes on a folder without plan.md exits 2 with the not-a-spec error (A9)"
exemplar: tool/agentctl/test/plan/presentation/commands/progress_command_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/presentation/commands/migrate_notes_command_test.dart"
forbid: ['\bprint\(', '\bdart:io\b', '@Injectable']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): migrate-notes command"
---
# 01-09 · The command

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/migrate_notes|migrate-notes]].

## Goal

`MigrateNotesCommand` takes `<topic>` and `--force` and runs `migrateNotes` with the container's GitHub, git and config (A7, A8, A9).

## Do

- The constructor adds `argParser.addFlag('force', negatable: false)`.
- `gate()`: `migrateNotes(workspace, arg(0, 'topic'), gh: GetIt.instance<GitHubRepositoryInterface>(), force: argResults!.flag('force'), planIssues: …)`, where `planIssues` awaits `planCheck(workspace, GetIt.instance<GitRepositoryInterface>(), topic, configFiles: GetIt.instance<ConfigFiles>())` and returns its `data['issues']` as a `List<String>`, as `PlanCheckCommand` builds its call; resolve `GitRepositoryInterface` and `ConfigFiles` inside that closure, never before it (the harness registers neither).
- Tests: `CommandHarness` from `test/support/command_harness.dart`, `harness.dispatch(MigrateNotesCommand(), args)`, with a `FakeGitHub` registered as `GitHubRepositoryInterface` in `setUp` and `GetIt.instance.reset` in `tearDown`; spec files go into `harness.files` under `/w/docs/specs/topic/`. Read the error with `harness.firstErrorLine`. The `--force` case holds an old spec with the bullet `- **A1** — Given x` plus `notes/a1_old.md` declaring `A1`, so it stops at the conflict `docs/specs/topic/notes/a1_old.md: already declares A1`, before `planIssues` is called.

## Don't

- Don't annotate the class `@Injectable` or touch `command_table_test.dart`: 01-10 registers it.
- Don't add it to `_topicCommands` in `lib/agentctl.dart` (D16).
