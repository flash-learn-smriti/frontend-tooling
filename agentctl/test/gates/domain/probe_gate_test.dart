import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/probe_gate.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_display.dart';
import '../../support/fallback_fixture.dart';
import '../../support/flutter_shell.dart';

const List<String> _kCases = <String>[
  'answers 42',
  'keeps the order',
  'rejects a negative',
];
const String _kStub = 'UnimplementedError: tdd-stub';
const String _kGetIt =
    'Bad state: GetIt: Object/factory with type DeckDao is not registered '
    'inside GetIt.\nmore';
const String _kStream = 'Bad state: Stream has already been listened to.\nmore';
const String _kMismatch = 'Expected: <1>\n  Actual: <2>\n';

void main() {
  late Fixture f;
  setUp(() async {
    f = (await Fixture.create())
      ..write('packages/demo/test/answer_01_01_test.dart', 'void main() {}\n')
      ..write(
        'packages/demo/lib/demo.dart',
        "int answer() => throw UnimplementedError('tdd-stub');\n",
      );
  });
  tearDown(() => f.dispose());

  void plan(String tdd) {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(
        fields: <String, String>{
          'tdd': tdd,
          'tests':
              '\n  - file: packages/demo/test/answer_01_01_test.dart'
              '\n    cases: [${_kCases.map((String c) => '"$c"').join(', ')}]',
        },
      ),
    );
  }

  Future<GateResult> runProbe(FlutterShell shell) async {
    final Workspace ws = Workspace(
      f.dir.path,
      shell,
      files: const IoFileStore(),
    );
    return probeRed(
      await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
    );
  }

  List<Object?> wrongReasons(GateResult r) =>
      r.data['wrong_reason']! as List<Object?>;

  String key(String c) => 'packages/demo/test/answer_01_01_test.dart: "$c"';

  test('a case whose error is test-side is a wrong reason, with its hint, '
      'and the summary lists it', () async {
    plan('strict');
    final GateResult r = await runProbe(
      FlutterShell(
        _kCases,
        failing: true,
        errors: <String, String>{
          'answers 42': _kStub,
          'keeps the order': _kGetIt,
        },
      ),
    );
    expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
    expect(wrongReasons(r), hasLength(1));
    expect(wrongReasons(r).single, <String, Object>{
      'case': key('keeps the order'),
      'kind': 'harness',
      'error':
          'Bad state: GetIt: Object/factory with type DeckDao is not '
          'registered inside GetIt.',
      'hint': 'register it in setUp',
    });
    expect(r.summary, contains(key('keeps the order')));
    expect(r.summary, contains('register it in setUp'));
  });

  test('only the test-side cases become wrong reasons, the other failing '
      'cases are ignored', () async {
    plan('strict');
    final GateResult r = await runProbe(
      FlutterShell(
        _kCases,
        failing: true,
        errors: <String, String>{
          'answers 42': _kStub,
          'keeps the order': _kGetIt,
          'rejects a negative': _kMismatch,
        },
      ),
    );
    expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
    expect(wrongReasons(r), hasLength(1));
    expect(
      wrongReasons(r).single,
      containsPair('case', key('keeps the order')),
    );
    expect(r.summary, isNot(contains(key('rejects a negative'))));
  });

  test(
    'every test-side case is listed when several fail on test setup',
    () async {
      plan('strict');
      final GateResult r = await runProbe(
        FlutterShell(
          _kCases,
          failing: true,
          errors: <String, String>{
            'answers 42': _kStub,
            'keeps the order': _kGetIt,
            'rejects a negative': _kStream,
          },
        ),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(
        wrongReasons(r)
            .map((Object? w) => (w! as Map<String, Object?>)['case']),
        <String>[key('keeps the order'), key('rejects a negative')],
      );
      expect(r.summary, contains(key('keeps the order')));
      expect(r.summary, contains(key('rejects a negative')));
    },
  );

  test(
    'a plain Expected/Actual mismatch is ignored, the probe passes',
    () async {
      plan('strict');
      final GateResult r = await runProbe(
        FlutterShell(
          _kCases,
          failing: true,
          errors: <String, String>{
            'answers 42': _kStub,
            'keeps the order': _kMismatch,
          },
        ),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(wrongReasons(r), isEmpty);
    },
  );

  test(
    'a case that dies at the tdd stub is ignored, the probe passes',
    () async {
      plan('strict');
      final GateResult r = await runProbe(
        FlutterShell(
          _kCases,
          failing: true,
          errors: <String, String>{
            'answers 42': _kStub,
            'keeps the order': _kStub,
            'rejects a negative': _kStub,
          },
        ),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(wrongReasons(r), isEmpty);
    },
  );

  test(
    'a case that passes against the probe is ignored, the probe passes',
    () async {
      plan('strict');
      final GateResult r = await runProbe(
        FlutterShell(
          _kCases,
          failing: true,
          passing: <String>{
            'answers 42',
            'keeps the order',
            'rejects a negative',
          },
        ),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(wrongReasons(r), isEmpty);
    },
  );

  test('a planned case the run does not report is ignored, the others are '
      'still judged', () async {
    plan('strict');
    final GateResult r = await runProbe(
      FlutterShell(
        <String>['answers 42', 'keeps the order'],
        failing: true,
        errors: <String, String>{'keeps the order': _kGetIt},
      ),
    );
    expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
    expect(wrongReasons(r), hasLength(1));
    expect(
      wrongReasons(r).single,
      containsPair('case', key('keeps the order')),
    );
  });

  test('the probe runs the step tests in the scratch workspace', () async {
    plan('strict');
    final FlutterShell shell = FlutterShell(_kCases, failing: true);
    await runProbe(shell);
    expect(shell.flutterCalls, isNotEmpty);
  });

  test('a characterize step is skipped: ok without running any test, even '
      'with test-side errors', () async {
    plan('characterize');
    final FlutterShell shell = FlutterShell(
      _kCases,
      failing: true,
      errors: <String, String>{'keeps the order': _kGetIt},
    );
    final GateResult r = await runProbe(shell);
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(wrongReasons(r), isEmpty);
    expect(shell.flutterCalls, isEmpty);
  });

  test("a tdd 'none' step is skipped: ok without running any test", () async {
    plan('none');
    final FlutterShell shell = FlutterShell(
      _kCases,
      failing: true,
      errors: <String, String>{'keeps the order': _kGetIt},
    );
    final GateResult r = await runProbe(shell);
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(wrongReasons(r), isEmpty);
    expect(shell.flutterCalls, isEmpty);
  });

  group('an unregistered fallback type is test-side, even when the stub '
      'fails first', () {
    const String testFile = 'packages/demo/test/answer_01_01_test.dart';
    final Map<String, String> allStubs = <String, String>{
      for (final String c in _kCases) c: _kStub,
    };

    void writeFallbackFixture(String body) {
      f
        ..write(kFallbackEventsLib, kFallbackEventsSource)
        ..write(testFile, fallbackTestSource(body));
    }

    test('a type matched by any() with no registration is a wrong reason and '
        'the summary names it', () async {
      plan('strict');
      writeFallbackFixture('verifyNever(() => bus.add(any()));');
      final GateResult r = await runProbe(
        FlutterShell(_kCases, failing: true, errors: allStubs),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(wrongReasons(r), isNotEmpty);
      expect(r.summary, contains('AnalyticsEvent'));
    });

    test(
      'the probe passes once flutter_test_config registers the type',
      () async {
        plan('strict');
        writeFallbackFixture('verifyNever(() => bus.add(any()));');
        f.write(kFallbackConfig, kFallbackConfigSource);
        final GateResult r = await runProbe(
          FlutterShell(_kCases, failing: true, errors: allStubs),
        );
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(wrongReasons(r), isEmpty);
      },
    );
  });

  group('a tool/ package is not checked for fallback types', () {
    const String testFile = 'tool/demo/test/answer_01_01_test.dart';
    final Map<String, String> allStubs = <String, String>{
      for (final String c in _kCases) c: _kStub,
    };

    test('an unregistered type matched by any() in a tool package is not a '
        'wrong reason', () async {
      f
        ..write('tool/demo/pubspec.yaml', 'name: demo\n$kFlutterPackageDeps')
        ..write(
          'tool/demo/lib/demo.dart',
          "int answer() => throw UnimplementedError('tdd-stub');\n",
        )
        ..write('tool/demo/lib/events.dart', kFallbackEventsSource)
        ..write(
          testFile,
          fallbackTestSource('verifyNever(() => bus.add(any()));'),
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tdd': 'strict',
              'packages': '[tool/demo]',
              'read': '[tool/demo/pubspec.yaml]',
              'files': '[tool/demo/lib/demo.dart]',
              'tests':
                  '\n  - file: $testFile'
                  '\n    cases: [${_kCases.map((String c) => '"$c"').join(', ')}]',
            },
          ),
        );
      final GateResult r = await runProbe(
        FlutterShell(
          _kCases,
          failing: true,
          suitePath: testFile,
          errors: allStubs,
        ),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(wrongReasons(r), isEmpty);
    });
  });

  group('the probe run is not judged when it does not compile or cannot '
      'start a display', () {
    test('a file that fails to load is skipped, so its planned cases are not '
        'wrong reasons', () async {
      plan('strict');
      final GateResult r = await runProbe(
        FlutterShell(
          <String>['loading packages/demo/test/answer_01_01_test.dart'],
          failing: true,
          errors: <String, String>{
            'loading packages/demo/test/answer_01_01_test.dart':
                'Compilation failed',
          },
        ),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(wrongReasons(r), isEmpty);
      expect(r.summary, 'no planned case fails on test setup — probe passes');
    });

    test('an integration test whose display cannot start halts the probe with '
        'display_unavailable and its reason', () async {
      f
        ..write(
          'packages/demo/integration_test/answer_01_01_test.dart',
          'void main() {}\n',
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tdd': 'strict',
              'tests':
                  '\n  - file: packages/demo/integration_test/'
                  'answer_01_01_test.dart'
                  '\n    cases: ["answers 42"]',
            },
          ),
        );
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(_kCases, failing: true),
        files: const IoFileStore(),
        devices: DeviceRuns(
          display: () => FakeDisplay(failure: DisplayUnavailable('no X')),
        ),
      );
      final GateResult r = await probeRed(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, 'display unavailable: no X');
      expect(r.data['display_unavailable'], <String>['no X']);
    });
  });
}
