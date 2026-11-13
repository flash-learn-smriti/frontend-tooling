---
tags:
  - spec-note
topic: orchestrator_v3
kind: component
---
# FakeGitHub

The in-memory `GitHub` used by agentctl tests. Today it lives in `tool/agentctl/test/run_chain_test.dart`; step 02-01 moves it to `tool/agentctl/test/_fake_github.dart` so every test file can import it.

- `prs`: PRs keyed by head branch; `events`: a `List<String>` log (`'createPr <head>'`, `'labels [...]'`, `'ready'`, `'issue <title>'`, …). Tests assert on `events`.
- It `implements` [[specs/orchestrator_v3/notes/git_hub|GitHub]], so **every method added to the interface must be added here in the same step**, recording one `events` entry each (`'<method> <args>'`).
- From 02-01 its PRs carry `base`, `headOid` and `isDraft`, and `findPr` honours `base` when given.
- From 03-02 it also holds `issues` (number → `Issue` with title, body, milestone), `milestones` and `blockedBy` (number → set of numbers).
