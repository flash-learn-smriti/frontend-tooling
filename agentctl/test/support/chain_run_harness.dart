import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/chain/presentation/run/chain_run_scope.dart';
import 'package:agentctl/src/config.dart' show Budgets, LadderConfig;
import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/gates/presentation/check_gate.dart' show check;
import 'package:agentctl/src/orchestrator/board.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/gate_override.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show Repo;
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/orchestrator/status.dart';
import 'package:agentctl/src/orchestrator/trailers.dart';
import 'package:agentctl/src/orchestrator/trusted_root.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/step_context.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;

import '../_fixture.dart';
import 'function_clock.dart';

/// Gates that pass unless [script] queues failures for a gate name; a failing
/// gate's report carries [failure] for that name. Each failure differs from
/// the one before (a `failure_no` key) unless its gate is in [identical].
class FakeGates implements Gates {
  final script = <String, List<bool>>{};
  final failure = <String, Map<String, Object?>>{};

  /// Keys a gate adds to every verdict, passing or not.
  final extra = <String, Map<String, Object?>>{};
  final calls = <String>[];

  /// Gate names whose failures are all alike, as a gate that cannot pass is.
  final identical = <String>{};
  final _failed = <String, int>{};

  /// Gate name → how many of its next runs the watchdog kills (exit 124).
  final timeouts = <String, int>{};

  /// Runs inside each gate, as agent-written tests would.
  void Function(List<String> args)? onRun;

  @override
  Future<GateOutcome> run(List<String> args) async {
    calls.add(args.join(' '));
    onRun?.call(args);
    final left = timeouts[args.first] ?? 0;
    if (left > 0) {
      timeouts[args.first] = left - 1;
      return GateOutcome(124, {}, 'timed out');
    }
    final queue = script[args.first];
    final ok = queue == null || queue.isEmpty ? true : queue.removeAt(0);
    final failedBefore = _failed[args.first] ?? 0;
    if (!ok) _failed[args.first] = failedBefore + 1;
    return GateOutcome(ok ? 0 : 1, {
      'gate': args.first,
      'ok': ok,
      'summary': ok ? '${args.first} ok' : '${args.first} failed',
      if (!ok && !identical.contains(args.first)) 'failure_no': failedBefore,
      if (!ok) ...?failure[args.first],
      ...?extra[args.first],
    }, '');
  }
}

/// [FakeGates] whose `check` is the real gate, run in process under self
/// hosting against [config], the trusted `config.yaml`.
class CheckGates extends FakeGates {
  CheckGates(this.ws, this.config);

  final Workspace ws;
  final String config;
  final checks = <GateResult>[];

  @override
  Future<GateOutcome> run(List<String> args) async {
    if (args.first != 'check') return super.run(args);
    calls.add(args.join(' '));
    final r = await check(
      await StepContext.load(ws, args[1], args[2], git: gitFor(ws)),
      configFiles: IoConfigFiles(ws.files),
      configPath: config,
      selfHosting: true,
    );
    checks.add(r);
    return GateOutcome(r.ok ? 0 : 1, {...r.toJson()}, '');
  }
}

AgentOutcome result(AgentSpec spec, Map<String, Object?> structured) =>
    AgentOutcome(
      sessionId: spec.sessionId,
      subtype: 'success',
      structured: structured,
      usage: const Usage(input: 100, output: 50),
      costUsd: 0.01,
      turns: 3,
    );

/// The finding ids a skeptic's brief carries.
List<String> findingIds(AgentSpec spec) => [
  for (final m in RegExp(r'"id": "(\w+)"').allMatches(spec.prompt)) m[1]!,
];

/// A skeptic's answer: a verdict per finding id in its brief, [refute]d for
/// the ids named (all of them with [refuteAll]); none for the ids in [omit].
AgentOutcome verdicts(
  AgentSpec spec, {
  Set<String> refute = const {},
  bool refuteAll = false,
  Set<String> omit = const {},
}) => result(spec, {
  'verdicts': [
    for (final id in findingIds(spec))
      if (!omit.contains(id))
        {
          'id': id,
          'refuted': refuteAll || refute.contains(id),
          'reasoning': 'r',
        },
  ],
});

