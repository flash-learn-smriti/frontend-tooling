---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: entity
---
# TrailerCommit

One commit of the run, as `parseLog` reads it from `git log`: its sha, subject and `Agent-*` trailers (`step`, `phase`, …).

Where it lives: `tool/agentctl/lib/src/orchestrator/trailers.dart`, `TrailerCommit` and `parseLog`; the run's list comes from `GitRepository.commitsSince` and sits in the run state as `commits`.

## Facts

- After this feature it has an optional committer `time` (UTC), read from a fourth `%cI` field that only `commitsSince` asks for. Other log readers leave it null.
- `RunUnit.commit` builds one in tests.

## Decisions

D24.
