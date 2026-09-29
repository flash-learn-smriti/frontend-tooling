import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/github.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/run_chain.dart';
import 'package:agentctl/src/orchestrator/trailers.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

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

class FakeGitHub implements GitHub {
  final prs = <String, PullRequest>{};
  final events = <String>[];

  @override
  Future<PullRequest?> findPr({required String head, String? base}) async =>
      prs[head];

  @override
  Future<PullRequest> createPr({
    required String head,
    required String base,
    required String title,
    required String body,
    bool draft = true,
  }) async {
    events.add('createPr $head');
    return prs[head] = PullRequest(
      prs.length + 1,
      'https://pr/$head',
      'OPEN',
      isDraft: true,
    );
  }

  @override
  Future<void> editPr(
    int number, {
    String? body,
    List<String> addLabels = const [],
    List<String> removeLabels = const [],
  }) async {
    if (addLabels.isNotEmpty) events.add('labels $addLabels');
  }

  @override
  Future<void> markReady(int number) async => events.add('ready');

  @override
  Future<void> commentPr(int number, String body) async =>
      events.add('comment ${body.split('\n').first}');

  @override
  Future<void> review(
    int number,
    String body,
    List<ReviewComment> comments,
  ) async => events.add('review ${comments.length}');

  @override
  Future<Issue?> findIssue(String titlePrefix) async => null;

  @override
  Future<Issue> createIssue({
    required String title,
    required String body,
    List<String> labels = const [],
    bool assignMe = false,
  }) async {
    events.add('issue $title');
    return const Issue(99, 'https://issue/99', 'OPEN');
  }

  @override
  Future<Issue> issue(int number) async => Issue(number, '', 'OPEN');

  @override
  Future<void> addSubIssue(int parent, int child) async {}

  @override
  Future<void> closeIssue(int number, {String? comment}) async {}

  @override
  Future<void> ensureLabel(
    String name,
    String color,
    String description,
  ) async {}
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
}) => ChainRun(
  ws: f.ws,
  topic: 'topic',
  chainNumber: 1,
  paths: paths,
  github: gh,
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
    expect(gh.events, containsAll(['createPr feat-topic--01', 'ready']));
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

  test('a rebase that changes agentctl asks for a restart first', () async {
    await f.git(['switch', '-q', '-c', 'feat-topic--01']);
    await f.git(['push', '-q', '-u', 'origin', 'feat-topic--01']);
    await f.git(['switch', '-q', 'feat-topic']);
    f.write('tool/agentctl/lib/new.dart', 'void main() {}\n');
    await f.git(['add', '.']);
    await f.git(['commit', '-q', '-m', 'agentctl change']);
    await f.git(['push', '-q', 'origin', 'feat-topic']);
    await f.git(['switch', '-q', 'feat-topic--01']);
    final runner = FakeRunner((spec) => defaultAgent(f, spec));
    final gates = FakeGates();
    ChainRun run() =>
        chainRun(f, paths, runner: runner, gates: gates, gh: FakeGitHub());

    expect(await run().run(), ChainRun.restartCode);
    expect(runner.calls, isEmpty);
    expect(gates.calls, isEmpty);
    expect(await f.git(['status', '--porcelain']), isEmpty);

    expect(await run().run(), 0, reason: 'nothing to rebase the second time');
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
