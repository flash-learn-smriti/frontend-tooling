import 'dart:io';

import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/gate_override.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/result.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';
import '../../../support/function_clock.dart';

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
        final run = chainRun(
          f,
          paths,
          runner: runner,
          gates: FakeGates(),
          gh: FakeGitHub(),
          clock: clock,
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
}
