---
id: 07-03
title: "GateDisputes settles a dispute of the red or the check gate"
packages: [tool/agentctl]
tdd: strict
decisions: [D19, D21]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/gate_disputes.dart
stubs: |
  // lib/src/chain/presentation/phases/gate_disputes.dart
  @LazySingleton(scope: 'run')
  class GateDisputes with RunAccess {
    GateDisputes({
      required this.ctx,
      required this.store,
      required this.arbiter,
      required this.specDisputes,
      required this.records,
      required this.ledger,
    });
    @override
    final RunContext ctx;
    @override
    final RunStateStore store;
    final Arbiter arbiter;
    final SpecDisputes specDisputes;
    final RunRecords records;
    final Ledger ledger;
    /// Settles the dispute [r] ended with on [phase]'s [gate]: null after an
    /// amendment, so the gate runs again first; else the ruling text the next
    /// climb starts from.
    Future<String?> settle(
      Step s,
      LadderResult r, {
      required String phase,
      required List<String> gate,
    }) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/presentation/phases/gate_disputes_test.dart
    cases:
      - "a dispute is arbitrated for its gate and saved with the gate's name in the step's disputes (A29)"
      - "a dispute past disputes_per_step halts before the arbiter, green's disputes counting too (A29)"
      - "the ruling is recorded in the ledger (A29)"
      - "a spec_wrong ruling goes to SpecDisputes for the phase and settles to null (A30)"
      - "any other ruling settles to its ruling text (A31)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/gate_disputes_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): settle a dispute of the red or the check gate"
---
# 07-03 · GateDisputes

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]] · [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] ·
[[specs/agentctl_amend_spec/notes/ruling_text|ruling text]].

## Goal

A test-writer or a fixer that can't honestly pass its gate gets a ruling instead of a climb to
Opus: the plan is amended, or the agent is told what to do (A29, A30, A31).

## Do

- `lib/src/chain/presentation/phases/gate_disputes.dart`, a new file: `GateDisputes` of the
  stubs, as its note gives it. The dispute is `{'gate': phase, 'claim': …}`, the claim being
  `summary` and `notes` of `r.dispute!.structured` joined by a blank line (or `r.dispute!.text`).
- The count is the step's `records.disputes()` entries plus one. Past `budgets.disputesPerStep`
  it throws `Halt('${s.id} $phase', 'gate dispute $count in one step (`disputes_per_step: <n>`)',
  details: …, step: s.id, overridable: true, deferrable: true)`, as the ladder's two-disputes halt
  was.
- Otherwise `arbiter.arbitrateGate(s, dispute, phase: phase, gate: gate)`, a
  `LedgerRow.ruling`, and `{dispute, ruling}` appended to the step's entries and saved. On
  `spec_wrong`: `await specDisputes.amend(s, dispute, verdict, phase: phase)` and return null.
  Else return `rulingText(entry)`.
- Regenerate and commit the DI config (`bin/gen.dart`). `MockArbiter` is already in
  `test/support/mocks.dart`; `MockGateDisputes` comes with step 07-04, whose tests use it.
- Tests on `RunUnit()` with `MockArbiter`, the `SpecDisputes` mock of step 06-06 and the real
  `RunRecords`; `r` is
  `LadderResult(rung: 2, dispute: AgentOutcome(…, structured: {'status': 'test_dispute',
  'summary': 'S', 'notes': 'N'}))`. The count case seeds three green entries.

## Don't

- Don't halt on any ruling but a refused amendment (inside `SpecDisputes`) and the count.
- Don't touch `GreenPhase`'s own dispute count: test disputes keep their path.
