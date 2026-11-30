import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/red_gate.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_display.dart';
import '../../support/flutter_shell.dart';

const _integrationTest = 'packages/demo/integration_test/a_test.dart';
const _goldenTest = 'packages/demo/test/goldens/tile_golden_test.dart';

void main() {
  late Fixture f;
  setUp(() async {
    f = await Fixture.create();
    f.write('packages/demo/test/answer_01_01_test.dart', 'void main() {}\n');
    f.write(
      'packages/demo/lib/demo.dart',
      "int answer() => throw UnimplementedError('tdd-stub');\n",
    );
  });
  tearDown(() => f.dispose());

  Future<void> declareGoldens() async {
    f.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile(id: '01-01', extra: 'goldens: [$_goldenTest]\n'),
    );
    f.write(_goldenTest, 'void main() {}\n');
    await f.git(['add', 'docs', _goldenTest]);
    await f.git(['commit', '-qm', 'goldens']);
  }

  Future<GateResult> run() async {
    final ws = Workspace(
      f.dir.path,
      FlutterShell(['answers 42'], failing: true),
      files: const IoFileStore(),
    );
    return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
  }

  test('a step with goldens needs the golden tag in its package', () async {
    await declareGoldens();
    final r = await run();
    expect(r.ok, isFalse);
    expect(r.data['golden_setup'], [
      'packages/demo/dart_test.yaml does not declare the golden tag',
    ]);
    expect(
      r.summary,
      contains('packages/demo/dart_test.yaml does not declare the golden tag'),
    );
  });

  test('a dart_test.yaml without the golden tag does not count', () async {
    await declareGoldens();
    f.write('packages/demo/dart_test.yaml', 'tags:\n  slow:\n');
    final r = await run();
    expect(r.data['golden_setup'], hasLength(1));
  });

  test('the golden tag in dart_test.yaml passes', () async {
    await declareGoldens();
    f.write(
      'packages/demo/dart_test.yaml',
      'tags:\n  golden:\n    description: alchemist goldens\n',
    );
    final r = await run();
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['golden_setup'], isEmpty);
  });

  test('a step without goldens needs no dart_test.yaml', () async {
    final r = await run();
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['golden_setup'], isEmpty);
  });

  group('every planned case fails, for the right reason', () {
    const cases = ['answers 42', 'keeps the order', 'rejects a negative'];

    Future<void> plan({String extra = '', String tdd = 'strict'}) async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: {
            'tdd': tdd,
            'tests':
                '\n  - file: packages/demo/test/answer_01_01_test.dart'
                '\n    cases: [${cases.map((c) => '"$c"').join(', ')}]',
            if (extra.isNotEmpty) 'passes_at_red': extra,
          },
        ),
      );
      await f.git(['add', 'docs']);
      await f.git(['commit', '-qm', 'plan']);
    }

    Future<GateResult> runRed({
      Set<String> passing = const {},
      Map<String, String> errors = const {},
      bool fix = false,
    }) async {
      final ws = Workspace(
        f.dir.path,
        FlutterShell(cases, failing: true, passing: passing, errors: errors),
        files: const IoFileStore(),
      );
      return red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        fix: fix,
      );
    }

    const stub = 'UnimplementedError: tdd-stub';

    test('a case that passes before any implementation is a problem', () async {
      await plan();
      final r = await runRed(passing: {'keeps the order'});
      expect(r.ok, isFalse);
      expect(
        r.summary,
        contains('1 planned case(s) pass before any implementation'),
      );
      expect(r.data['already_passing'], [
        'packages/demo/test/answer_01_01_test.dart: "keeps the order"',
      ]);
    });

    test('passes_at_red lets a named case pass', () async {
      await plan(extra: '["keeps the order"]');
      final r = await runRed(passing: {'keeps the order'});
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['already_passing'], isEmpty);
    });

    test('a case in passes_at_red may still fail', () async {
      await plan(extra: '["keeps the order"]');
      final r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('a case failing on test setup is a problem with its hint', () async {
      await plan();
      final r = await runRed(
        errors: {
          'answers 42': stub,
          'keeps the order':
              'Bad state: A test tried to use `any` on a parameter of type '
              '`Deck`, but registerFallbackValue was not called.\nmore',
        },
      );
      expect(r.ok, isFalse);
      expect(
        r.summary,
        contains('1 case(s) fail on test setup, not on the behaviour'),
      );
      final wrong = r.data['wrong_reason']! as List;
      expect(wrong, hasLength(1));
      expect(wrong.single, {
        'case': 'packages/demo/test/answer_01_01_test.dart: "keeps the order"',
        'kind': 'harness',
        'error':
            'Bad state: A test tried to use `any` on a parameter of type '
            '`Deck`, but registerFallbackValue was not called.',
        'hint': contains('flutter_test_config.dart'),
      });
    });

    test('names the error, not the framework banner above it', () async {
      await plan();
      final r = await runRed(
        errors: {
          'answers 42': stub,
          'keeps the order':
              '══╡ EXCEPTION CAUGHT BY WIDGETS LIBRARY ╞═══\n'
              'The following StateError was thrown building Dialog:\n'
              'Bad state: GetIt: Object/factory with type DeckDao is not '
              'registered inside GetIt.\nmore',
        },
      );
      expect(
        (r.data['wrong_reason']! as List).single,
        containsPair(
          'error',
          'Bad state: GetIt: Object/factory with type DeckDao is not '
              'registered inside GetIt.',
        ),
      );
    });

    test('stub and assertion failures are accepted', () async {
      await plan();
      final r = await runRed(
        errors: {
          'answers 42': stub,
          'keeps the order': 'Expected: <1>\n  Actual: <0>',
          'rejects a negative': 'No matching calls (actual calls: )',
        },
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['wrong_reason'], isEmpty);
      expect(r.data['unclassified'], isEmpty);
    });

    test('stubs a human committed for the step still count', () async {
      await plan();
      await f.git(['add', 'packages/demo']);
      await f.git([
        'commit',
        '-qm',
        'stubs by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\n'
            'Agent-Step: 01-01\nAgent-Phase: human',
      ]);
      final r = await runRed(errors: {'answers 42': stub});
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['stubs'], 1);
      expect(r.data['lib_changes'], ['packages/demo/lib/demo.dart']);
    });

    test('an unrecognised error passes and is listed as unclassified', () async {
      await plan();
      final r = await runRed(
        errors: {
          'answers 42': stub,
          'keeps the order': 'RangeError (index): Invalid value\nmore',
        },
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['unclassified'], [
        {
          'case':
              'packages/demo/test/answer_01_01_test.dart: "keeps the order"',
          'error': 'RangeError (index): Invalid value',
        },
        {
          'case':
              'packages/demo/test/answer_01_01_test.dart: "rejects a negative"',
          'error': '',
        },
      ]);
    });

    test('--fix accepts passing cases and setup errors as before', () async {
      await plan();
      final r = await runRed(
        fix: true,
        passing: {'keeps the order'},
        errors: {'answers 42': 'registerFallbackValue was not called'},
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['wrong_reason'], isEmpty);
      expect(r.data['already_passing'], hasLength(1));
    });

    test('characterize still requires every case to pass', () async {
      await plan(tdd: 'characterize');
      await f.git(['add', '.']);
      await f.git(['commit', '-qm', 'code under characterization']);
      final ws = Workspace(
        f.dir.path,
        FlutterShell(cases),
        files: const IoFileStore(),
      );
      final r = await red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['wrong_reason'], isEmpty);
    });
  });
  group('a step with an integration file', () {
    const caseName = 'desktop: a fresh install lands on Welcome (A1)';

    Future<void> plan(String tdd) async {
      f.write(_integrationTest, 'void main() {}\n');
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: {
            'tdd': tdd,
            'stubs': '',
            'tests':
                '\n  - file: $_integrationTest'
                '\n    cases: ["$caseName"]',
          },
        ),
      );
      await f.git(['add', '.']);
      await f.git(['commit', '-qm', 'plan']);
    }

    Future<GateResult> runDevice(DisplayUnavailable? failure) async {
      final ws = Workspace(
        f.dir.path,
        FlutterShell(
          [caseName],
          failing: true,
          errors: {caseName: 'Expected: <1>\n  Actual: <0>'},
          suitePath: 'integration_test/a_test.dart',
        ),
        files: const IoFileStore(),
        devices: DeviceRuns(display: () => FakeDisplay(failure: failure)),
      );
      return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
    }

    final unavailable = DisplayUnavailable(
      'Xvfb did not start (x); run mise run doctor',
    );

    test('red fails with display_unavailable when the display cannot '
        'start (D14)', () async {
      await plan('strict');
      final r = await runDevice(unavailable);
      expect(r.ok, isFalse);
      expect(r.data['display_unavailable'], [unavailable.reason]);
      expect(r.summary, 'display unavailable: ${unavailable.reason}');
    });

    test('a characterize step whose display cannot start reports '
        'display_unavailable, not characterize_failing (D14)', () async {
      await plan('characterize');
      final r = await runDevice(unavailable);
      expect(r.ok, isFalse);
      expect(r.data['display_unavailable'], [unavailable.reason]);
      expect(r.data, isNot(contains('characterize_failing')));
    });

    test("a strict step's integration case that fails on an expect counts "
        'as failing for the right reason (A7)', () async {
      await plan('strict');
      final r = await runDevice(null);
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['failing'], 1);
      expect(r.data['wrong_reason'], isEmpty);
    });
  });
}