/// A reviewer's finding.
Map<String, Object?> finding(String title, {String category = 'convention'}) =>
    {
      'title': title,
      'file': 'packages/demo/lib/demo.dart',
      'line': 1,
      'category': category,
      'package': 'packages/demo',
      'body': 'b',
      'spec_ref': '',
    };

final _agentctl = p.normalize(p.join(Directory.current.path));

/// A fixture with an `origin`, `feat-topic` pushed, and the real templates and
/// prompts the orchestrator reads.
Future<(Fixture, Directory)> chainFixture() async {
  final f = await Fixture.create();
  for (final dir in ['templates', 'prompts']) {
    for (final e in Directory(p.join(_agentctl, dir)).listSync()) {
      if (e is File) {
        f.write(
          'tool/agentctl/$dir/${p.basename(e.path)}',
          e.readAsStringSync(),
        );
      }
    }
  }
  f.write('.gitignore', '.agent/\n');
  await f.git(['add', '.']);
  await f.git(['commit', '-q', '-m', 'tooling']);
  final origin = Directory.systemTemp.createTempSync('agentctl_origin_');
  await f.git(['init', '-q', '--bare', origin.path]);
  // receive-pack's detached `git maintenance --auto` would race the teardown's delete.
  await f.git(['-C', origin.path, 'config', 'receive.autogc', 'false']);
  await f.git(['remote', 'add', 'origin', origin.path]);
  await f.git(['switch', '-q', '-c', 'feat-topic']);
  await f.git(['push', '-q', '-u', 'origin', 'feat-topic']);
  return (f, origin);
}

/// What `ChainRun` has injected, built as `_runChain` builds it.
({Repo repo, Ledger ledger, InfraRetry infra}) chainParts(
  Workspace ws,
  StatePaths paths, {
  required Clock clock,
  int chain = 1,
  Budgets budgets = const Budgets(),
  void Function(String)? log,
  TrustedRoot? root,
}) {
  final ledger = Ledger(paths.ledger(chain.toString().padLeft(2, '0')));
  final infra = InfraRetry(
    clock: clock,
    budget: budgets.infraRetry,
    log: log,
    record: ledger.record,
  );
  final repo = Repo(
    ws,
    git: gitFor(ws),
    log: log,
    record: ledger.record,
    read: (root?.read ?? ws.read),
  );
  return (repo: repo, ledger: ledger, infra: infra);
}

/// The run scope `_runChain` builds, over the fakes; [ws], [git] and [clock]
/// stand in for the fixture's. [realDependencies] keeps the default
/// `resolveDependencies` and `checkSdk` instead of the no-ops.
GetIt chainRunScope(
  Fixture f,
  StatePaths paths, {
  required AgentRunner runner,
  required Gates gates,
  required GitHub gh,
  List<String>? log,
  int chain = 1,
  Board? board,
  DateTime Function()? now,
  Future<void> Function(Duration)? sleep,
  Budgets budgets = const Budgets(),
  LadderConfig ladder = const LadderConfig(),
  Future<void> Function()? resolveDependencies,
  Future<List<String>> Function()? checkSdk,
  bool realDependencies = false,
  bool retry = false,
  GateOverride? gateOverride,
  TrustedRoot? root,
  bool selfHosting = false,
  Workspace? ws,
  GitRepositoryInterface? git,
  Clock? clock,
}) {
  void logLine(String l) => log?.add(l);
  final ws0 = ws ?? f.ws;
  final clock0 =
      clock ?? FunctionClock(now ?? DateTime.now, sleep ?? (_) async {});
  final parts = chainParts(
    ws0,
    paths,
    clock: clock0,
    chain: chain,
    budgets: budgets,
    log: logLine,
    root: root,
  );
  final getIt = GetIt.asNewInstance();
  configureDependencies(getIt);
  pushRunScope(
    getIt,
    ws: ws0,
    retry: () => parts.infra,
    paths: paths,
    ledger: parts.ledger,
  );
  final ctx = RunContext(
    topic: 'topic',
    chainNumber: chain,
    selfHosting: selfHosting,
    budgets: budgets,
    ladderConfig: ladder,
    sdk: '/sdk',
    retry: retry,
    historyPath: p.join(paths.dir, 'history.jsonl'),
    log: logLine,
    started: clock0.now(),
    gateOverride: gateOverride,
    root: root,
    board: board,
    resolveDependencies: realDependencies
        ? resolveDependencies
        : resolveDependencies ?? () async {},
    checkSdk: realDependencies ? checkSdk : checkSdk ?? () async => [],
  );
  pushChainRunScope(
    getIt,
    ctx: ctx,
    initial: RunState(
      baseRef: 'origin/${ctx.featBranch}',
      prBase: ctx.featBranch,
    ),
    git: git ?? gitFor(ws0),
    github: gh,
    repo: parts.repo,
    runner: runner,
    gates: gates,
    launcher: RunShLauncher(ws0.shell, paths),
    status: StatusFile(
      paths.status,
      clock: clock0,
      onWrite: () =>
          InProgress.refresh(paths.inProgress, clock0.now(), files: ws0.files),
    ),
    clock: clock0,
  );
  return getIt;
}

