---
id: 04-01
title: "GitHub entities freezed"
packages: [tool/agentctl]
tdd: strict
decisions: [D3, D7, D23]
read: []
files:
  - tool/agentctl/lib/src/github/domain/entities/github_entities.dart
  - tool/agentctl/lib/src/orchestrator/github.dart
stubs: |
  // tool/agentctl/lib/src/github/domain/entities/github_entities.dart — not a tdd-stub:
  // red moves PullRequest, Issue, Milestone and ReviewComment here verbatim from
  // orchestrator/github.dart (plain classes, so the equality cases fail on a wrong value);
  // green makes them freezed with the same constructors, defaults and getters.
tests:
  - file: tool/agentctl/test/github/domain/entities/github_entities_test.dart
    cases:
      - "a merged pull request is merged and not ready"
      - "an open non-draft pull request is ready and a draft one is not"
      - "an issue is open only in state OPEN"
      - "pull requests with equal fields are equal and differ when one field differs (A3)"
      - "issues and milestones with equal fields are equal (A3)"
passes_at_red:
  - "a merged pull request is merged and not ready"
  - "an open non-draft pull request is ready and a draft one is not"
  - "an issue is open only in state OPEN"
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/github/domain/entities/github_entities_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): GitHub entities freezed"
---
# 04-01 · GitHub entities freezed

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]].

## Goal

The GitHub entities are freezed domain entities ([[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]]).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.36.0` → `0.37.0` (first step of this chain).
- Move `PullRequest`, `Issue`, `Milestone` and `ReviewComment` into `lib/src/github/domain/entities/github_entities.dart` as freezed classes with the same constructor shapes, defaults, doc comments and getters (`const X._()` for the getters).
- `orchestrator/github.dart` `export`s them, so no importer changes.
- Green turns the moved classes into freezed ones so the equality cases pass. Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't rename a field or parameter.
- Don't add JSON to the entities (DTOs, 04-02).
