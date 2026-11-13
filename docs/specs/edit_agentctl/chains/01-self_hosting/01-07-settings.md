---
id: 01-07
title: "agent settings and the run env under the flag"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D8]
read: ["tool/agentctl/lib/src/orchestrator/agent_settings.dart", "tool/agentctl/lib/src/orchestrator/entry.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/agent_settings.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
tests:
  - file: tool/agentctl/test/orchestrator_units_test.dart
    cases:
      - "agentSettings under the flag denies writes to every tool entry but agentctl (A10)"
      - "agentSettings under the flag denies tool/agentctl/analysis_options.yaml, docs, justfile and .git (A10)"
      - "(guard) agentSettings without the flag denies tool whole (A10, A28)"
      - "commonEnv carries AGENT_SELF_HOSTING=1 only under the flag"
passes_at_red: ["(guard) agentSettings without the flag denies tool whole (A10, A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart"]
forbid: []
commit: "feat(agentctl): agent settings open tool/agentctl under self hosting"
---
# 01-07 · agent settings and the run env under the flag

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

Agents of a [[specs/edit_agentctl/notes/self_hosting|self hosting]] run may write `tool/agentctl` and nothing else in `tool/`.

## Do

- `agentSettings(…, {bool selfHosting = false})`: under the flag replace `<wt>/tool` in `denyWrite` and in the `Edit`/`Write` denies by one entry per child of `<wt>/tool` except `agentctl` (read from disk), plus `<wt>/tool/agentctl/analysis_options.yaml`.
- A file created later directly under `tool/` is not denied by settings; `protectedChanges` halts on it — one-line comment.
- `entry.dart`: extract the `common` map into `Map<String, String> commonEnv(…, {required bool selfHosting})` and add `AGENT_SELF_HOSTING=1` under the flag; pass the flag to `writeSettings`.

## Don't

- Don't drop `$wt/**/analysis_options.yaml` from the denies.
