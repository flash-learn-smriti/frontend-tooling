---
id: 04-02
title: "LedgerRow: agent, gate, halt, review and retry rows"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D13, D22]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/ledger_row.dart
  - tool/agentctl/lib/src/chain/domain/entities/ledger_row_json.dart
stubs: |
  // added cases of LedgerRow (toJson's switch gains their arms; the new arms throw UnimplementedError('tdd-stub'))
  const factory LedgerRow.agent({DateTime? ts, required String launch, required String key, required String role, required int rung, required int attempt, required String model, required String effort, required String session, required String subtype, String? status, @Default(0) int turns, @Default(0) int durationMs, @Default(Usage()) Usage usage, @Default(0) double costUsd, @Default(0) int calls, @Default(0) int firstContext, @Default(0) int peakContext, @Default(<String, int>{}) Map<String, int> tools, @Default(<String>[]) List<String> denials, @Default(false) bool reconciled}) = AgentRow;
  const factory LedgerRow.gate({DateTime? ts, required String gate, @Default('') String key, required bool ok, required int exit, required String summary, required int seconds, int? packagesRun, int? packagesCached}) = GateRow;
  const factory LedgerRow.halt({DateTime? ts, required String where, required String reason, required String step, @Default(false) bool infra}) = HaltRow;
  const factory LedgerRow.ruling({DateTime? ts, required String step, required String verdict}) = RulingRow;
  const factory LedgerRow.verdict({DateTime? ts, required String stage, required String id, required bool refuted, required String source}) = VerdictRow;
  const factory LedgerRow.deferred({DateTime? ts, required String stage, required String id, required String reason}) = DeferredRow;
  const factory LedgerRow.lessonDropped({DateTime? ts, required String reason, required Map<String, Object?> entry}) = LessonDroppedRow;
  const factory LedgerRow.retry({DateTime? ts, required String what, required int attempts, required int seconds}) = RetryRow;
  const factory LedgerRow.reverted({DateTime? ts, required List<String> paths}) = RevertedRow;
  const factory LedgerRow.redacted({DateTime? ts, required String where, required List<String> names}) = RedactedRow;
tests:
  - file: tool/agentctl/test/chain/domain/entities/ledger_row_agents_test.dart
    cases:
      - "a normal agent row writes status even when null, usage, cost_usd as a double and context, omitting empty tools and denials (A6)"
      - "an agent row with tools and denials writes them last, in the given order (A6)"
      - "a reconciled agent row uses the reconcile key order and writes cost_usd as the int 0 (A6)"
      - "gate omits an empty key and absent package counts and writes them when present (A6)"
      - "halt writes infra only when true; ruling, verdict and deferred encode in order (A6)"
      - "lesson_dropped keeps the entry map as given; retry, reverted and redacted encode in order (A6)"
passes_at_red: []
exemplar: tool/agentctl/test/agents/data/models/stream_event_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/ledger_row_agents_test.dart test/chain/domain/entities/ledger_row_lifecycle_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): LedgerRow agent, gate, halt, review and retry cases"
---
# 04-02 · LedgerRow: agent, gate, halt, review and retry rows

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/ledger_row|LedgerRow]] · [[specs/agentctl_filesys/notes/agent_row|AgentRow]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

The remaining ten row shapes are typed and encode byte for byte, the two agent shapes included (A6).

## Do

- `toJson` moves out of the class into `part 'ledger_row_json.dart'` as `extension LedgerRowJson on LedgerRow { Map<String, Object?> toJson() … }` (the class file would pass 400 lines otherwise); `ledger_row.dart` keeps the cases. Add the cases of `stubs:` and their `toJson` arms per the note's table. `AgentRow` normal: `{'kind': 'agent', 'launch', 'key', 'role', 'rung', 'attempt', 'model', 'effort', 'session', 'subtype', 'status': status, 'turns', 'duration_ms', 'usage': usage.toJson(), 'cost_usd': costUsd, 'calls', 'context': {'first': firstContext, 'peak': peakContext}, if (tools.isNotEmpty) 'tools': tools, if (denials.isNotEmpty) 'denials': denials}`; reconciled: `{'kind': 'agent', 'key', 'role', 'rung', 'attempt', 'model', 'effort', 'session', 'launch', 'subtype', 'usage', 'cost_usd': 0, 'calls'}`.
- `GateRow`: `{'kind': 'gate', 'gate', if (key.isNotEmpty) 'key', 'ok', 'exit', 'summary', 'seconds', if (packagesRun != null) 'packages_run', if (packagesCached != null) 'packages_cached'}`; `HaltRow`: `if (infra) 'infra': true`.
- Literals in the tests come from the writer sites: `run_chain.dart` `reconcileLedger` (reconcile shape), the launch loop (normal agent), the gate record, `reportHalt`; `retry.dart`, `repo.dart`, `secrets.dart`. A `double` `costUsd` of `0.012` encodes as `0.012`; the reconciled `0` as `0`.
- Re-run codegen (`agentctl gen tool/agentctl`) and commit the generated part.

## Don't

- Don't cap `denials` at 10 in `toJson`: the writer does (`take(10)`), as today.
- Don't normalise an empty `status` to null or vice versa: `null` is written as `null`.
