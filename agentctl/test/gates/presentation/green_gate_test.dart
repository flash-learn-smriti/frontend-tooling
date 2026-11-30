import 'dart:convert';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_display.dart';
import '../../support/mocks.dart';
import '../../support/recording_shell.dart';

const _deviceCommand =
    'cd apps/smriti && flutter test --no-pub -d linux '
    'integration_test/flows/launch_test.dart';
const _plainCommand = 'cd apps/smriti && dart analyze';

void main() {
  late MockGitRepositoryInterface git;
  late Workspace ws;

  void seed(Map<String, String> fields) {
    ws = Workspace('/w', RecordingShell(), files: MemoryFileStore());
    ws.write('docs/specs/topic/requirements.md', '# requirements\n');
    ws.write('docs/specs/topic/plan.md', plan2);
    ws.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(
        fields: {'tests': '', 'stubs': '', 'verify': '["true"]', ...fields},
      ),
    );
    ws.write('packages/demo/pubspec.yaml', 'name: demo\n');
  }

  Future<GateResult> runGreen() async =>
      green(await StepContext.load(ws, 'topic', '01-01', git: git));

  void changes(String path) {
    when(() => git.changesSince(any()))
        .thenAnswer((_) async => right([Change('M', path)]));
  }

  setUp(() {
    git = MockGitRepositoryInterface();
    when(() => git.findTrailerCommit(any()))
        .thenAnswer((_) async => right('redsha'));
  });

  group('the green gate of a strict step', () {
    setUp(() => seed({}));

    test('ignores test changes since red outside its packages, such as a '
        'merge from dev (A17)', () async {
      changes('packages/other/test/x_test.dart');
      expect((await runGreen()).data['test_edits'], isEmpty);
    });
  });

  test('(guard) the green gate of a strict step reports a test change since '
      'red inside its packages in test_edits (A17)', () async {
    seed({});
    changes('packages/demo/test/answer_01_01_test.dart');
    expect((await runGreen()).data['test_edits'], [
      'M packages/demo/test/answer_01_01_test.dart',
    ]);
  });

  test('the green gate of a strict step accepts test edits from a human '
      'commit after red', () async {
    seed({});
    when(() => git.findTrailerCommit(any())).thenAnswer((inv) async {
      final trailers = inv.positionalArguments.single as Map<String, String>;
      return right(
        RegExp('^(${trailers['Phase']})\$').hasMatch('human')
            ? 'humansha'
            : 'redsha',
      );
    });
    when(() => git.changesSince('redsha')).thenAnswer(
      (_) async => right([Change('M', 'packages/demo/test/old_test.dart')]),
    );
    when(() => git.changesSince('humansha'))
        .thenAnswer((_) async => right(<Change>[]));
    expect((await runGreen()).data['test_edits'], isEmpty);
  });

  test('the green gate of a refactor step accepts test edits (A24)', () async {
    seed({'tdd': 'refactor'});
    changes('packages/demo/test/moved_test.dart');
    final r = await runGreen();
    expect(r.ok, isTrue, reason: r.summary);
    expect(r.data['test_edits'], isEmpty);
  });

  group('the verify commands of a green gate', () {
    late RecordingShell shell;
    late List<String> log;

    void seedVerify(String command, {DisplayUnavailable? failure}) {
      log = [];
      shell = RecordingShell();
      ws = Workspace(
        '/w',
        shell,
        files: MemoryFileStore(),
        devices: DeviceRuns(
          display: () => FakeDisplay(log: log, failure: failure),
          fileTimeout: const Duration(minutes: 7),
        ),
      );
      ws.write('docs/specs/topic/requirements.md', '# requirements\n');
      ws.write('docs/specs/topic/plan.md', plan2);
      ws.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(fields: {'tests': '', 'stubs': '', 'verify': '["$command"]'}),
      );
      ws.write('packages/demo/pubspec.yaml', 'name: demo\n');
      changes('packages/other/x.dart');
    }

    test('a -d linux verify command runs with the display env and the '
        'device file timeout (A9)', () async {
      seedVerify(_deviceCommand);
      final r = await runGreen();
      expect(r.ok, isTrue, reason: r.summary);
      final i = shell.calls.indexWhere((c) => c.$2.contains(_deviceCommand));
      expect(i, greaterThanOrEqualTo(0));
      expect(shell.calls[i].$1, 'bash');
      expect(shell.envs[i], containsPair('DISPLAY', ':99'));
      expect(shell.timeouts[i], const Duration(minutes: 7));
    });

    test('the display is stopped after a device verify command (A9)', () async {
      seedVerify(_deviceCommand);
      await runGreen();
      expect(log, ['start', 'stop']);
    });

    test('a verify command without -d linux runs as before, with no '
        'display (A9)', () async {
      seedVerify(_plainCommand);
      final r = await runGreen();
      expect(r.ok, isTrue, reason: r.summary);
      final i = shell.calls.indexWhere((c) => c.$2.contains(_plainCommand));
      expect(i, greaterThanOrEqualTo(0));
      expect(shell.envs[i], isNot(contains('DISPLAY')));
      expect(shell.timeouts[i], isNull);
      expect(log, isEmpty);
    });

    test('green fails with display_unavailable when the display cannot '
        'start (D14)', () async {
      seedVerify(
        _deviceCommand,
        failure: DisplayUnavailable('no Xvfb; run mise run doctor'),
      );
      final r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.data['display_unavailable'], ['no Xvfb; run mise run doctor']);
      expect(r.summary, 'display unavailable: no Xvfb; run mise run doctor');
      expect(shell.calls.where((c) => c.$2.contains(_deviceCommand)), isEmpty);
    });

    test('a failing integration test is labelled with its package-relative '
        'path', () async {
      seedVerify(_plainCommand);
      ws.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: {
            'tests':
                '\n  - file: packages/demo/integration_test/flows/x_test.dart'
                '\n    cases: ["lands"]',
            'stubs': '',
            'verify': '["true"]',
          },
        ),
      );
      ws.write('packages/demo/integration_test/flows/x_test.dart', '');
      final String events = [
        {
          'type': 'suite',
          'suite': {
            'id': 0,
            'path': '/w/packages/demo/integration_test/flows/x_test.dart',
          },
        },
        {
          'type': 'testStart',
          'test': {'id': 1, 'name': 'lands', 'suiteID': 0},
        },
        {'type': 'error', 'testID': 1, 'error': 'boom'},
        {'type': 'testDone', 'testID': 1, 'result': 'error'},
      ].map(jsonEncode).join('\n');
      shell.on((exe, args) => exe == 'flutter', ProcResult(1, events, ''));
      final r = await runGreen();
      expect(r.data['failing_tests'], [
        'integration_test/flows/x_test.dart: lands',
      ]);
    });
  });
}
