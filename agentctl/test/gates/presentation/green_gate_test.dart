import 'dart:convert';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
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

  Future<GateResult> runGreen() async => green(
    await StepContext.load(ws, 'topic', '01-01', git: git),
    configFiles: IoConfigFiles(ws.files),
  );

  void changes(String path) {
    when(() => git.changesSince(any()))
        .thenAnswer((_) async => right(<Change>[Change('M', path)]));
  }

  setUp(() {
    git = MockGitRepositoryInterface();
    when(() => git.findTrailerCommit(any()))
        .thenAnswer((_) async => right('redsha'));
    when(() => git.changesSince(any()))
        .thenAnswer((_) async => right(<Change>[]));
    when(() => git.trailerCommits(any()))
        .thenAnswer((_) async => right(<String>[]));
    when(() => git.trackedChanges()).thenAnswer((_) async => right(<Change>[]));
    when(() => git.untracked()).thenAnswer((_) async => right(<Change>[]));
    when(() => git.head()).thenAnswer((_) async => right('headsha'));
    when(() => git.out(any())).thenAnswer((_) async => right('basesha'));
    when(
      () => git.addedLines(
        any(),
        dirs: any(named: 'dirs'),
        where: any(named: 'where'),
      ),
    ).thenAnswer((_) async => right(<String>[]));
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
    expect((await runGreen()).data['test_edits'], isEmpty);
    verify(() => git.changesSince('humansha')).called(1);
  });

  test('the green gate of a refactor step accepts test edits (A24)', () async {
    seed(<String, String>{'tdd': 'refactor'});
    changes('packages/demo/test/moved_test.dart');
    final GateResult r = await runGreen();
    expect(r.ok, isTrue, reason: r.summary);
    expect(r.data['test_edits'], isEmpty);
  });

  test('the green gate reports a postcondition that does not hold', () async {
    seed(<String, String>{'deletes': '[lib/src/shell.dart]'});
    ws.write('packages/demo/lib/src/shell.dart', 'class Shell {}\n');
    changes('packages/demo/lib/demo.dart');
    expect(
      (await runGreen()).summary,
      contains('postconditions: deletes: lib/src/shell.dart still exists'),
    );
  });

  test('the green gate reports postconditions in data when they are the only failure', () async {
    seed(<String, String>{'deletes': '[lib/src/shell.dart]'});
    ws.write('packages/demo/lib/src/shell.dart', 'class Shell {}\n');
    changes('packages/demo/lib/demo.dart');
    final GateResult r = await runGreen();
    expect(r.data['postconditions'], isNotEmpty);
  });

  test('postconditions beside a leftover stub are named in the summary but not in data (A33)', () async {
    seed(<String, String>{'deletes': '[lib/src/shell.dart]'});
    ws
      ..write('packages/demo/lib/src/shell.dart', 'class Shell {}\n')
      ..write(
        'packages/demo/lib/stub.dart',
        "int answer() => throw UnimplementedError('tdd-stub');\n",
      );
    changes('packages/demo/lib/demo.dart');
    final GateResult r = await runGreen();
    expect(r.summary, contains('postconditions: deletes: lib/src/shell.dart'));
    expect(r.summary, contains('stubs left'));
    expect(r.data.containsKey('postconditions'), isFalse);
  });

  test(
    'an outside file beside a leftover stub is not reported in data (A33)',
    () async {
      seed(<String, String>{});
      ws.write(
        'packages/demo/lib/stub.dart',
        "int answer() => throw UnimplementedError('tdd-stub');\n",
      );
      when(() => git.trackedChanges()).thenAnswer(
        (_) async =>
            right(<Change>[const Change('M', 'packages/demo/lib/extra.dart')]),
      );
      final GateResult r = await runGreen();
      expect(r.summary, contains('stubs left'));
      expect(r.data.containsKey('outside_files'), isFalse);
    },
  );

  test(
    'the green gate fails on a lib file changed outside the step files',
    () async {
      seed(<String, String>{});
      when(() => git.trackedChanges()).thenAnswer(
        (_) async =>
            right(<Change>[const Change('M', 'packages/demo/lib/extra.dart')]),
      );
      final GateResult r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.data['outside_files'], <String>[
        'M packages/demo/lib/extra.dart',
      ]);
      expect(
        r.summary,
        'lib/ files outside files: M packages/demo/lib/extra.dart',
      );
    },
  );

  test(
    'the green gate fails on a forbidden pattern added by the implementer',
    () async {
      seed(<String, String>{'forbid': r'["print\\("]'});
      when(
        () => git.addedLines(
          any(),
          dirs: any(named: 'dirs'),
          where: any(named: 'where'),
        ),
      ).thenAnswer((_) async => right(<String>['print(1);']));
      final GateResult r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.summary, contains('1 forbid pattern(s) matched'));
    },
  );

  test(
    'the green gate fails on a test file added outside the planned tests',
    () async {
      seed(<String, String>{});
      when(() => git.trackedChanges()).thenAnswer(
        (_) async => right(<Change>[
          const Change('A', 'packages/demo/test/stray_test.dart'),
        ]),
      );
      final GateResult r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.data['outside_tests'], <String>[
        'packages/demo/test/stray_test.dart',
      ]);
    },
  );

  test(
    'a strict step with no test edits, stubs or failures is green',
    () async {
      seed(<String, String>{});
      final GateResult r = await runGreen();
      expect(r.ok, isTrue);
      expect(r.summary, 'green: planned tests and verify pass');
      expect(r.data['test_edits'], isEmpty);
      expect(r.data['stubs_left'], isEmpty);
    },
  );

  test(
    'a strict step with no red commit fails before any check runs',
    () async {
      seed(<String, String>{});
      when(() => git.findTrailerCommit(any()))
          .thenAnswer((_) async => right(null));
      final GateResult r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.summary, 'no red commit for 01-01 — run red first');
    },
  );

  test(
    'a none step lists in-package test edits that are not deletions',
    () async {
      seed(<String, String>{'tdd': 'none'});
      when(() => git.uncommitted()).thenAnswer(
        (_) async => right(<Change>[
          const Change('M', 'packages/demo/test/a_test.dart'),
          const Change('D', 'packages/demo/test/gone_test.dart'),
          const Change('M', 'packages/demo/lib/demo.dart'),
        ]),
      );
      final GateResult r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.data['test_edits'], <String>[
        'M packages/demo/test/a_test.dart',
      ]);
      expect(
        r.summary,
        'test files changed after red: M packages/demo/test/a_test.dart',
      );
    },
  );

  test('a none step ignores test edits outside its packages', () async {
    seed(<String, String>{'tdd': 'none'});
    when(() => git.uncommitted()).thenAnswer(
      (_) async =>
          right(<Change>[const Change('M', 'packages/other/test/b_test.dart')]),
    );
    final GateResult r = await runGreen();
    expect(r.data['test_edits'], isEmpty);
    expect(r.summary, isNot(contains('test files changed after red')));
  });

  test('stubs in nested lib files are listed by package path, and non-dart '
      'files are not scanned', () async {
    seed(<String, String>{});
    ws
      ..write(
        'packages/demo/lib/src/deep/stub.dart',
        "int answer() => throw UnimplementedError('tdd-stub');\n",
      )
      ..write(
        'packages/demo/lib/notes.txt',
        "int answer() => throw UnimplementedError('tdd-stub');\n",
      )
      ..write('packages/demo/lib/clean.dart', 'int one() => 1;\n');
    final GateResult r = await runGreen();
    expect(r.ok, isFalse);
    expect(r.summary, 'stubs left in packages/demo/lib/src/deep/stub.dart');
    expect(r.data['stubs_left'], <String>[
      'packages/demo/lib/src/deep/stub.dart',
    ]);
  });

  test('test edits are named before stubs when both fail the gate', () async {
    seed(<String, String>{});
    changes('packages/demo/test/answer_01_01_test.dart');
    ws.write(
      'packages/demo/lib/stub.dart',
      "int answer() => throw UnimplementedError('tdd-stub');\n",
    );
    final GateResult r = await runGreen();
    expect(
      r.summary,
      'test files changed after red: M packages/demo/test/answer_01_01_test.dart'
      '; stubs left in packages/demo/lib/stub.dart',
    );
  });

  test(
    'a verify command that exits non-zero fails the gate and is named',
    () async {
      final RecordingShell shell = RecordingShell()
        ..on(
          (String exe, List<String> args) => args.contains('false'),
          const ProcResult(1, 'boom', ''),
        );
      seed(<String, String>{'verify': '["false"]'});
      ws = Workspace('/w', shell, files: ws.files);
      final GateResult r = await runGreen();
      expect(r.ok, isFalse);
      expect(r.summary, 'verify failed: false');
      expect(r.data['verify_failed'], <String>['false']);
      expect(r.details.containsKey('verify: false'), isTrue);
    },
  );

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
      expect(shell.calls[i].$1, 'zsh');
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

  group('the errors that route a failing green gate to red-fix', () {
    late RecordingShell shell;

    const String testSide =
        "Object of type 'Sink' is not registered inside GetIt";
    const String stream = 'Stream has already been listened to.';
    const String assertion = 'Expected: <1>\n  Actual: <2>\n   Which: was <2>';
    const String loadInTestHelper =
        "• test/helpers/mocks.dart:3:5 • Undefined name 'fake'. "
        '• undefined_identifier';
    const String loadInLib =
        "• packages/demo/lib/demo.dart:1:5 • Undefined name 'fake'. "
        '• undefined_identifier';

    Map<String, Object> suite() => <String, Object>{
      'type': 'suite',
      'suite': <String, Object>{
        'id': 0,
        'path': '/w/packages/demo/test/answer_01_01_test.dart',
      },
    };

    Map<String, Object> start(int id, String name) => <String, Object>{
      'type': 'testStart',
      'test': <String, Object>{'id': id, 'name': name, 'suiteID': 0},
    };

    Map<String, Object> error(int id, String message) => <String, Object>{
      'type': 'error',
      'testID': id,
      'error': message,
    };

    Map<String, Object> done(int id, String result) => <String, Object>{
      'type': 'testDone',
      'testID': id,
      'result': result,
    };

    Future<GateResult> runWith(
      List<Map<String, Object>> events, {
      List<String> cases = const <String>['answers 42'],
      bool stubbed = false,
    }) async {
      shell = RecordingShell();
      ws = Workspace('/w', shell, files: MemoryFileStore())
        ..write('docs/specs/topic/requirements.md', '# requirements\n')
        ..write('docs/specs/topic/plan.md', kPlan2)
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tests':
                  '\n  - file: packages/demo/test/answer_01_01_test.dart'
                  '\n    cases: [${cases.map((String c) => '"$c"').join(', ')}]',
              'stubs': '',
              'verify': '["true"]',
            },
          ),
        )
        ..write('packages/demo/pubspec.yaml', 'name: demo\n')
        ..write('packages/demo/test/answer_01_01_test.dart', 'void main() {}\n')
        ..write(
          'packages/demo/lib/demo.dart',
          stubbed
              ? "int answer() => throw UnimplementedError('tdd-stub');\n"
              : 'int answer() => 42;\n',
        );
      changes('packages/other/x.dart');
      shell.on(
        (String exe, List<String> args) => exe == 'dart',
        ProcResult(1, events.map(jsonEncode).join('\n'), ''),
      );
      return runGreen();
    }

    test('a case whose first error is test-side and whose second is an '
        'assertion is not routed', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'answers 42'),
        error(1, testSide),
        error(1, assertion),
        done(1, 'failure'),
      ]);
      expect(r.ok, isFalse);
      expect(r.data['failing_errors'], isEmpty);
    });

    test('a case is routed only when every one of its errors is test-side, '
        'and keeps each of them', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'answers 42'),
        error(1, testSide),
        error(1, stream),
        done(1, 'failure'),
      ]);
      expect(r.data['failing_errors'], <String>[testSide, stream]);
    });

    test('one case with a real assertion blocks routing of the test-side '
        'case beside it', () async {
      final GateResult r = await runWith(
        <Map<String, Object>>[
          suite(),
          start(1, 'answers 42'),
          error(1, testSide),
          done(1, 'failure'),
          start(2, 'keeps the order'),
          error(2, assertion),
          done(2, 'failure'),
        ],
        cases: const <String>['answers 42', 'keeps the order'],
      );
      expect(r.data['failing_errors'], isEmpty);
    });

    test(
      'a load error in a helper under test/ is test-side and routes',
      () async {
        final GateResult r = await runWith(<Map<String, Object>>[
          suite(),
          start(1, 'loading test/helpers/mocks.dart'),
          error(1, loadInTestHelper),
          done(1, 'error'),
        ]);
        expect(r.ok, isFalse);
        expect(r.data['failing_errors'], <String>[
          'loading test/helpers/mocks.dart: $loadInTestHelper',
        ]);
      },
    );

    test('a failing test-side case is routed even when a lib file changed '
        'outside the step files', () async {
      when(() => git.trackedChanges()).thenAnswer(
        (_) async =>
            right(<Change>[const Change('M', 'packages/demo/lib/extra.dart')]),
      );
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'answers 42'),
        error(1, testSide),
        done(1, 'failure'),
      ]);
      expect(r.data['failing_errors'], <String>[testSide]);
      expect(r.data.containsKey('outside_files'), isFalse);
    });

    test('a load error in lib/ is not routed', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'loading packages/demo/lib/demo.dart'),
        error(1, loadInLib),
        done(1, 'error'),
      ]);
      expect(r.ok, isFalse);
      expect(r.data['failing_errors'], isEmpty);
    });

    test('a test-side load error with stubs left is not auto-routed', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'loading test/helpers/mocks.dart'),
        error(1, loadInTestHelper),
        done(1, 'error'),
      ], stubbed: true);
      expect(r.summary, contains('stubs left'));
      expect(r.data['failing_errors'], isEmpty);
    });

    test(
      'a test-side failing case with stubs left is not auto-routed',
      () async {
        final GateResult r = await runWith(<Map<String, Object>>[
          suite(),
          start(1, 'answers 42'),
          error(1, testSide),
          done(1, 'failure'),
        ], stubbed: true);
        expect(r.summary, contains('stubs left'));
        expect(r.data['failing_errors'], isEmpty);
      },
    );

    test('a failing tearDownAll whose timeout has a runTearDowns frame is '
        'routed as test-side', () async {
      const String timeout =
          'TimeoutException after 0:00:30.000000: Test timed out after 30 seconds.\n'
          'package:test_api/src/backend/invoker.dart 296:30  Invoker.runTearDowns.<fn>';
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, '(tearDownAll)'),
        error(1, timeout),
        done(1, 'error'),
      ]);
      expect(r.data['failing_errors'], <String>[timeout]);
    });

    test('a failing planned case is labelled by its package path and counted '
        'in the summary', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'answers 42'),
        error(1, assertion),
        done(1, 'failure'),
      ]);
      expect(r.summary, '1 planned test(s) fail');
      expect(r.data['failing_tests'], <String>[
        'test/answer_01_01_test.dart: answers 42',
      ]);
    });

    test('a repeated test-side error is listed once', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'answers 42'),
        error(1, testSide),
        error(1, testSide),
        done(1, 'failure'),
      ]);
      expect(r.data['failing_errors'], <String>[testSide]);
    });

    test('a load error marks the package tests as not compiling', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, 'loading test/helpers/mocks.dart'),
        error(1, loadInTestHelper),
        done(1, 'error'),
      ]);
      expect(r.summary, contains('packages/demo: tests do not compile'));
      expect(r.details.containsKey('packages/demo.load_errors'), isTrue);
    });

    test('a failing tearDownAll whose only error is a bare body timeout is '
        'not routed', () async {
      final GateResult r = await runWith(<Map<String, Object>>[
        suite(),
        start(1, '(tearDownAll)'),
        error(
          1,
          'TimeoutException after 0:00:30.000000: Test timed out after 30 seconds.',
        ),
        done(1, 'error'),
      ]);
      expect(r.ok, isFalse);
      expect(r.data['failing_errors'], isEmpty);
    });
  });
}
