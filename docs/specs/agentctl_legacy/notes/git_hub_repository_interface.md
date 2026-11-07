---
tags:
  - spec-note
topic: agentctl_legacy
kind: entity
---
# GitHubRepositoryInterface

The GitHub port every caller names once the `GitHub` typedef is gone.

Where it lives: `tool/agentctl/lib/src/github/domain/repositories/git_hub_repository_interface.dart`.

## Facts

- A file that named `GitHub` imports this file instead of `orchestrator/github.dart`; its entities
  come from `github/domain/entities/github_entities.dart`.
- `test/support/fake_github.dart` already implements it.

## Decisions

D16.
