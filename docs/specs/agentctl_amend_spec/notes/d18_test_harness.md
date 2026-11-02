---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D18
---
# D18 · test harness

The pure rules are tested over strings and `Step.parse`, with no workspace. The run collaborators are tested on `RunUnit` with the existing mocks. Every unit step carries `forbid_tests` against `Fixture.create(`, `Directory.systemTemp` and `Process.`; only the closing smoke flow uses `chain_run_harness.dart`. *(planner)*
