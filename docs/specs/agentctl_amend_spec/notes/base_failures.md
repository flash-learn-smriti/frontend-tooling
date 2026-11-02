---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: rule
---
# base failures

How the chain gate tells a failure the chain caused from one it inherited.

## The rule

- Only when the gate's tests fail and the gate has a base runner (`AGENT_CACHE_DIR` set): each failing package's failing test files run again at the chain base, through `BaseTests.runAtBase` (`tool/agentctl/lib/src/gates/domain/base_tests.dart`, implemented by `ArchiveBaseTests` in `tool/agentctl/lib/src/gates/data/archive_base_tests.dart`) in a `git archive` extract at `<AGENT_CACHE_DIR>/base-<chain>`, removed afterwards.
- `predatingFailures` (`tool/agentctl/lib/src/gates/domain/base_failures.dart`) matches a failing test to a failing one at base by name and by its file below the package dir.
- Those move from `failing_packages` to `failing_at_base` in the gate's data; the `test` check judges the rest. A package that doesn't compile now, or whose base run doesn't compile, keeps every failure.

## Decisions

D27.
