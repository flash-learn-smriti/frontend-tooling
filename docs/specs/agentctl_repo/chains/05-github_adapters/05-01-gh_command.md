---
id: 05-01
title: "ghCommand"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D5, D6, D23]
read: []
files:
  - tool/agentctl/lib/src/github/data/datasources/gh_command.dart
  - tool/agentctl/lib/src/orchestrator/github.dart
stubs: |
  // tool/agentctl/lib/src/github/data/datasources/gh_command.dart
  Future<Either<Failure, String>> ghCommand(Shell shell, String cwd, List<String> args,
      {String? input, InfraRetry? retry}) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/github/data/datasources/gh_command_test.dart
    cases:
      - "ghCommand returns gh's trimmed stdout"
      - "ghCommand replaces @INPUT with a temp file holding the input and deletes it afterwards"
      - "a failure is Failure.gate naming the first three args and the output (A1)"
      - "an outage-looking failure is transient (A1)"
      - "with a retry an outage is retried and then becomes Failure.infra (A2)"
exemplar: tool/agentctl/test/repo_retry_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/github/data/datasources/gh_command_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): ghCommand"
---
# 05-01 · ghCommand

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/test_support|test support]].

## Goal

Running `gh` returns an `Either` with today's texts ([[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]]).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.37.0` → `0.38.0` (first step of this chain).
- Copy `runGh` into `ghCommand`: same `@INPUT` handling, `Left(Failure.gate('gh ${args.take(3).join(' ')} failed: ${r.output}', isTransient: transientText(r.output)))`, retry through `retry.runEither('gh ${args.take(3).join(' ')}', …)`.
- `runGh` in `orchestrator/github.dart` becomes `ghCommand(...).orThrow()` (callers unchanged).
- Tests use `RecordingShell` from `test/support/`.

## Don't

- Don't change `GhCli` or `GhBoard` in this step.
