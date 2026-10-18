import 'dart:io';

import 'package:agentctl/src/orchestrator/gate_runner.dart';
import 'package:agentctl/src/orchestrator/ledger.dart';
import 'package:agentctl/src/orchestrator/paths.dart';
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
}
