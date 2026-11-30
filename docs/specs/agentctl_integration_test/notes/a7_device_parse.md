---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A7
---
# A7 · Cases of a device run are matched by name

Given the stdout of a `-d linux` json run that mixes non-JSON lines (`Building Linux application...`, `✓ Built build/linux/x64/debug/bundle/smriti`) with test events, where `desktop: a fresh install lands on Welcome (A1)` failed an `expect` — an `error` event, then `testDone` with `result: "error"` and `isFailure: false`, as the device reports it ([[specs/agentctl_integration_test/notes/probe_findings|P3]]) — when `TestRun.parse` reads it, then that case is a failure under its planned name, the other reported cases keep their results, and no parse error is raised.

## Decisions

[[specs/agentctl_integration_test/notes/d18_name_matching|D18]]
