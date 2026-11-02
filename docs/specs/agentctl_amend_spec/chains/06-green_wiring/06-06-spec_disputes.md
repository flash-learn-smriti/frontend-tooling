---
id: 06-06
title: "SpecDisputes: a spec_wrong ruling amends the step, or halts as today"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D9, D10, D21]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/spec_disputes.dart
stubs: |
  // lib/src/chain/presentation/phases/spec_disputes.dart
  @LazySingleton(scope: 'run')
  class SpecDisputes with RunAccess {
    SpecDisputes({
      required this.ctx,
      required this.store,
      required this.amender,
      required this.issues,
      required this.records,
    });
    @override
    final RunContext ctx;
    @override
    final RunStateStore store;
    final PlanAmender amender;
    final SpecIssues issues;
    final RunRecords records;
    /// Acts on the `spec_wrong` [verdict] of [dispute], the step's last
    /// `disputes.json` entry, in [phase]: the entry with its `amendment`,
    /// or the spec-defect issue and today's halt.
    Future<Map<String, Object?>> amend(
      Step s,
      Map<String, Object?> dispute,
      Map<String, Object?> verdict, {
      required String phase,
    }) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/presentation/phases/spec_disputes_test.dart
    cases:
      - "a step with an amend commit launches no amender and halts with one amendment per step and its sha8 (A5)"
      - "otherwise it proposes for the phase and applies the amendment (A1)"
      - "an applied amendment's sha and summary are stored in the step's last dispute entry, which it returns (A2)"
      - "an applied amendment opens the amended issue with its sha and summary (A3)"
      - "a refused proposal or apply opens the spec-defect issue with Not amended and halts as today at the phase (A13)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/spec_disputes_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): a spec_wrong ruling amends the step or halts"
---
# 06-06 · SpecDisputes

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/spec_disputes|SpecDisputes]] · [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] ·
[[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]] · [[specs/agentctl_amend_spec/notes/spec_issues|SpecIssues]] ·
[[specs/agentctl_amend_spec/notes/ruling_text|ruling text]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

One place acts on a `spec_wrong` ruling, whichever phase disputed: the step is amended, or the
spec-defect issue names why not and the phase halts as today (A1, A2, A3, A5, A13).

## Do

- `lib/src/chain/presentation/phases/spec_disputes.dart`, a new file: `SpecDisputes` of the stubs,
  as its note gives it. When `commits` has an `amend` commit of `s.id`, the reason is the
  one-per-step refusal, with the first 8 characters of the last such commit's sha. Otherwise it
  is `amender.propose(s, dispute, verdict, phase: phase)` followed, on a `Right`, by
  `amender.apply(s, amendment)`.
- On `Right(sha)`: put `'amendment': {'sha': sha, 'summary': amendment.summary}` into the last
  entry of `records.disputes()[s.id]`, `records.saveDisputes`, then
  `issues.openAmended(s, dispute, verdict, sha: sha, summary: amendment.summary)`, and return the
  entry.
- On `Left(reason)`: `issues.openSpecDefect(s, dispute, verdict, notAmended: reason)`, then throw
  `Halt('${s.id} $phase', 'the arbiter ruled the spec wrong; a spec-defect issue is open',
  details: '${rulingText(entry)}\n\nNot amended: $reason', step: s.id)`. For `red` and `check`
  the halt is also `overridable` and `deferrable`, as the two-disputes halt of their ladders was;
  for `green` it is neither, as today.
- Regenerate and commit the DI config (`dart run tool/agentctl/bin/gen.dart tool/agentctl` from
  the repo root). At red, the test-writer adds `MockPlanAmender` to `test/support/mocks.dart`.
- Tests on `RunUnit()` with `MockPlanAmender` and `MockSpecIssues`; seed the entry with
  `RunRecords.saveDisputes`. Stub `apply` to `right('abc12345deadbeef')` and `propose` to an
  `Amendment` whose summary is `'s'`, or to `left('R')`. Stub `openSpecDefect` with
  `notAmended: any(named: 'notAmended')`, or a call passing it gets null. The refusal case runs
  with `phase: 'check'` and expects the halt's `where` to be `01-01 check`.

## Don't

- Don't open an issue or throw `Halt` inside `PlanAmender`: only this class does (D10).
- Don't give the refused path a new halt reason: the reason text is today's.
- Don't run a red-fix or climb a ladder here: each phase does what follows (steps 06-07, 07-04,
  07-05).
