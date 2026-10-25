---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: component
---
# RunUnit harness

The shared setup of every solitary unit test of a chain-run collaborator: a run's context, state
and state files over memory, with no git repository, temporary directory or subprocess. Written
by 03-01; later steps add to it only what they need, and say so.

Where it lives: `tool/agentctl/test/support/run_unit.dart` (class `RunUnit`), with the mocks in
`tool/agentctl/test/support/mocks.dart`.

## Facts

- `RunUnit({Plan? plan, int chainNumber = 1, Budgets budgets = const Budgets(), LadderConfig
  ladder = const LadderConfig(), bool selfHosting = false, bool retry = false, GateOverride?
  gateOverride, TrustedRoot? root, Board? board, Supervisor? supervisor})`. Fields:
  - `files` — `MemoryFileStore()`; `shell` — `RecordingShell()` (`test/support/recording_shell.dart`);
    `ws` — `Workspace('/w', shell, files: files)`;
  - `paths` — `StatePaths('/state', files: files)`; `clock` — `FakeClock(start:
    DateTime.utc(2026, 10, 1, 9))` (`test/support/fake_clock.dart`); `log` — a `List<String>`;
  - `ledger` — `Ledger(paths.ledger(tag), files: files, clock: clock)`; `status` —
    `StatusFile(paths.status, clock: clock, files: files, pid: 42)`;
  - `ctx` — `RunContext(topic: 'topic', chainNumber:, selfHosting:, budgets:, ladderConfig:,
    sdk: '/sdk', retry:, historyPath: '/state/history.jsonl', log: log.add, started:
    clock.now(), gateOverride:, root:, board:, supervisor:, resolveDependencies: () async {},
    checkSdk: () async => [])` — never leave `checkSdk` null: the default reads the real disk;
  - `store` — `RunStateStore(RunState(baseRef: 'origin/feat-topic', prBase: 'feat-topic', plan:,
    chain: the plan's chain `chainNumber`, pendingOverride: gateOverride))`.
- The default plan is the `Fixture.create` plan (`test/_fixture.dart`) in memory: format 2,
  chain 1 at `docs/specs/topic/chains/01-first` with steps `01-01` and `01-02`, each
  `Step.parse('docs/specs/topic/chains/01-first/<id>-first.md', stepFile(id: <id>))` (strict,
  `packages: [demo]`); a step built with `planStep` (`test/support/plan_builders.dart`) works too.
- Helpers: `Step step(String id)`; `void seed(Step s, [String? text])` writes `/w/<s.path>` (the
  `stepFile(id:)` text unless given) and `/w/packages/demo/pubspec.yaml` (`name: demo`,
  `version: 0.1.0`, no Flutter); `void commit(String sha, String step, String phase, {String?
  subject, String chain = '01', String review = '', String finding = ''})` appends
  `TrailerCommit(sha, subject ?? '<step> <phase>', {'Topic': 'topic', 'Chain': chain, 'Step':
  step, 'Phase': phase, 'Review': review, 'Finding': finding})` to the store's commits (trailer keys carry no
  `Agent-` prefix in `TrailerCommit`). Use shas of at least 8 characters: `TrailerCommit.toString`
  takes the first 8.
- Mocks are `class MockX extends Mock implements X {}` in `mocks.dart`, mocktail mocking the
  concrete collaborator class (`Ladder`, `Committer`, `GateRunner`, …). A step adds the mocks it
  uses. Each test file registers the fallback values its `any()` matchers need in `setUpAll`
  (a `Role`, a `CommitScope(allowed: (_) => true)`, a brief closure `(int r, List<GateOutcome> f,
  String? n) => ''`, `const LadderResult(rung: 0)`, a `GateOutcome`).
- A mocked collaborator's non-void method must be stubbed, or it throws. Capture closures passed
  to a mock (`brief:`, `haltIf:`) with `captureAny` and call them to assert their text.
- `uuid()` and corrupt-file stamps are not fixed: capture ids, and match a quarantined file with
  `startsWith('<name>.corrupt-')`.
- At the I/O edges use the existing fakes: `FakeGitHub`, `FakeRunner`, `FakeBoard`,
  `FakeGates` (`test/support/chain_run_harness.dart`, importable: importing it builds nothing),
  `RecordingShell` with `onCall`/`onEach` answers.

## Decisions

D15, D16, D21.
