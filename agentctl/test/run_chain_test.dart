import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/config.dart' show BoardStatus;
import 'package:agentctl/src/orchestrator/board.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/run_chain.dart';
import 'package:agentctl/src/orchestrator/trailers.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/shell.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '_fake_board.dart';
import '_fake_github.dart';
import '_fixture.dart';

/// Scripted agents: [handler] may edit the fixture, then returns a result.
class FakeRunner implements AgentRunner {
  FakeRunner(this.handler);

  final AgentOutcome Function(AgentSpec spec) handler;
  final calls = <AgentSpec>[];

  @override
  Future<AgentOutcome> run(AgentSpec spec) async {
    calls.add(spec);
    return handler(spec);
  }
}

/// Gates that pass unless [script] queues failures for a gate name; a failing
/// gate's report carries [failure] for that name.
class FakeGates implements Gates {
  final script = <String, List<bool>>{};
  final failure = <String, Map<String, Object?>>{};
  final calls = <String>[];

  @override
  Future<GateOutcome> run(List<String> args) async {
    calls.add(args.join(' '));
    final queue = script[args.first];
    final ok = queue == null || queue.isEmpty ? true : queue.removeAt(0);
    return GateOutcome(ok ? 0 : 1, {
      'gate': args.first,
      'ok': ok,
      'summary': ok ? '${args.first} ok' : '${args.first} failed',
      if (!ok) ...?failure[args.first],
    }, '');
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
  await f.git(['remote', 'add', 'origin', origin.path]);
  await f.git(['switch', '-q', '-c', 'feat-topic']);
  await f.git(['push', '-q', '-u', 'origin', 'feat-topic']);
  return (f, origin);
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
}) => ChainRun(
  ws: f.ws,
  topic: 'topic',
  chainNumber: chain,
  paths: paths,
  github: gh,
  board: board,
  now: now,
  runner: runner,
  gates: gates,
  sdk: '/sdk',
  log: (l) => log?.add(l),
  sleep: (_) async {},
  resolveDependencies: () async {},
  historyPath: p.join(paths.dir, 'history.jsonl'),
);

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
      '-/goal',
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
  });

  test(
    'a failed gate climbs the ladder and records the rung that passed',
    () async {
      // Each rung is one run plus two same-session resumes before escalating.
      final gates = FakeGates()
        ..script['green'] = List.filled(6, false, growable: true);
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
          .where((s) => s.role == 'implementer' && !s.resume)
          .take(3);
      expect(implementers.map((s) => '${s.model} ${s.effort}'), [
        'sonnet low',
        'sonnet medium',
        'sonnet high',
      ]);
      expect(implementers.last.prompt, contains('green failed'));
    },
  );

  test(
    'a failed gate first resumes the same session with the result',
    () async {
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
      expect(green[1].resume, isTrue);
      expect(green[1].sessionId, green[0].sessionId);
      expect(green[1].prompt, contains('green failed'));
      final commit = (await chainCommits(f))
          .firstWhere((c) => c.step == '01-01' && c.phase == 'green');
      expect(commit.trailers['Rung'], '1');
    },
  );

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

  test(
    'wrap-up commits the run notes, halts of earlier runs included',
    () async {
      final gates = FakeGates()
        ..script['red'] = List.filled(15, false, growable: true);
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
        ]),
      );
      expect(
        f.ws.read('$runs/chain-01.md'),
        allOf(contains('gate_failures: 15'), contains('halts: 1')),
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
          return result(spec, {'refuted': true, 'reasoning': 'r'});
        }
        return defaultAgent(f, spec);
      });
      ChainRun run() => chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      );
      expect(await run().run(), 1);
      expect(runner.calls.map((s) => s.role), isNot(contains('skeptic')));
      final reviewed = [
        for (final s in runner.calls)
          if (s.role == 'spec-reviewer') s.env['AGENT_KEY'],
      ];
      expect(reviewed, isNotEmpty);
      File(p.join(paths.dir, 'history.jsonl')).deleteSync();
      runner.calls.clear();
      expect(await run().run(), 0);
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
        ..script['goal'] = [false, true]
        ..failure['goal'] = offline;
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
      expect(gates.calls.where((c) => c.startsWith('goal ')), hasLength(2));
      expect(runner.calls.where((s) => s.role == 'fixer'), isEmpty);
      expect(log.join('\n'), contains('infrastructure'));
    });

    test('halts when it fails on pub.dev again, without a fixer', () async {
      final gates = FakeGates()
        ..script['goal'] = [false, false]
        ..failure['goal'] = offline;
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
      final gates = FakeGates()..script['goal'] = [false];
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
    await expectLater(
      chainRun(f, paths, runner: runner, gates: gates, gh: FakeGitHub()).run(),
      throwsA(isA<ProcessException>()),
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
    'a usage limit sleeps until the reset and resumes the session',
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
      final run = ChainRun(
        ws: f.ws,
        topic: 'topic',
        chainNumber: 1,
        paths: paths,
        github: FakeGitHub(),
        runner: runner,
        gates: FakeGates(),
        sdk: '/sdk',
        log: (_) {},
        sleep: (d) async => slept.add(d),
        resolveDependencies: () async {},
        historyPath: p.join(paths.dir, 'history.jsonl'),
      );
      expect(await run.run(), 0);
      expect(slept.single.inMinutes, greaterThanOrEqualTo(30));
      expect(runner.calls[1].resume, isTrue);
      expect(runner.calls[1].sessionId, runner.calls[0].sessionId);
    },
  );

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
    },
  );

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
          return result(spec, {'refuted': true, 'reasoning': 'r'});
        }
        return defaultAgent(f, spec);
      });
      ChainRun run() => chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
      );
      expect(await run().run(), 1);
      runner.calls.clear();
      expect(await run().run(), 0);
      expect(
        [
          for (final s in runner.calls)
            if (s.role == 'spec-reviewer' || s.role == 'skeptic')
              s.env['AGENT_KEY'],
        ],
        ['review/spec/01-02', 'review/spec/S1-skeptic'],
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

  test('confirmed review findings are posted, pinned and fixed', () async {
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
        final refuted = spec.prompt.contains('imagined');
        return result(spec, {'refuted': refuted, 'reasoning': 'r'});
      }
      if (spec.role == 'test-writer' && spec.env['AGENT_PHASE'] == 'pin') {
        f.write('packages/demo/test/pin_test.dart', 'void main() {}\n');
        return result(spec, {'status': 'done', 'summary': '', 'notes': ''});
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
    expect(review, ['review-pin S1', 'review-fix S1', 'review']);
    expect(gh.events, contains('review 1'));
    expect(
      gates.calls,
      contains(startsWith('pin topic packages/demo --base=')),
    );
  });

  test(
    'a correctness finding in a test file goes to the fixer, not a pin',
    () async {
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
          return result(spec, {'refuted': false, 'reasoning': 'r'});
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
      expect(gates.calls, isNot(contains(startsWith('pin '))));
      final fix = runner.calls.singleWhere(
        (s) => s.env['AGENT_KEY'] == 'review/spec/S1-fix',
      );
      expect(fix.role, 'fixer');
      final review = [
        for (final c in await chainCommits(f))
          if (c.review == 'spec') '${c.phase} ${c.finding ?? ''}'.trim(),
      ];
      expect(review, ['review-fix S1', 'review']);
    },
  );

  test('a human commit on a halted review finding resolves it', () async {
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
        return result(spec, {'refuted': false, 'reasoning': 'r'});
      }
      return defaultAgent(f, spec);
    });
    final gates = FakeGates()
      ..script['pin'] = List.filled(15, false, growable: true);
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
      reason: 'the operator resolved S1, so no pin or fix agent ran',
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
      ..script['green'] = List.filled(15, false, growable: true);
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
}
