---
id: 03-01
title: AgentctlConfig and config.yaml
goal: G5
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D14, D15, D32]
read: [tool/agentctl/lib/src/workspace.dart, tool/agentctl/pubspec.yaml]
stubs: |
  // tool/agentctl/lib/src/config.dart
  enum BoardStatus { backlog, draft, ready, inProgress, inReview, done }
  class BoardConfig {
    const BoardConfig({required this.owner, required this.number, required this.fields, required this.statuses});
    final String owner;
    final int number;
    final Map<String, String> fields;             // status, priority, size, estimate, start, target → field name
    final Map<BoardStatus, String> statuses;       // → option name
  }
  class AgentctlConfig {
    const AgentctlConfig({required this.board, required this.stepsPerDay});
    final BoardConfig board;
    final int stepsPerDay;
    static AgentctlConfig? load(Workspace ws);     // null when tool/agentctl/config.yaml is absent
  }
tests:
  - file: tool/agentctl/test/config_test.dart
    cases:
      - "loads the Smriti board and steps_per_day from config.yaml"
      - "returns null when config.yaml is missing"
      - "fails naming a missing key"
      - "maps in_progress and in_review to their option names"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): board and estimate config"
---
# 03-01 · `AgentctlConfig`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G5 · chain 03 is a [[specs/orchestrator_v3/notes/human_chain|human chain]]; shape in [[specs/orchestrator_v3/notes/agentctl_config|AgentctlConfig]].

## Goal

Board coordinates and the steps-per-day pace live in one committed file that every lifecycle command reads.

## Do

- Bump `tool/agentctl/pubspec.yaml` `version:` → 0.7.0 (first step of chain 03).
- `tool/agentctl/config.yaml` with the real values from the [[specs/orchestrator_v3/notes/agentctl_config|AgentctlConfig]] note (owner `Shakleen`, number 8, the six status names, `steps_per_day: 10`).
- `lib/src/config.dart`: `load` reads `tool/agentctl/config.yaml` with `loadYaml`; any missing key → `GateError('tool/agentctl/config.yaml: missing <dotted.key>')`; `statuses` keys `backlog|draft|ready|in_progress|in_review|done` map to `BoardStatus`.
- Export from `lib/agentctl.dart` only if another library needs it (tests import `package:agentctl/src/config.dart`).

## Don't

- Don't put the project's node id in the config — it's looked up at runtime.
