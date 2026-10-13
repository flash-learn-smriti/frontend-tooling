---
id: 04-02
title: "GitHub DTOs"
packages: [tool/agentctl]
tdd: strict
decisions: [D21]
read: []
files:
  - tool/agentctl/lib/src/github/data/models/pull_request_dto.dart
  - tool/agentctl/lib/src/github/data/models/issue_dto.dart
  - tool/agentctl/lib/src/github/data/models/milestone_dto.dart
stubs: |
  // tool/agentctl/lib/src/github/data/models/*.dart — freezed + json_serializable
  @freezed abstract class PullRequestDto with _$PullRequestDto {
    const PullRequestDto._();
    const factory PullRequestDto({required int number, required String url, required String state,
      @Default(false) bool isDraft, @Default('') String baseRefName, @Default('') String headRefName,
      @Default('') String headRefOid, @Default('') String body,
      @Default([]) List<Map<String, Object?>> closingIssuesReferences}) = _PullRequestDto;
    factory PullRequestDto.fromJson(Map<String, Object?> json) => _$PullRequestDtoFromJson(json);
    PullRequest toEntity() => throw UnimplementedError('tdd-stub');
  }
  // IssueDto (number, url, state, title, body, milestone {title, number}?) and
  // MilestoneDto (number, title, description, state, due_on) likewise, each with toEntity().
tests:
  - file: tool/agentctl/test/github/data/models/github_dtos_test.dart
    cases:
      - "a gh pr list row maps to today's PullRequest fields (A3)"
      - "closingIssuesReferences map to the linked issue numbers (A3)"
      - "a REST issue's lower-case state is upper-cased (A3)"
      - "a gh issue row with a milestone maps title, body, milestone title and number"
      - "an issue without a milestone maps to null milestone fields"
      - "a REST milestone maps number, title, description, open and the due date at midnight UTC"
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/github/data/models/github_dtos_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): GitHub DTOs"
---
# 04-02 · GitHub DTOs

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]].

## Goal

gh's JSON is parsed into freezed DTOs whose `toEntity()` gives exactly what `GhCli._pr`, `_issue` and `_milestone` give today ([[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]]).

## Do

- Read `_pr`, `_issue`, `_milestone` and `_dueOn` in `orchestrator/github.dart`: every key they read becomes a DTO field (`@JsonKey(name: …)` for snake_case REST keys such as `due_on`), and `toEntity()` reproduces their mapping, upper-casing included.
- Fixtures in the tests are JSON strings shaped like `gh` output (`jsonDecode`).
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't change `GhCli` yet (05-02).
- Don't write JSON: DTOs only parse (D21).
