---
id: 01-03
title: "Pin the gate output"
packages: [tool/agentctl]
tdd: characterize
decisions: [D8]
read: []
files: []
tests:
  - file: tool/agentctl/test/agentctl_gate_output_test.dart
    cases:
      - "a passing gate prints one JSON line with gate, ok and summary first and exits 0 (A4)"
      - "a gate on a topic without a spec writes no report and prints no report key (A4)"
      - "a failing gate prints one JSON line with its report path and exits 1 (A4)"
      - "the report file holds the printed JSON without report, plus details, indented by two spaces (A4)"
      - "plan-check of a missing spec is a JSON error and exits 2 (A3)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): pin the gate output of the CLI"
---
# 01-03 · Pin the gate output

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/cli_contract|CLI contract]].

## Goal

What a gate prints, writes and exits with is pinned through the real binary before `GateCommand` takes it over (A3, A4).

## Do

- `test/agentctl_gate_output_test.dart` uses the same subprocess harness as `test/agentctl_dispatch_test.dart` (01-02): one compile through `Platform.resolvedExecutable` in `setUpAll` (three-minute timeout), a fresh `git init -q` checkout per case in `setUp`, `XDG_STATE_HOME` under the temp directory. Copy the harness; don't import the other test file.
- Passing gate: `motion-check` in an empty checkout exits 0; stdout has exactly one non-empty line; its decoded keys are `['gate', 'ok', 'summary', 'files']` with `gate` `motion-check`, `ok` `true`, `files` `[]`.
- No spec: after that `motion-check`, `<checkout>/.agent` does not exist and the JSON has no `report` key.
- Failing gate: with an empty `docs/specs/demo/` directory, `plan-check demo` exits 1; stdout has one line with keys `['gate', 'ok', 'summary', 'report', 'issues']`, `ok` `false`, `report` `.agent/runs/demo/plan-check.json`.
- Report file: `<checkout>/.agent/runs/demo/plan-check.json` decodes to the printed map without `report`, plus a last key `details` (keys `['gate', 'ok', 'summary', 'issues', 'details']`), and its text equals `JsonEncoder.withIndent('  ').convert(decoded)`.
- `plan-check nosuch` (no `docs/specs/nosuch/`): exit 2; keys `['gate', 'ok', 'error']`; the error's first line `no such spec: docs/specs/nosuch`.

## Don't

- Don't depend on the content of `issues` or `summary` beyond the types; plan-check's wording isn't part of this pin.
- No `lib/` file and no pubspec change.
