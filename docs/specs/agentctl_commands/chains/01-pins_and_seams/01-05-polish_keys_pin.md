---
id: 01-05
title: "Pin polish-verify's key order"
packages: [tool/agentctl]
tdd: characterize
decisions: [D7, D8]
read: []
files: []
tests:
  - file: tool/agentctl/test/polish_test.dart
    cases:
      - "a clean polish-verify's data keys are diagnostics, boundary_violations, then failing_tests (A6)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/polish_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): pin polish-verify's JSON key order"
---
# 01-05 · Pin polish-verify's key order

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_result|GateResult]].

## Goal

The one code path that writes into a `GateResult` today has its key order pinned before 01-06 rewrites it (A6).

## Do

- In `test/polish_test.dart`, group `'polish --then-verify'`, add the case using that group's `setUp` (the `Fixture`, the `RecordingShell` and `ctx`): `final r = await polish(ctx, thenVerify: true);` then `expect(r.gate, 'polish-verify')` and `expect(r.data.keys.toList(), ['diagnostics', 'boundary_violations', 'failing_tests'])`, and `jsonEncode(r.toJson())` has `"failing_tests"` after `"boundary_violations"`.
- It passes against today's code; no `lib/` file and no pubspec change.

## Don't

- Don't edit or reorder the file's existing cases.
