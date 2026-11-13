---
id: 05-05
title: "PlanAmender.apply writes, checks and commits an amendment"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D17]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/plan_amender.dart
  - tool/agentctl/lib/src/orchestrator/trailers.dart
stubs: |
  // lib/src/chain/presentation/agents/plan_amender.dart, in PlanAmender
  /// Applies [a] to the spec and commits it; the commit's sha, or why not.
  Future<Either<String, String>> apply(Step s, Amendment a) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/presentation/agents/plan_amender_test.dart
    cases:
      - "an edit breaking a limit is refused with its issues and nothing is written (A6)"
      - "a valid edit is written, plan-checked once and committed as amend with only its files (A2)"
      - "the amend commit's body is the summary and the result is its sha (A2)"
      - "the run state's plan and chain hold the amended step after the commit (A2)"
      - "a failed plan-check writes every edited file back, commits nothing and is refused (A11)"
      - "the plan-check refusal names at most five of its issues (A11)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/plan_amender_test.dart"
forbid: ['\bprint\(', 'GateCall']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): apply an amendment to the spec and commit it"
---
# 05-05 · Apply

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]] · [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] ·
[[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]] · [[specs/agentctl_amend_spec/notes/plan_checker|PlanChecker]].

## Goal

A valid amendment lands as one `amend` commit holding only the edited step files, and the run
continues on the amended spec. Anything else leaves the spec as it was (A2, A11).

## Do

- `plan_amender.dart`: `apply` of the stubs follows steps 2, 3, 5 and 6 of the amend sequence:
  - `before` holds `ws.read(p)` only for each edited `p` that passes
    `amendmentPathIssues(plan, s, [p])` and `ws.exists(p)`, so no agent path is read unchecked;
  - a non-empty `amendmentIssues(plan, s, before, a.edits)` is `Left(issues.join('; '))`;
  - plan-check failures give the refusal reason of the amendment limits.
- The commit is `committer.commitPhase(subject: 'docs($topic): ${s.id} amend the spec', trailers:
  trailersFor('amend', step: s.id), scope: CommitScope(allowed: a.edits.containsKey, include: (c)
  => a.edits.containsKey(c.path)), body: a.summary)`. Then `plan = Plan.load(ws, topic)` and
  `chain = plan.chain(chainNumber)`.
- `lib/src/orchestrator/trailers.dart`: add `'amend'` to `phases`, after `'red-fix'`.
- At red, the test-writer adds `MockPlanChecker extends Mock implements PlanChecker` to
  `test/support/mocks.dart`; step 05-06 reuses it.
- Tests: `RunUnit()` with the spec on the in-memory disk as in step 05-03, `MockCommitter`
  answering `'abc12345deadbeef'` (stubbed with `body: any(named: 'body')`, as the exemplar does) and `MockPlanChecker`. The valid edit replaces `- A thing.` by
  `- Another thing.` in 01-02. The limit-breaking edit also changes `files:`.
- The five-issue case has the checker return seven issues `i1`…`i7`; the reason ends with
  `i1; i2; i3; i4; i5`.

## Don't

- Don't open an issue or throw `Halt`: `SpecDisputes` does (step 06-06).
- Don't apply `deps:`: step 05-06 adds that, and its tests pin it.
- Don't delete a file on a refusal: a path the edit created is not possible, since the path rule
  only allows existing steps.
