---
id: 05-04
title: "PlanAmender.propose launches the plan-amender"
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D3]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/plan_amender.dart
stubs: |
  // lib/src/chain/presentation/agents/plan_amender.dart
  @LazySingleton(scope: 'run')
  class PlanAmender with RunAccess {
    PlanAmender({
      required this.ctx,
      required this.store,
      required this.ws,
      required this.agents,
      required this.committer,
      required this.checker,
      required this.dependencies,
      required this.infra,
    });
    @override
    final RunContext ctx;
    @override
    final RunStateStore store;
    final Workspace ws;
    final AgentLauncher agents;
    final Committer committer;
    final PlanChecker checker;
    final Dependencies dependencies;
    final InfraRetry infra;
    /// The plan-amender's fix of [s] after [verdict] ruled [dispute], or why
    /// there is none.
    /// [phase] is the phase whose ladder disputed: `red`, `green` or `check`.
    Future<Either<String, Amendment>> propose(
      Step s,
      Map<String, Object?> dispute,
      Map<String, Object?> verdict, {
      required String phase,
    }) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/presentation/agents/plan_amender_test.dart
    cases:
      - "propose launches the plan-amender once with key 01-02/<phase>/amend, for green and for check (A1)"
      - "the brief holds the dispute and the ruling as JSON and the 40-line limit (A1)"
      - "the brief holds the disputed step's context and every later step file of the chain, no earlier one (A1)"
      - "a cannot_amend result is refused with its summary (A12)"
      - "an amended result is the parsed amendment (A12)"
exemplar: tool/agentctl/test/chain/presentation/agents/agent_launcher_recovery_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/plan_amender_test.dart"
forbid: ['\bprint\(', 'writes: true']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): ask the plan-amender for a fix"
---
# 05-04 · Propose

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]] · [[specs/agentctl_amend_spec/notes/amendment|Amendment]] ·
[[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

The plan-amender gets everything it needs to fix the spec in one brief, and its answer is an
`Amendment` or a refusal (A1, A12).

## Do

- `lib/src/chain/presentation/agents/plan_amender.dart`, a new file: `PlanAmender` of the stubs.
  `propose` calls `agents.runFixed(key: '${s.id}/$phase/amend', role: role('plan-amender'),
  inlined: ctx.inlined, brief: …)`, where `ctx` is `stepContext(ws, plan, s,
  role('plan-amender'), budgets: budgets)`. It returns `Amendment.fromResult(o.structured!)`.
- The brief is `sections([...])`:
  - the opening `You are the **plan-amender** for step <id> of **<topic>**, chain <tag>. The
    arbiter ruled the spec wrong on a dispute in the <phase> phase.`;
  - `The dispute` and `The ruling`, each as `fenced(JsonEncoder.withIndent('  ').convert(…),
    'json')`;
  - `Limits`, holding `at most $amendLineLimit changed lines in all`;
  - `Ground rules` (`groundRules(worktree: ws.root, writes: false)`) and `ctx.text`;
  - `Later steps of the chain`, each later step of `chain.steps` as ``### `<path>` `` and
    `fenced(ws.read(path))`.
- Regenerate and commit the DI config (`bin/gen.dart`).
- Tests use `RunUnit(plan: …)`, a format-2 plan of 01-01, 01-02 and 01-03 parsed from
  `stepFile(id:)`, each seeded with `u.seed`, and 01-02 disputed. Stub `runFixed` as
  `lessons_test.dart` does. The earlier-step check is `isNot(contains('title: Step 01-01'))`.

## Don't

- Don't write, validate or commit anything: step 05-05 owns `apply`.
- Don't give the role write tools.
