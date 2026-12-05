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

const String _kDeviceCommand =
    'cd apps/smriti && flutter test --no-pub -d linux '
    'integration_test/flows/launch_test.dart';
const String _kPlainCommand = 'cd apps/smriti && dart analyze';

void main() {
  late MockGitRepositoryInterface git;
  late Workspace ws;

  void seed(Map<String, String> fields) {
    ws = Workspace('/w', RecordingShell(), files: MemoryFileStore())
      ..write('docs/specs/topic/requirements.md', '# requirements\n')
      ..write('docs/specs/topic/plan.md', kPlan2)
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tests': '',
            'stubs': '',
            'verify': '["true"]',
            ...fields,
          },
        ),
      )
      ..write('packages/demo/pubspec.yaml', 'name: demo\n');
  }

  Future<GateResult> runGreen() async =>
      green(await StepContext.load(ws, 'topic', '01-01', git: git));

  void changes(String path) {
    when(() => git.changesSince(any()))
        .thenAnswer((_) async => right(<Change>[Change('M', path)]));
  }

  setUp(() {
    git = MockGitRepositoryInterface();
    when(() => git.findTrailerCommit(any()))
        .thenAnswer((_) async => right('redsha'));
  });

  group('the green gate of a strict step', () {
    setUp(() => seed(<String, String>{}));

    test('ignores test changes since red outside its packages, such as a '
        'merge from dev (A17)', () async {
      changes('packages/other/test/x_test.dart');
      expect((await runGreen()).data['test_edits'], isEmpty);
    });
  });

  test('(guard) the green gate of a strict step reports in-package test edits '
      'since red (A17)', () async {
    seed(<String, String>{});
    changes('packages/demo/test/answer_01_01_test.dart');
    expect((await runGreen()).data['test_edits'], <String>[
      'M packages/demo/test/answer_01_01_test.dart',
    ]);
  });

  test('the green gate of a strict step accepts test edits from a human '
      'commit after red', () async {
    seed(<String, String>{});
    when(() => git.findTrailerCommit(any())).thenAnswer((Invocation inv) async {
      final Map<String, String> trailers =
          inv.positionalArguments.single as Map<String, String>;
      return right(
        RegExp('^(${trailers['Phase']})\$').hasMatch('human')
            ? 'humansha'
            : 'redsha',
      );
    });
    when(() => git.changesSince('redsha')).thenAnswer(
      (_) async => right(<Change>[
        const Change('M', 'packages/demo/test/old_test.dart'),
      ]),
    );
    when(() => git.changesSince('humansha'))
        .thenAnswer((_) async => right(<Change>[]));
    expect((await runGreen()).data['test_edits'], isEmpty);
  });

  test('the green gate of a refactor step accepts test edits (A24)', () async {
    seed(<String, String>{'tdd': 'refactor'});
    changes('packages/demo/test/moved_test.dart');
    final GateResult r = await runGreen();
    expect(r.ok, isTrue, reason: r.summary);
    expect(r.data['test_edits'], isEmpty);
  });

  group('the verify commands of a green gate', () {
    late RecordingShell shell;
    late List<String> log;

    void seedVerify(String command, {DisplayUnavailable? failure}) {
      log = <String>[];
      shell = RecordingShell();
      ws =
          Workspace(
              '/w',
              shell,
              files: MemoryFileStore(),
              devices: DeviceRuns(
                display: () => FakeDisplay(log: log, failure: failure),
                fileTimeout: const Duration(minutes: 7),
              ),
            )
            ..write('docs/specs/topic/requirements.md', '# requirements\n')
            ..write('docs/specs/topic/plan.md', kPlan2)
            ..write(
              'docs/specs/topic/chains/01-first/01-01-a.md',
              stepFile2(
                fields: <String, String>{
                  'tests': '',
                  'stubs': '',
                  'verify': '["$command"]',
                },
              ),
            )
            ..write('packages/demo/pubspec.yaml', 'name: demo\n');
      changes('packages/other/x.dart');
    }

    test('a -d linux verify command runs with the display env and the '
        'device file timeout (A9)', () async {
      seedVerify(_kDeviceCommand);
      final GateResult r = await runGreen();
      expect(r.ok, isTrue, reason: r.summary);
      final int i = shell.calls.indexWhere(
        ((String, List<dynamic>) c) => c.$2.contains(_kDeviceCommand),
      );
      expect(i, greaterThanOrEqualTo(0));
      expect(shell.calls[i].$1, 'bash');
      expect(shell.envs[i], containsPair('DISPLAY', ':99'));
      expect(shell.timeouts[i], const Duration(minutes: 7));
    });

    test('the display is stopped after a device verify command (A9)', () async {
      seedVerify(_kDeviceCommand);
      await runGreen();
      expect(log, <String>['start', 'stop']);
    });

    test('a verify command without -d linux runs as before, with no '
        'display (A9)', () async {
      seedVerify(_kPlainCommand);
      final GateResult r = await runGreen();
      expect(r.ok, isTrue, reason: r.summary);
      final int i = shell.calls.indexWhere(
        ((String, List<dynamic>) c) => c.$2.contains(_kPlainCommand),
      );
      expect(i, greaterThanOrEqualTo(0));
      expect(shell.envs[i], isNot(contains('DISPLAY')));
      expect(shell.timeouts[i], isNull);
      expect(log, isEmpty);
    });

    test('green fails with display_unavailable when the display cannot '
        'start (D14)', () async {
      seedVerify(
        _kDeviceCommand,
        failure: DisplayUnavailable('no Xvfb; run mise run doctor'),
      );
      final GateResult r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.data['display_unavailable'], <String>[
        'no Xvfb; run mise run doctor',
      ]);
      expect(r.summary, 'display unavailable: no Xvfb; run mise run doctor');
      expect(
        shell.calls.where(
          ((String, List<dynamic>) c) => c.$2.contains(_kDeviceCommand),
        ),
        isEmpty,
      );
    });

    test('a failing integration test is labelled with its package-relative '
        'path', () async {
      seedVerify(_kPlainCommand);
      ws
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tests':
                  '\n  - file: packages/demo/integration_test/flows/x_test.dart'
                  '\n    cases: ["lands"]',
              'stubs': '',
              'verify': '["true"]',
            },
          ),
        )
        ..write('packages/demo/integration_test/flows/x_test.dart', '');
      final String events = <Map<String, Object>>[
        <String, Object>{
          'type': 'suite',
          'suite': <String, Object>{
            'id': 0,
            'path': '/w/packages/demo/integration_test/flows/x_test.dart',
          },
        },
        <String, Object>{
          'type': 'testStart',
          'test': <String, Object>{'id': 1, 'name': 'lands', 'suiteID': 0},
        },
        <String, Object>{'type': 'error', 'testID': 1, 'error': 'boom'},
        <String, Object>{'type': 'testDone', 'testID': 1, 'result': 'error'},
      ].map(jsonEncode).join('\n');
      shell.on(
        (String exe, List<String> args) => exe == 'flutter',
        ProcResult(1, events, ''),
      );
      final GateResult r = await runGreen();
      expect(r.data['failing_tests'], <String>[
        'integration_test/flows/x_test.dart: lands',
      ]);
    });
  });
}
