import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/repo.dart' show Halt;
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart' show ProcResult;
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/chain_run_harness.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

class _DyingGates extends FakeGates {
  _DyingGates(this.exitCode);

  final int exitCode;
  bool _died = false;

  @override
  Future<GateOutcome> run(List<String> args, {bool device = false}) async {
    if (_died) {
      return super.run(args, device: device);
    }
    _died = true;
    calls.add(args.join(' '));
    return GateOutcome(exitCode, <String, Object?>{}, '');
  }
}

void main() {
  late RunUnit u;
  late FakeGates gates;
  late MockRunSupport support;
  late MockDependencies dependencies;
  late GateRunner runner;

  const Map<String, Map<String, String>> offline =
      <String, Map<String, String>>{
        'details': <String, String>{
          'test':
              "SocketException: Failed host lookup: 'pub.dev' "
              '(Temporary failure in name resolution)',
        },
      };

  void setUpUnit({GateOverride? override}) {
    u = RunUnit(gateOverride: override);
    gates = FakeGates();
    support = MockRunSupport();
    dependencies = MockDependencies();
    u.seed(u.step('01-01'));
    u.files.write('/w/.dart_tool/package_config.json', '{}');
    when(() => support.sleep(any(), key: any(named: 'key'))).thenAnswer(
      (Invocation i) async =>
          u.clock.advance(i.positionalArguments[0] as Duration),
    );
    when(() => support.requireProtected(any())).thenAnswer((_) async {});
    when(() => dependencies.resolve(any())).thenAnswer((_) async {});
    runner = GateRunner(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      ledger: u.ledger,
      gates: gates,
      status: u.status,
      clock: u.clock,
      support: support,
      dependencies: dependencies,
      git: GitRepository(u.ws, InfraRetry(clock: const SystemClock())),
    );
  }

  setUpAll(() {
    registerFallbackValue(Duration.zero);
  });

  setUp(setUpUnit);

  group('a pub.dev failure', () {
    test("a pub.dev failure resolves deps, sleeps 30s and reruns; a second throws 'pub.dev twice' (A14)", () async {
      gates
        ..script['red'] = <bool>[false, true]
        ..failure['red'] = offline;
      final GateOutcome g = await runner.runGate(<String>[
        'red',
      ], key: '01-01/red');
      expect(g.ok, isTrue);
      expect(gates.calls, hasLength(2));
      verify(() => dependencies.resolve('01-01/red')).called(1);
      verify(() => support.sleep(const Duration(seconds: 30), key: '01-01/red'))
          .called(1);

      setUpUnit();
      gates
        ..script['red'] = <bool>[false, false]
        ..failure['red'] = offline;
      await expectLater(
        runner.runGate(<String>['red'], key: '01-01/red'),
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', 'gate red')
              .having(
                (Halt h) => h.reason,
                'reason',
                contains('the gate reached for pub.dev twice'),
              ),
        ),
      );
      expect(gates.calls, hasLength(2));
    });

    test('a failure without pub.dev is returned after one run, with no resolve and one failing gate row (A14)', () async {
      gates.script['red'] = <bool>[false];
      final GateOutcome g = await runner.runGate(<String>[
        'red',
      ], key: '01-01/red');
      expect(g.ok, isFalse);
      expect(gates.calls, hasLength(1));
      verifyNever(() => dependencies.resolve(any()));
      verifyNever(() => support.sleep(any(), key: any(named: 'key')));
      final List<GateRow> rows = u.ledger.rows().whereType<GateRow>().toList();
      expect(rows, hasLength(1));
      expect(rows.single.ok, isFalse);
      expect(rows.single.key, '01-01/red');
    });
  });

  group('evidence', () {
    test('a red gate whose JSON carries details gives its evidence the failing '
        'host tail, with no report file', () async {
      gates
        ..script['red'] = <bool>[false]
        ..failure['red'] = <String, Object?>{
          'details': <String, String>{'test:win': 'WIN-TAIL: Expected: 3'},
        };

      final GateOutcome g = await runner.runGate(<String>[
        'red',
      ], key: '01-01/red');

      expect(g.ok, isFalse);
      expect(g.evidence, contains('WIN-TAIL: Expected: 3'));
    });
  });

  group('the watchdog', () {
    test('a gate that times out once is launched again and records one watchdog row for its key (A14)', () async {
      gates.timeouts['red'] = 1;
      final GateOutcome g = await runner.runGate(<String>[
        'red',
      ], key: '01-01/red');
      expect(g.ok, isTrue);
      expect(gates.calls, hasLength(2));
      final List<GateWatchdogRow> dogs = u.ledger
          .rows()
          .whereType<GateWatchdogRow>()
          .toList();
      expect(dogs, hasLength(1));
      expect(dogs.single.key, '01-01/red');
    });

    test("a gate that times out twice throws 'the gate timed out twice' after two watchdog rows (A14)", () async {
      gates.timeouts['red'] = 2;
      await expectLater(
        runner.runGate(<String>['red'], key: '01-01/red'),
        throwsA(
          isA<Halt>()
              .having((Halt h) => h.where, 'where', 'gate red')
              .having(
                (Halt h) => h.reason,
                'reason',
                'the gate timed out twice',
              )
              .having((Halt h) => h.step, 'step', '01-01'),
        ),
      );
      expect(u.ledger.rows().whereType<GateWatchdogRow>(), hasLength(2));
    });
  });

  test('the first chain gate gets --no-cache and records packages run and cached; the next has none (A14)', () async {
    gates.extra['chain-gate'] = <String, Object?>{
      'packages_run': 3,
      'cached': <String>['a', 'b'],
    };
    await runner.runGate(<String>['chain-gate', 'topic', '01'], key: 'chain');
    await runner.runGate(<String>['chain-gate', 'topic', '01'], key: 'chain');
    expect(gates.calls, <String>[
      'chain-gate topic 01 --no-cache',
      'chain-gate topic 01',
    ]);
    final List<GateRow> rows = u.ledger.rows().whereType<GateRow>().toList();
    expect(rows, hasLength(2));
    expect(rows.first.packagesRun, 3);
    expect(rows.first.packagesCached, 2);
  });

  test('the first chain-tests run gets --no-cache like the first chain-gate; the next has none (V3)', () async {
    const List<String> tests = <String>[
      'chain-tests',
      'topic',
      '01',
      '--base=b',
    ];
    await runner.runGate(tests, key: 'chain');
    await runner.runGate(tests, key: 'chain');
    expect(gates.calls, <String>[
      'chain-tests topic 01 --base=b --no-cache',
      'chain-tests topic 01 --base=b',
    ]);
    final List<GateRow> rows = u.ledger.rows().whereType<GateRow>().toList();
    expect(rows, hasLength(2));
    expect(rows.first.gate, 'chain-tests topic 01 --base=b');
  });

  test("a pending override passes one run as 'overridden: <reason>', then the next run gates (A14)", () async {
    setUpUnit(override: GateOverride('01-01/red', 'flaky'));
    gates.script['red'] = <bool>[false];
    final GateOutcome g = await runner.runGate(<String>[
      'red',
    ], key: '01-01/red');
    expect(g.ok, isTrue);
    expect(g.summary, 'overridden: flaky');
    expect(gates.calls, isEmpty);
    final List<OverrideRow> rows = u.ledger
        .rows()
        .whereType<OverrideRow>()
        .toList();
    expect(rows, hasLength(1));
    expect(rows.single.key, '01-01/red');
    expect(rows.single.reason, 'flaky');
    expect(u.store.value.overrideReason, 'flaky');
    expect(u.store.value.pendingOverride, isNull);

    final GateOutcome next = await runner.runGate(<String>[
      'red',
    ], key: '01-01/red');
    expect(next.ok, isFalse);
    expect(gates.calls, <String>['red']);
  });

  GateRunner runnerWith(Gates g) => GateRunner(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    ledger: u.ledger,
    gates: g,
    status: u.status,
    clock: u.clock,
    support: support,
    dependencies: dependencies,
    git: GitRepository(u.ws, InfraRetry(clock: const SystemClock())),
  );

  group('the keyless path and the stale-dependency log', () {
    test('a keyless run with a stale package_config resolves as gate red and logs why', () async {
      u.files.delete('/w/.dart_tool/package_config.json');

      final GateOutcome g = await runner.runGate(<String>['red']);

      expect(g.ok, isTrue);
      verify(() => dependencies.resolve('gate red')).called(1);
      expect(
        u.log,
        contains(
          '    (a pubspec changed: resolving dependencies before the gate)',
        ),
      );
      expect(gates.calls, <String>['red']);
    });

    test('a keyless pub.dev failure resolves as gate red and sleeps with an empty key', () async {
      gates
        ..script['red'] = <bool>[false, true]
        ..failure['red'] = offline;

      final GateOutcome g = await runner.runGate(<String>['red']);

      expect(g.ok, isTrue);
      verify(() => dependencies.resolve('gate red')).called(1);
      verify(() => support.sleep(const Duration(seconds: 30), key: ''))
          .called(1);
    });

    test(
      'a keyless pubspec with a git dependency halts with the key gate red',
      () async {
        const String base = 'name: demo\nversion: 0.1.0\n';
        u.files.write(
          '/w/packages/demo/pubspec.yaml',
          '${base}dependencies:\n  evil:\n    git: https://example.com/x.git\n',
        );
        u.shell.on(
          (String exe, List<String> args) =>
              exe == 'git' && args.contains('HEAD:packages/demo/pubspec.yaml'),
          const ProcResult(0, base, ''),
        );
        final Halt halt = Halt('gate red', 'a git dependency');
        when(() => dependencies.dependencyHalt(any(), any())).thenReturn(halt);

        await expectLater(runner.runGate(<String>['red']), throwsA(same(halt)));

        verify(() => dependencies.dependencyHalt('gate red', any())).called(1);
        expect(gates.calls, isEmpty);
      },
    );
  });

  group('a gate that dies or times out once', () {
    test('an exit of 137 is logged as killed and launched again, with no watchdog row', () async {
      final _DyingGates dying = _DyingGates(137);

      final GateOutcome g = await runnerWith(dying)
          .runGate(<String>['red'], key: '01-01/red');

      expect(g.ok, isTrue);
      expect(dying.calls, <String>['red', 'red']);
      expect(
        u.log,
        contains('    gate red was killed (exit 137); running it again'),
      );
      expect(u.ledger.rows().whereType<GateWatchdogRow>(), isEmpty);
    });

    test(
      'a negative exit is logged with its code and launched again',
      () async {
        final _DyingGates dying = _DyingGates(-1);

        final GateOutcome g = await runnerWith(dying)
            .runGate(<String>['red'], key: '01-01/red');

        expect(g.ok, isTrue);
        expect(dying.calls, hasLength(2));
        expect(
          u.log,
          contains('    gate red was killed (exit -1); running it again'),
        );
      },
    );

    test('a timeout once is logged as timed out and launched again', () async {
      gates.timeouts['red'] = 1;

      await runner.runGate(<String>['red'], key: '01-01/red');

      expect(u.log, contains('    gate red timed out; running it again'));
    });

    test(
      'a keyless timeout twice halts with where gate red and no step',
      () async {
        gates.timeouts['red'] = 2;

        await expectLater(
          runner.runGate(<String>['red']),
          throwsA(
            isA<Halt>()
                .having((Halt h) => h.where, 'where', 'gate red')
                .having((Halt h) => h.step, 'step', ''),
          ),
        );
      },
    );
  });

  group('the ledger row and the evidence', () {
    test(
      'a non-int packages_run and a non-list cached record neither count',
      () async {
        gates.extra['chain-gate'] = <String, Object?>{
          'packages_run': 'three',
          'cached': 'none',
        };

        await runner.runGate(<String>[
          'chain-gate',
          'topic',
          '01',
        ], key: 'chain');

        final GateRow row = u.ledger.rows().whereType<GateRow>().single;
        expect(row.packagesRun, isNull);
        expect(row.packagesCached, isNull);
      },
    );

    test('a passing gate has no evidence', () async {
      final GateOutcome g = await runner.runGate(<String>[
        'red',
      ], key: '01-01/red');

      expect(g.ok, isTrue);
      expect(g.evidence, '');
    });

    test('a red gate whose details are not a map has empty evidence', () async {
      gates
        ..script['red'] = <bool>[false]
        ..failure['red'] = <String, Object?>{'details': 'plain text'};

      final GateOutcome g = await runner.runGate(<String>[
        'red',
      ], key: '01-01/red');

      expect(g.ok, isFalse);
      expect(g.evidence, '');
    });

    test('a red gate whose report file exists gives evidence from the report, not the json', () async {
      u.files.write(
        '/w/out/red.json',
        jsonEncode(<String, Object?>{
          'details': <String, String>{'test:a': 'REPORT-TAIL'},
        }),
      );
      gates
        ..script['red'] = <bool>[false]
        ..failure['red'] = <String, Object?>{
          'report': '/w/out/red.json',
          'details': <String, String>{'test:a': 'JSON-TAIL'},
        };

      final GateOutcome g = await runner.runGate(<String>[
        'red',
      ], key: '01-01/red');

      expect(g.evidence, contains('REPORT-TAIL'));
      expect(g.evidence, isNot(contains('JSON-TAIL')));
    });
  });
}
