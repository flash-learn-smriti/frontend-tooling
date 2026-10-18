import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/config.dart' show Budgets;
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/roles.dart' show ladder;
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';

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
      final run = chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        sleep: (d) async => slept.add(d),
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
      final run = chainRun(
        f,
        paths,
        runner: runner,
        gates: FakeGates(),
        gh: FakeGitHub(),
        sleep: (d) async => slept.add(d),
      );
      expect(await run.run(), 0);
      expect(slept, isEmpty);
    },
  );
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
}
