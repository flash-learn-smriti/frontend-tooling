---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# FakeGitHub

The in-memory GitHub the tests use (154 constructions in `run_chain_test.dart`): `prs`, `events`, `calls`, `posted`, `issues`, `milestones`, failure injection by method.

Where it lives: `test/_fake_github.dart` today; `tool/agentctl/test/support/fake_github.dart` from 05-05.

## Facts

- Implements `GitHubRepositoryInterface` after the flip (05-05), `extends Fake`, same recording fields ([[specs/agentctl_repo/notes/test_support|test support]]).
- A scripted failure becomes `Left(fromThrown(failure))`, so `orThrow()` at the call site throws today's exception.
- Its milestone, link and label methods never recorded calls or failed; that stays.

## Decisions

D13, D14.
