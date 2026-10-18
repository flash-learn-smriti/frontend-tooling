import 'dart:convert';
import 'dart:io';

import 'package:agentctl/src/orchestrator/claude.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
import 'package:agentctl/src/orchestrator/repo.dart' show Halt;
import 'package:agentctl/src/orchestrator/retry.dart';
import 'package:agentctl/src/orchestrator/supervisor.dart';
import 'package:agentctl/src/result.dart';
import 'package:agentctl/src/shell.dart';
import 'package:agentctl/src/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/chain_run_harness.dart';
import '../../../support/fake_github.dart';
import '../../../support/fake_runner.dart';
import '../../../support/function_clock.dart';
import '../../../support/recording_shell.dart';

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
      final run = chainRun(
        f,
        paths,
        runner: agents(),
        gates: FakeGates(),
        gh: FakeGitHub(),
        ws: ws,
        clock: clock,
        realDependencies: true,
        checkSdk: () async => [],
      );
      await run.resolveDependencies();
      expect(shell.calls.where((c) => c.$1 == 'flutter'), hasLength(2));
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
}
