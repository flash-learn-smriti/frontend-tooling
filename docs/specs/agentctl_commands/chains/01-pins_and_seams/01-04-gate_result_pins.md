---
id: 01-04
title: "Pin GateResult's JSON"
packages: [tool/agentctl]
tdd: characterize
decisions: [D7, D8]
read: []
files: []
tests:
  - file: tool/agentctl/test/result_test.dart
    cases:
      - "toJson puts gate, ok, summary and report first, then data in insertion order (A6)"
      - "toJson without a report has no report key and never includes details (A6)"
      - "a result built without data or details has empty maps (A6)"
      - "writeReport writes toJson plus details with a two-space indent and returns the relative path (A6)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/result_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): pin GateResult's JSON and report file"
---
# 01-04 · Pin GateResult's JSON

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_result|GateResult]].

## Goal

`GateResult.toJson` and `writeReport` are pinned as literals before the class is freezed (A6).

## Do

- `test/result_test.dart` imports `package:agentctl/src/result.dart`, `MemoryFileStore` and `dart:convert`.
- Order: `GateResult('g', ok: true, summary: 's', data: {'b': 1, 'a': 2}).toJson(report: 'r')` — `jsonEncode` of it equals `'{"gate":"g","ok":true,"summary":"s","report":"r","b":1,"a":2}'`.
- No report: the same result's `toJson()` has keys `['gate', 'ok', 'summary', 'b', 'a']`; a result with `details: {'d': 1}` has no `details` key in `toJson()`.
- Defaults: `GateResult('g', ok: false, summary: 's')` has `data` and `details` equal to `{}`.
- `writeReport('/root', 'topic', 'name', r, files: store)` with `r` carrying `details: {'d': 1}` returns `.agent/runs/topic/name.json`, and the store's `/root/.agent/runs/topic/name.json` text equals `JsonEncoder.withIndent('  ').convert({...r.toJson(), 'details': {'d': 1}})` written out as a string literal in the test.
- Every case passes against today's code; no `lib/` file and no pubspec change.

## Don't

- Don't build an expected value with `toJson()`: write the JSON as literals.
