---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# GitHubRepositoryInterface

Everything agentctl does on GitHub through `gh`, as `Either<Failure, T>`: the `Either` twin of
today's 27-method `GitHub` interface (`lib/src/orchestrator/github.dart`), with the same names
and parameters and each return type `Future<Either<Failure, T>>` (`Unit` for `void`).

Where it lives:
`tool/agentctl/lib/src/github/domain/repositories/git_hub_repository_interface.dart`; entities
`PullRequest`, `Issue`, `Milestone`, `ReviewComment` in
`tool/agentctl/lib/src/github/domain/entities/github_entities.dart`; DTOs in
`tool/agentctl/lib/src/github/data/models/`; `GitHubRepository` and `GitHubIssues` in
`tool/agentctl/lib/src/github/data/repositories/`; `ghCommand` in
`tool/agentctl/lib/src/github/data/datasources/gh_command.dart`.

## Facts

- Entities become freezed with today's constructors (positional `number`, `url`, `state`, named
  defaults) and getters (`merged`, `ready`, `open`); `github.dart` re-exports them.
- DTOs (`PullRequestDto`, `IssueDto`, `MilestoneDto`) are freezed and `json_serializable`, with
  `@JsonKey(name: …)` for gh's camelCase (`baseRefName`, `headRefName`, `headRefOid`,
  `isDraft`, `closingIssuesReferences`) and REST's snake_case (`due_on`), plus `toEntity()`
  that reproduces today's `_pr`, `_issue`, `_milestone` (REST state upper-cased).
- `GitHubIssues(Workspace ws, InfraRetry retry)` holds the issue, milestone, label
  and link half (05-02); `GitHubRepository(Shell shell, String cwd, InfraRetry retry)`,
  `@Injectable(as: GitHubRepositoryInterface)`, holds the PR, comment and review half and
  forwards the rest to its `GitHubIssues` (05-03). A `Workspace` (`ws.shell`, `ws.root`), not a shell
  and a path: the container can't resolve a bare `String`. A `jsonDecode` `FormatException` still
  propagates as today. Together they replace `GhCli`: same arguments
  to `gh`, same idempotency (find before create, comment markers, existing links), same review
  fallback, returning `Left` where `GhCli` threw. Each file stays under 400 lines.
- `InfraRetry.display` is a zone value, so it still applies through the adapters.
- After the flip (05-05), `typedef GitHub = GitHubRepositoryInterface;` in
  `orchestrator/github.dart` (`ponytail:`); `GhCli` is a constructor shim
  (`class GhCli extends GitHubRepository`) until 07-08.
- `FakeGitHub` (`test/support/fake_github.dart`) implements the interface after the flip;
  `github_cli_test.dart` drives the adapter through the test-only `ThrowingGitHub`.
- `ghCommand(Shell shell, String cwd, List<String> args, {String? input, InfraRetry? retry})`
  replaces `runGh`, returning `Future<Either<Failure, String>>`: same `@INPUT` temp file, same
  text `Failure.gate('gh <first 3 args> failed: <output>', transient: transientText(output))`.
- `RedactingGitHub` (`orchestrator/secrets.dart`) becomes a decorator of the new interface.

## Decisions

D3, D7, D8, D9, D10, D21.