ChainRun chainRun(
  Fixture f,
  StatePaths paths, {
  required AgentRunner runner,
  required Gates gates,
  required GitHub gh,
  List<String>? log,
  int chain = 1,
  Board? board,
  DateTime Function()? now,
  Future<void> Function(Duration)? sleep,
  Budgets budgets = const Budgets(),
  LadderConfig ladder = const LadderConfig(),
  Future<void> Function()? resolveDependencies,
  Future<List<String>> Function()? checkSdk,
  bool realDependencies = false,
  bool retry = false,
  GateOverride? gateOverride,
  TrustedRoot? root,
  bool selfHosting = false,
  Workspace? ws,
  GitRepositoryInterface? git,
  Clock? clock,
}) => chainRunScope(
  f,
  paths,
  runner: runner,
  gates: gates,
  gh: gh,
  log: log,
  chain: chain,
  board: board,
  now: now,
  sleep: sleep,
  budgets: budgets,
  ladder: ladder,
  resolveDependencies: resolveDependencies,
  checkSdk: checkSdk,
  realDependencies: realDependencies,
  retry: retry,
  gateOverride: gateOverride,
  root: root,
  selfHosting: selfHosting,
  ws: ws,
  git: git,
  clock: clock,
)<ChainRun>();

/// A default agent: writers touch a file in their packages; reviewers find
/// nothing; the scribe writes a sentence.
AgentOutcome defaultAgent(Fixture f, AgentSpec spec) {
  switch (spec.role) {
    case 'test-writer':
      final step = spec.env['AGENT_STEP']!;
      f.write(
        'packages/demo/test/answer_${step.replaceAll('-', '_')}_test.dart',
        'void main() {}\n',
      );
      return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
    case 'implementer' || 'lint-fixer' || 'fixer':
      final file = f.ws.read('packages/demo/lib/demo.dart');
      f.write(
        'packages/demo/lib/demo.dart',
        '$file// ${spec.env['AGENT_KEY']}\n',
      );
      return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
    case 'spec-reviewer' || 'quality-reviewer':
      return result(spec, {'findings': <Object>[]});
    default:
      return result(spec, {'text': 'Narrative.', 'entries': <Object>[]});
  }
}

/// Adds chain 02 to the plan on `feat-topic` and pushes `feat-topic--01` with
/// a commit of its own; leaves `feat-topic` checked out.
Future<void> stackedFixture(Fixture f) async {
  f.write(
    'docs/specs/topic/chains/02-second/02-01-c.md',
    stepFile(id: '02-01'),
  );
  await f.git(['add', '.']);
  await f.git(['commit', '-q', '-m', 'plan chain 02']);
  await f.git(['push', '-q', 'origin', 'feat-topic']);
  await f.git(['switch', '-q', '-c', 'feat-topic--01']);
  f.write('chain01.txt', 'one\n');
  await f.git(['add', '.']);
  await f.git(['commit', '-q', '-m', 'chain 01 work']);
  await f.git(['push', '-q', '-u', 'origin', 'feat-topic--01']);
  await f.git(['switch', '-q', 'feat-topic']);
}

Future<List<TrailerCommit>> chainCommits(Fixture f) async => parseLog(
  await f.git([
    'log',
    '--reverse',
    '--format=%H%x1f%s%x1f%B%x1e',
    'origin/feat-topic..HEAD',
  ]),
);
