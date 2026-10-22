import 'dart:convert';
import 'dart:io';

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

  Map<String, Object?> failureWith(String key, List<String> value) => {
    'missing_cases': <String>[],
    'outside_packages': <String>[],
    'forbidden': <String>[],
    'undeclared_images': <String>[],
    'test_drift': <String>[],
    key: value,
  };

  test(
    'a check that reports pubspec_edits halts the step without a fixer (A9)',
    () async {
      final gates = FakeGates()
        ..script['check'] = [false]
        ..failure['check'] = failureWith('pubspec_edits', [
          'M packages/demo/pubspec.yaml',
        ]);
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
      final halt = jsonDecode(
        File(paths.halt('01')).readAsStringSync(),
      ) as Map<String, Object?>;
      expect(halt['overridable'], isFalse);
      expect(runner.calls.where((s) => s.role == 'fixer'), isEmpty);
    },
  );

  test(
    'a check that reports only a forbid match still goes to the fixer',
    () async {
      final gates = FakeGates()
        ..script['check'] = [false]
        ..failure['check'] = failureWith('forbidden', ['/x/ matches: y']);
      final runner = FakeRunner((spec) => defaultAgent(f, spec));
      await chainRun(
        f,
        paths,
        runner: runner,
        gates: gates,
        gh: FakeGitHub(),
      ).run();
      expect(runner.calls.where((s) => s.role == 'fixer'), isNotEmpty);
    },
  );
}
