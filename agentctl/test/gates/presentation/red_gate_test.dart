import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/red_gate.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/fake_display.dart';
import '../../support/fallback_fixture.dart';
import '../../support/flutter_shell.dart';

const String _kIntegrationTest = 'packages/demo/integration_test/a_test.dart';
const String _kGoldenTest = 'packages/demo/test/goldens/tile_golden_test.dart';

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

  Future<void> declareGoldens() async {
    f
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile(id: '01-01', extra: 'goldens: [$_kGoldenTest]\n'),
      )
      ..write(_kGoldenTest, 'void main() {}\n');
    await f.git(<String>['add', 'docs', _kGoldenTest]);
    await f.git(<String>['commit', '-qm', 'goldens']);
  }

  Future<GateResult> run() async {
    final Workspace ws = Workspace(
      f.dir.path,
      FlutterShell(<String>['answers 42'], failing: true),
      files: const IoFileStore(),
    );
    return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
  }

  test('a step with goldens needs the golden tag in its package', () async {
    await declareGoldens();
    final GateResult r = await run();
    expect(r.ok, isFalse);
    expect(r.data['golden_setup'], <String>[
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
    final GateResult r = await run();
    expect(r.data['golden_setup'], hasLength(1));
  });

  test('the golden tag in dart_test.yaml passes', () async {
    await declareGoldens();
    f.write(
      'packages/demo/dart_test.yaml',
      'tags:\n  golden:\n    description: alchemist goldens\n',
    );
    final GateResult r = await run();
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['golden_setup'], isEmpty);
  });

  test('a step without goldens needs no dart_test.yaml', () async {
    final GateResult r = await run();
    expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    expect(r.data['golden_setup'], isEmpty);
  });

  group('every planned case fails, for the right reason', () {
    const List<String> cases = <String>[
      'answers 42',
      'keeps the order',
      'rejects a negative',
    ];

    Future<void> plan({String extra = '', String tdd = 'strict'}) async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tdd': tdd,
            'tests':
                '\n  - file: packages/demo/test/answer_01_01_test.dart'
                '\n    cases: [${cases.map((String c) => '"$c"').join(', ')}]',
            if (extra.isNotEmpty) 'passes_at_red': extra,
          },
        ),
      );
      await f.git(<String>['add', 'docs']);
      await f.git(<String>['commit', '-qm', 'plan']);
    }

    Future<GateResult> runRed({
      Set<String> passing = const <String>{},
      Map<String, String> errors = const <String, String>{},
      bool fix = false,
    }) async {
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(cases, failing: true, passing: passing, errors: errors),
        files: const IoFileStore(),
      );
      return red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        fix: fix,
      );
    }

    const String stub = 'UnimplementedError: tdd-stub';

    test('a case that passes before any implementation is a problem', () async {
      await plan();
      final GateResult r = await runRed(passing: <String>{'keeps the order'});
      expect(r.ok, isFalse);
      expect(
        r.summary,
        contains('1 planned case(s) pass before any implementation'),
      );
      expect(r.data['already_passing'], <String>[
        'packages/demo/test/answer_01_01_test.dart: "keeps the order"',
      ]);
    });

    test('passes_at_red lets a named case pass', () async {
      await plan(extra: '["keeps the order"]');
      final GateResult r = await runRed(passing: <String>{'keeps the order'});
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['already_passing'], isEmpty);
    });

    test('a case in passes_at_red may still fail', () async {
      await plan(extra: '["keeps the order"]');
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('a case failing on test setup is a problem with its hint', () async {
      await plan();
      final GateResult r = await runRed(
        errors: <String, String>{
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
      final List<Object?> wrong = r.data['wrong_reason']! as List<Object?>;
      expect(wrong, hasLength(1));
      expect(wrong.single, <String, Object>{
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
      final GateResult r = await runRed(
        errors: <String, String>{
          'answers 42': stub,
          'keeps the order':
              '══╡ EXCEPTION CAUGHT BY WIDGETS LIBRARY ╞═══\n'
              'The following StateError was thrown building Dialog:\n'
              'Bad state: GetIt: Object/factory with type DeckDao is not '
              'registered inside GetIt.\nmore',
        },
      );
      expect(
        (r.data['wrong_reason']! as List<Object?>).single,
        containsPair(
          'error',
          'Bad state: GetIt: Object/factory with type DeckDao is not '
              'registered inside GetIt.',
        ),
      );
    });

    test('test-side signatures fail the case as wrong reason', () async {
      await plan();
      const Map<String, String> signatures = <String, String>{
        'pumpAndSettle timed out': 'pumpAndSettle timed out\nmore',
        'A SemanticsHandle was active at the end of the test.':
            'A SemanticsHandle was active at the end of the test.\nmore',
        'Bad state: Stream has already been listened to.':
            'Bad state: Stream has already been listened to.\nmore',
        'Bad state: Type DeckBloc is already registered inside GetIt.': 'Bad state: Type DeckBloc is already registered inside GetIt.\nmore',
        'No matching calls with a [VERIFIED] call':
            'No matching calls.\nAll calls:\n  repo.fetch(1) [VERIFIED]',
      };
      for (final MapEntry<String, String> s in signatures.entries) {
        final GateResult r = await runRed(
          errors: <String, String>{
            'answers 42': stub,
            'keeps the order': s.value,
          },
        );
        expect(r.ok, isFalse, reason: s.key);
        final List<Object?> wrong = r.data['wrong_reason']! as List<Object?>;
        expect(wrong, hasLength(1), reason: s.key);
        expect(wrong.single, containsPair('kind', 'harness'), reason: s.key);
      }
    });

    test('stub and assertion failures are accepted', () async {
      await plan();
      final GateResult r = await runRed(
        errors: <String, String>{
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
      await f.git(<String>['add', 'packages/demo']);
      await f.git(<String>[
        'commit',
        '-qm',
        'stubs by hand\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
      ]);
      final GateResult r = await runRed(
        errors: <String, String>{'answers 42': stub},
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['stubs'], 1);
      expect(r.data['lib_changes'], <String>['packages/demo/lib/demo.dart']);
    });

    test('an unrecognised error passes and is listed as unclassified', () async {
      await plan();
      final GateResult r = await runRed(
        errors: <String, String>{
          'answers 42': stub,
          'keeps the order': 'RangeError (index): Invalid value\nmore',
        },
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['unclassified'], <Map<String, String>>[
        <String, String>{
          'case':
              'packages/demo/test/answer_01_01_test.dart: "keeps the order"',
          'error': 'RangeError (index): Invalid value',
        },
        <String, String>{
          'case':
              'packages/demo/test/answer_01_01_test.dart: "rejects a negative"',
          'error': '',
        },
      ]);
    });

    test('--fix accepts passing cases and setup errors as before', () async {
      await plan();
      final GateResult r = await runRed(
        fix: true,
        passing: <String>{'keeps the order'},
        errors: <String, String>{
          'answers 42': 'registerFallbackValue was not called',
        },
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['wrong_reason'], isEmpty);
      expect(r.data['already_passing'], hasLength(1));
    });

    test('characterize still requires every case to pass', () async {
      await plan(tdd: 'characterize');
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-qm', 'code under characterization']);
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(cases),
        files: const IoFileStore(),
      );
      final GateResult r = await red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['wrong_reason'], isEmpty);
    });
  });
  group('tautological cases are reported as wrong reason', () {
    const String caseName = 'keeps the order';
    const String caseFile = 'packages/demo/test/answer_01_01_test.dart';
    const String stub = 'UnimplementedError: tdd-stub';

    Future<GateResult> redWithBody(String body, String error) async {
      f
        ..write(
          caseFile,
          "void main() {\n  test('$caseName', () {\n    $body\n  });\n}\n",
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tests':
                  '\n  - file: $caseFile'
                  '\n    cases: ["$caseName"]',
            },
          ),
        );
      await f.git(<String>['add', 'docs']);
      await f.git(<String>['commit', '-qm', 'plan', '--allow-empty']);
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>[caseName],
          failing: true,
          errors: <String, String>{caseName: error},
        ),
        files: const IoFileStore(),
      );
      return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
    }

    test(
      'an assertion that never touches the subject is a tautology',
      () async {
        final GateResult r = await redWithBody(
          'expect(1 + 1, 3);',
          'Expected: <3>\n  Actual: <2>',
        );
        expect(r.ok, isFalse);
        final List<Object?> wrong = r.data['wrong_reason']! as List<Object?>;
        expect(wrong, hasLength(1));
        expect(wrong.single, <String, Object>{
          'case': '$caseFile: "$caseName"',
          'kind': 'tautology',
          'error': 'Expected: <3>',
          'hint': isNotEmpty,
        });
      },
    );

    test(
      'two calls of the subject with the same text are a tautology',
      () async {
        for (final String error in <String>[
          stub,
          'Expected: <1>\n  Actual: <0>',
        ]) {
          final GateResult r = await redWithBody(
            'expect(answer(7), answer(7));',
            error,
          );
          final List<Object?> wrong = r.data['wrong_reason']! as List<Object?>;
          expect(wrong, hasLength(1), reason: error);
          expect(
            wrong.single,
            containsPair('kind', 'tautology'),
            reason: error,
          );
          expect(
            wrong.single,
            containsPair('case', '$caseFile: "$caseName"'),
            reason: error,
          );
        }
      },
    );

    test(
      'a stub throw from a body that calls the subject is not reported',
      () async {
        final GateResult r = await redWithBody('expect(answer(7), 42);', stub);
        expect(r.data['wrong_reason'], isEmpty);
        expect(r.data['unclassified'], isEmpty);
      },
    );

    test(
      'an assertion on a value the subject produced is not reported',
      () async {
        final GateResult r = await redWithBody(
          'expect(answer(7), 42);',
          'Expected: <42>\n  Actual: <7>',
        );
        expect(r.data['wrong_reason'], isEmpty);
        expect(r.data['unclassified'], isEmpty);
      },
    );

    test(
      'a stub throw is never a tautology, even without the subject',
      () async {
        final GateResult r = await redWithBody('expect(1 + 1, 2);', stub);
        expect(r.data['wrong_reason'], isEmpty);
      },
    );

    test('a harness failure stays a harness entry, not a tautology', () async {
      final GateResult r = await redWithBody(
        'expect(1 + 1, 3);',
        'Bad state: A test tried to use `any` on a parameter of type '
            '`Deck`, but registerFallbackValue was not called.\nmore',
      );
      final List<Object?> wrong = r.data['wrong_reason']! as List<Object?>;
      expect(wrong, hasLength(1));
      expect(wrong.single, containsPair('kind', 'harness'));
    });
  });

  group('touched test files pass the analyzer with the verify flags', () {
    const String stub = 'UnimplementedError: tdd-stub';
    const String unusedImport =
        '  info - packages/demo/test/answer_01_01_test.dart:1:8 - '
        "Unused import: 'dart:math'. Try removing the import directive. - "
        'unused_import';
    const String fakeMissingMember =
        '  error - packages/demo/test/support/fake_repo.dart:9:7 - '
        "The non-abstract class 'FakeRepo' is missing implementations for "
        "'Repo.save'. - non_abstract_class_inherits_abstract_member";

    late FlutterShell shell;

    Future<void> plan() async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tests':
                '\n  - file: packages/demo/test/answer_01_01_test.dart'
                '\n    cases: ["answers 42"]',
            'verify': '["cd packages/demo && dart analyze --fatal-infos"]',
          },
        ),
      );
      await f.git(<String>['add', 'docs']);
      await f.git(<String>['commit', '-qm', 'plan']);
    }

    Future<GateResult> runRed({
      List<String> analyzer = const <String>[],
      bool fixesAnalyzer = false,
      bool fix = false,
    }) async {
      shell = FlutterShell(
        <String>['answers 42'],
        failing: true,
        errors: <String, String>{'answers 42': stub},
        analyzer: analyzer,
        fixesAnalyzer: fixesAnalyzer,
      );
      final Workspace ws = Workspace(
        f.dir.path,
        shell,
        files: const IoFileStore(),
      );
      return red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        fix: fix,
      );
    }

    List<String> analyzedArgs() => <String>[
      for (final List<String> call in shell.analyzeCalls) ...call,
    ];

    test('an unused import in a touched test file fails red', () async {
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        "import 'dart:math';\n\nvoid main() {}\n",
      );
      await plan();
      final GateResult r = await runRed(analyzer: <String>[unusedImport]);
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('unused_import'));
      expect(r.summary, contains('answer_01_01_test.dart:1'));
      expect(analyzedArgs(), contains('--fatal-infos'));
    });

    test(
      'a clean touched test file passes and no lib file is analyzed',
      () async {
        await plan();
        final GateResult r = await runRed();
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        final List<String> args = analyzedArgs();
        expect(args, contains('--fatal-infos'));
        expect(
          args.any((String a) => a.endsWith('answer_01_01_test.dart')),
          isTrue,
        );
        expect(args.any((String a) => a.contains('lib/')), isFalse);
      },
    );

    test('an unused import in a touched test-support file fails red', () async {
      f.write(
        'packages/demo/test/support/fake_repo.dart',
        "import 'dart:math';\n\nclass FakeRepo {}\n",
      );
      await plan();
      final GateResult r = await runRed(
        analyzer: <String>[
          unusedImport.replaceFirst(
            'answer_01_01_test.dart',
            'support/fake_repo.dart',
          ),
        ],
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('fake_repo.dart:1'));
      expect(r.summary, contains('unused_import'));
    });

    test('a hand-written fake outside the red diff that no longer compiles '
        'fails red', () async {
      f.write(
        'packages/demo/test/support/fake_repo.dart',
        'class FakeRepo implements Repo {}\n',
      );
      await f.git(<String>['add', 'packages/demo/test/support/fake_repo.dart']);
      await f.git(<String>['commit', '-qm', 'fake']);
      await plan();
      final GateResult r = await runRed(analyzer: <String>[fakeMissingMember]);
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(
        r.summary,
        contains('non_abstract_class_inherits_abstract_member'),
      );
      expect(r.summary, contains('fake_repo.dart:9'));
    });

    test('analyzer findings fail red even under --fix', () async {
      await plan();
      final GateResult r = await runRed(
        fix: true,
        analyzer: <String>[unusedImport],
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('unused_import'));
    });

    test('dart fix runs before the analyzer, so fixable infos are not '
        'reported', () async {
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        "import 'dart:math';\n\nvoid main() {}\n",
      );
      await plan();
      final GateResult r = await runRed(
        analyzer: <String>[unusedImport],
        fixesAnalyzer: true,
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(shell.dartFixCalls, isNotEmpty);
      expect(shell.dartFixCalls.single, contains('--apply'));
      expect(
        shell.order.indexOf('fix'),
        lessThan(shell.order.indexOf('analyze')),
      );
    });
    test(
      'an unused import returns its diagnostic in data, not a ruling',
      () async {
        f.write(
          'packages/demo/test/answer_01_01_test.dart',
          "import 'dart:math';\n\nvoid main() {}\n",
        );
        await plan();
        final GateResult r = await runRed(analyzer: <String>[unusedImport]);
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        expect(r.summary, contains('analyzer finding(s) in test files'));
        expect(r.data['analyzer'], <String>[
          'packages/demo/test/answer_01_01_test.dart:1 unused_import',
        ]);
        expect(r.data['wrong_reason'], isEmpty);
        expect(r.data['unclassified'], isEmpty);
      },
    );

    test('a fake missing a member returns the diagnostic', () async {
      f.write(
        'packages/demo/test/support/fake_repo.dart',
        'class FakeRepo implements Repo {}\n',
      );
      await f.git(<String>['add', 'packages/demo/test/support/fake_repo.dart']);
      await f.git(<String>['commit', '-qm', 'fake']);
      await plan();
      final GateResult r = await runRed(analyzer: <String>[fakeMissingMember]);
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.data['analyzer'], <String>[
        'packages/demo/test/support/fake_repo.dart:9 non_abstract_class_inherits_abstract_member',
      ]);
      expect(r.data['wrong_reason'], isEmpty);
      expect(r.data['unclassified'], isEmpty);
    });
  });

  group(
    'the whole test tree passes the analyzer after the stubs are written',
    () {
      const String fake = 'packages/demo/test/support/fake_repo.dart';
      const String fakeMissingMember =
          '  error - packages/demo/test/support/fake_repo.dart:9:7 - '
          "The non-abstract class 'FakeRepo' is missing implementations for "
          "'Repo.save'. - non_abstract_class_inherits_abstract_member";
      const String libDiagnostic =
          '  error - packages/demo/lib/demo.dart:1:1 - '
          "Undefined name 'answer'. - undefined_identifier";

      late FlutterShell shell;

      Future<void> plan() async {
        f
          ..write(fake, 'class FakeRepo implements Repo {}\n')
          ..write(
            'docs/specs/topic/chains/01-first/01-01-a.md',
            stepFile2(
              fields: <String, String>{
                'tests':
                    '\n  - file: packages/demo/test/answer_01_01_test.dart'
                    '\n    cases: ["answers 42"]',
                'verify': '["cd packages/demo && dart analyze --fatal-infos"]',
              },
            ),
          );
        await f.git(<String>['add', 'docs', fake]);
        await f.git(<String>['commit', '-qm', 'plan']);
      }

      Future<GateResult> runRed({
        List<String> analyzer = const <String>[],
      }) async {
        shell = FlutterShell(
          <String>['answers 42'],
          failing: true,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
          },
          analyzer: analyzer,
        );
        final Workspace ws = Workspace(
          f.dir.path,
          shell,
          files: const IoFileStore(),
        );
        return red(
          await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
        );
      }

      List<String> analyzedArgs() => <String>[
        for (final List<String> call in shell.analyzeCalls) ...call,
      ];

      test('an untouched test-support file is analyzed with the touched files '
          'and a clean tree passes', () async {
        await plan();
        final GateResult r = await runRed();
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(analyzedArgs(), contains(fake));
        expect(
          analyzedArgs(),
          contains('packages/demo/test/answer_01_01_test.dart'),
        );
      });

      test('a stub that breaks an untouched hand-written fake fails red with '
          'the diagnostic', () async {
        await plan();
        final GateResult r = await runRed(
          analyzer: <String>[fakeMissingMember],
        );
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        expect(
          r.summary,
          contains('non_abstract_class_inherits_abstract_member'),
        );
        expect(r.summary, contains('fake_repo.dart:9'));
        expect(r.data['analyzer'], hasLength(1));
      });

      test('a diagnostic outside test/ does not count toward the analyzer '
          'check', () async {
        await plan();
        final GateResult r = await runRed(analyzer: <String>[libDiagnostic]);
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(r.data['analyzer'], isEmpty);
      });
    },
  );

  group("dart fix and format touch only the step's test files", () {
    const String untouched = 'packages/demo/test/untouched_test.dart';
    late FlutterShell recorded;

    Future<void> plan() async {
      f
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tests':
                  '\n  - file: packages/demo/test/answer_01_01_test.dart'
                  '\n    cases: ["answers 42"]',
              'verify': '["cd packages/demo && dart analyze --fatal-infos"]',
            },
          ),
        )
        ..write(untouched, "import 'dart:math';\n\nvoid main() {}\n");
      await f.git(<String>['add', 'docs', untouched]);
      await f.git(<String>['commit', '-qm', 'plan']);
    }

    Future<GateResult> runRed() async {
      final FlutterShell shell = FlutterShell(
        <String>['answers 42'],
        failing: true,
        errors: <String, String>{'answers 42': 'UnimplementedError: tdd-stub'},
        fixesAnalyzer: true,
      );
      final Workspace ws = Workspace(
        f.dir.path,
        shell,
        files: const IoFileStore(),
      );
      final GateResult r = await red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      );
      recorded = shell;
      return r;
    }

    List<String> argsOf(List<List<String>> calls) => <String>[
      for (final List<String> call in calls) ...call,
    ];

    test('dart fix receives the touched file and not an untouched committed '
        'test file', () async {
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        "import 'dart:math';\n\nvoid main() {}\n",
      );
      await plan();
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      final List<String> fixed = argsOf(recorded.dartFixCalls);
      expect(
        fixed.any((String a) => a.endsWith('answer_01_01_test.dart')),
        isTrue,
      );
      expect(
        fixed.any((String a) => a.endsWith('untouched_test.dart')),
        isFalse,
        reason: 'dart fix must not rewrite a committed test outside the diff',
      );
    });

    test('dart format receives the touched file and not an untouched committed '
        'test file', () async {
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        "import 'dart:math';\n\nvoid main() {}\n",
      );
      await plan();
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      final List<String> formatted = argsOf(recorded.formatCalls);
      expect(
        formatted.any((String a) => a.endsWith('answer_01_01_test.dart')),
        isTrue,
      );
      expect(
        formatted.any((String a) => a.endsWith('untouched_test.dart')),
        isFalse,
        reason:
            'dart format must not rewrite a committed test outside the diff',
      );
    });

    test(
      'a red diff that touches no test file runs no dart fix or format',
      () async {
        f
          ..write(
            'packages/demo/test/answer_01_01_test.dart',
            'void main() {}\n',
          )
          ..write(untouched, "import 'dart:math';\n\nvoid main() {}\n");
        await plan();
        await f.git(<String>[
          'add',
          'packages/demo/test/answer_01_01_test.dart',
          untouched,
        ]);
        await f.git(<String>['commit', '-qm', 'committed tests']);
        final GateResult r = await runRed();
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(
          argsOf(recorded.dartFixCalls)
              .where((String a) => a.contains('/test/')),
          isEmpty,
          reason: 'no test file is in the diff, so none may be rewritten',
        );
        expect(
          argsOf(recorded.formatCalls)
              .where((String a) => a.contains('/test/')),
          isEmpty,
        );
      },
    );

    test('dart fix and format also receive a touched lib stub file', () async {
      f
        ..write(
          'packages/demo/test/answer_01_01_test.dart',
          "import 'dart:math';\n\nvoid main() {}\n",
        )
        ..write(
          'packages/demo/lib/src/answer.dart',
          "import 'dart:math';\n\nint answer() => throw UnimplementedError();\n",
        );
      await plan();
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(
        argsOf(recorded.dartFixCalls)
            .any((String a) => a.endsWith('lib/src/answer.dart')),
        isTrue,
      );
      expect(
        argsOf(recorded.formatCalls)
            .any((String a) => a.endsWith('lib/src/answer.dart')),
        isTrue,
      );
      expect(
        argsOf(recorded.dartFixCalls)
            .any((String a) => a.endsWith('untouched_test.dart')),
        isFalse,
      );
    });

    test('fix, then format, then analyze, in that order', () async {
      f.write(
        'packages/demo/test/answer_01_01_test.dart',
        "import 'dart:math';\n\nvoid main() {}\n",
      );
      await plan();
      await runRed();
      expect(recorded.order.first, 'fix');
      expect(
        recorded.order.indexOf('format'),
        allOf(
          greaterThan(recorded.order.indexOf('fix')),
          lessThan(recorded.order.indexOf('analyze')),
        ),
      );
    });
  });

  group('a step with an integration file', () {
    const String caseName = 'desktop: a fresh install lands on Welcome (A1)';

    Future<void> plan(String tdd) async {
      f
        ..write(_kIntegrationTest, 'void main() {}\n')
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tdd': tdd,
              'stubs': '',
              'tests':
                  '\n  - file: $_kIntegrationTest'
                  '\n    cases: ["$caseName"]',
            },
          ),
        );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-qm', 'plan']);
    }

    Future<GateResult> runDevice(DisplayUnavailable? failure) async {
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>[caseName],
          failing: true,
          errors: <String, String>{caseName: 'Expected: <1>\n  Actual: <0>'},
          suitePath: 'integration_test/a_test.dart',
        ),
        files: const IoFileStore(),
        devices: DeviceRuns(display: () => FakeDisplay(failure: failure)),
      );
      return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
    }

    final DisplayUnavailable unavailable = DisplayUnavailable(
      'Xvfb did not start (x); run mise run doctor',
    );

    test('red fails with display_unavailable when the display cannot '
        'start (D14)', () async {
      await plan('strict');
      final GateResult r = await runDevice(unavailable);
      expect(r.ok, isFalse);
      expect(r.data['display_unavailable'], <String>[unavailable.reason]);
      expect(r.summary, 'display unavailable: ${unavailable.reason}');
    });

    test('characterize step with no display reports '
        'display_unavailable, not characterize_failing (D14)', () async {
      await plan('characterize');
      final GateResult r = await runDevice(unavailable);
      expect(r.ok, isFalse);
      expect(r.data['display_unavailable'], <String>[unavailable.reason]);
      expect(r.data, isNot(contains('characterize_failing')));
    });

    test('characterize: a failing planned integration case is expected, '
        'not a finding (G6)', () async {
      await plan('characterize');
      final GateResult r = await runDevice(null);
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['characterize_failing'], isEmpty);
      expect(r.data['missing_cases'], isEmpty);
    });

    test("a strict step's integration case that fails on an expect counts "
        'as failing for the right reason (A7)', () async {
      await plan('strict');
      final GateResult r = await runDevice(null);
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['failing'], 1);
      expect(r.data['wrong_reason'], isEmpty);
    });
  });

  group('a symbol the step deletes is no longer named by test code', () {
    const String harness = 'packages/demo_app/test/harness/intent_harness.dart';
    const String integration = 'packages/demo_app/integration_test/a_test.dart';
    const String ownTest = 'packages/demo/test/answer_01_01_test.dart';
    const String deleteBody =
        '## Goal\n\nSomething.\n\n## Do\n\n'
        '- Delete `OldIntent` in packages/demo/lib/demo.dart.\n\n'
        "## Don't\n\n- Don't do the other thing.\n";

    setUp(() async {
      f
        ..write(
          'pubspec.yaml',
          'workspace:\n  - packages/demo\n  - packages/demo_app\n',
        )
        ..write(
          'packages/demo_app/pubspec.yaml',
          'name: demo_app\nversion: 0.1.0\n'
              'dependencies:\n  demo:\n    path: ../demo\n',
        )
        ..write(
          'packages/demo_app/lib/app.dart',
          "import 'package:demo/demo.dart';\n\nint app() => 0;\n",
        )
        ..write(harness, _harnessNaming('OldIntent'));
    });

    Future<void> plan({String body = deleteBody, String stubs = ''}) async {
      f.write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'stubs': stubs.isEmpty ? '' : '|\n  $stubs',
            'tests':
                '\n  - file: packages/demo/test/answer_01_01_test.dart'
                '\n    cases: ["answers 42"]',
          },
          body: body,
        ),
      );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-qm', 'plan']);
    }

    Future<GateResult> runRed() async {
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['answers 42'],
          failing: true,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
          },
        ),
        files: const IoFileStore(),
      );
      return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
    }

    test('a harness in a dependant package that still names the deleted '
        'class fails red with its file and line', () async {
      await plan();
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('$harness:3'));
      expect(r.summary, contains('OldIntent'));
      expect(r.data['deleted_symbol_refs'], <String>['$harness:3 OldIntent']);
    });

    test(
      'the same harness passes red once it no longer names the class',
      () async {
        await plan();
        f.write(harness, _harnessNaming('Object'));
        final GateResult r = await runRed();
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      },
    );

    test('an integration_test of a dependant package that names the deleted '
        'class fails red', () async {
      await plan();
      f.write(integration, 'Object main() => OldIntent();\n');
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('$integration:1'));
    });

    test("a step package's own test file that names the deleted class "
        'fails red', () async {
      await plan();
      f.write(
        ownTest,
        "import 'package:demo/demo.dart';\n\nvoid main() => OldIntent();\n",
      );
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('$ownTest:3'));
    });

    test('a reference in a dependant lib file is not a red problem', () async {
      await plan();
      f
        ..write(harness, _harnessNaming('Object'))
        ..write(
          'packages/demo_app/lib/app.dart',
          "import 'package:demo/demo.dart';\n\nObject app() => OldIntent();\n",
        );
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('only whole-word matches of the deleted class count', () async {
      await plan();
      f.write(harness, _harnessNaming('OldIntentView'));
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('a Rename bullet still names its old class in a harness, so red '
        'fails with the harness file and line', () async {
      await plan(
        body:
            '## Goal\n\nSomething.\n\n## Do\n\n'
            '- Rename `OldIntent` to `NewIntent` in packages/demo/lib/demo.dart.\n',
      );
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('$harness:3'));
    });

    test('a class the step re-signs in its stubs is not gated, so a harness '
        'naming it still passes red', () async {
      await plan(
        body: '## Goal\n\nSomething.\n\n## Do\n\n- Add `OldIntent`.\n',
        stubs: 'class OldIntent {}',
      );
      f.write(
        'packages/demo/lib/demo.dart',
        'class OldIntent {}\n'
            "int answer() => throw UnimplementedError('tdd-stub');\n",
      );
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.data['deleted_symbol_refs'], isEmpty);
    });

    test('a harness in a second-level dependant that still names the deleted '
        'class fails red', () async {
      await plan();
      f
        ..write(
          'pubspec.yaml',
          'workspace:\n  - packages/demo\n  - packages/demo_app\n'
              '  - packages/demo_top\n',
        )
        ..write(
          'packages/demo_top/pubspec.yaml',
          'name: demo_top\nversion: 0.1.0\n'
              'dependencies:\n  demo_app:\n    path: ../demo_app\n',
        )
        ..write(
          'packages/demo_top/test/top/top_harness.dart',
          _harnessNaming('OldIntent'),
        );
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(
        r.summary,
        contains('packages/demo_top/test/top/top_harness.dart:3'),
      );
    });

    test('a symbol the step does not delete is not searched for', () async {
      await plan(body: '## Goal\n\nSomething.\n\n## Do\n\n- A thing.\n');
      final GateResult r = await runRed();
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
    });

    test('a listed harness the test-writer did not edit fails red even when '
        'the analyzer is clean', () async {
      await plan();
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains(harness));
      expect(r.data['analyzer'], isEmpty);
    });
  });

  group('every any() and captureAny() matches a registered fallback type', () {
    const String testFile = 'packages/demo/test/answer_01_01_test.dart';

    Future<void> plan(String testSource) async {
      f
        ..write(kFallbackEventsLib, kFallbackEventsSource)
        ..write(testFile, testSource)
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tests': '\n  - file: $testFile\n    cases: ["answers 42"]',
            },
          ),
        );
      await f.git(<String>['add', 'docs', kFallbackEventsLib]);
      await f.git(<String>['commit', '-qm', 'plan']);
    }

    Future<GateResult> runRed() async {
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['answers 42'],
          failing: true,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
          },
        ),
        files: const IoFileStore(),
      );
      return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
    }

    test(
      'an unregistered type matched by any() fails red naming the type',
      () async {
        await plan(
          fallbackTestSource(
            "verifyNever(() => bus.add(any()), reason: 'setup');",
          ),
        );
        final GateResult r = await runRed();
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        expect(r.summary, contains('AnalyticsEvent'));
        expect(r.summary, contains('answer_01_01_test.dart:16'));
        expect(
          r.summary,
          contains('registerFallbackValue(<AnalyticsEvent value>)'),
        );
        expect(r.summary, contains('flutter_test_config.dart'));
      },
    );

    test('an unregistered type matched by captureAny() fails red', () async {
      await plan(fallbackTestSource('bus.add(captureAny());'));
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('AnalyticsEvent'));
      expect(r.summary, contains('answer_01_01_test.dart:16'));
    });

    test('an unregistered type matched by any(named: ...) fails red', () async {
      await plan(fallbackTestSource("bus.find(event: any(named: 'event'));"));
      final GateResult r = await runRed();
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('AnalyticsEvent'));
      expect(r.summary, contains('answer_01_01_test.dart:16'));
    });

    test(
      'a nullable type and a mocktail default type need no registration',
      () async {
        await plan(
          fallbackTestSource(
            "verifyNever(() => bus.maybe(any()), reason: 'setup');\n"
            "  verifyNever(() => bus.setLabel(any()), reason: 'setup');",
          ),
        );
        final GateResult r = await runRed();
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      },
    );

    test(
      'the same test passes once flutter_test_config registers the type',
      () async {
        await plan(
          fallbackTestSource(
            "verifyNever(() => bus.add(any()), reason: 'setup');",
          ),
        );
        f.write(kFallbackConfig, kFallbackConfigSource);
        final GateResult r = await runRed();
        expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
        expect(r.summary, isNot(contains('registerFallbackValue')));
      },
    );
  });

  group('a tool/ package is not checked for fallback types', () {
    const String testFile = 'tool/demo/test/answer_01_01_test.dart';

    Future<void> plan(String testSource) async {
      f
        ..write('tool/demo/pubspec.yaml', 'name: demo\n$kFlutterPackageDeps')
        ..write(
          'tool/demo/lib/demo.dart',
          "int answer() => throw UnimplementedError('tdd-stub');\n",
        )
        ..write(
          kFallbackEventsLib.replaceFirst('packages/', 'tool/'),
          kFallbackEventsSource,
        )
        ..write(testFile, testSource)
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'packages': '[tool/demo]',
              'read': '[tool/demo/pubspec.yaml]',
              'files': '[tool/demo/lib/demo.dart]',
              'tests': '\n  - file: $testFile\n    cases: ["answers 42"]',
            },
          ),
        );
      await f.git(<String>['add', 'docs', 'tool/demo']);
      await f.git(<String>['commit', '-qm', 'plan']);
    }

    test('an unregistered type matched by any() does not fail red', () async {
      await plan(
        fallbackTestSource(
          "verifyNever(() => bus.add(any()), reason: 'setup');",
        ),
      );
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['answers 42'],
          failing: true,
          suitePath: testFile,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
          },
        ),
        files: const IoFileStore(),
      );
      final GateResult r = await red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.summary, isNot(contains('AnalyticsEvent')));
    });
  });

  group('a test file that doubles a subject of its step', () {
    test('mocking a stubbed class fails red with its type and line', () async {
      f
        ..write(
          'packages/demo/test/answer_01_01_test.dart',
          'class MockDeck extends Mock implements Deck {}\n\nvoid main() {}\n',
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'stubs': '|\n  class Deck {}',
              'tests':
                  '\n  - file: packages/demo/test/answer_01_01_test.dart'
                  '\n    cases: ["answers 42"]',
            },
          ),
        );
      await f.git(<String>['add', 'docs']);
      await f.git(<String>['commit', '-qm', 'plan']);
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['answers 42'],
          failing: true,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
          },
        ),
        files: const IoFileStore(),
      );
      final GateResult r = await red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('Deck'));
      expect(r.summary, contains('answer_01_01_test.dart:1'));
    });

    test('a case that never touches the stubbed subject fails red', () async {
      f
        ..write(
          'packages/demo/test/answer_01_01_test.dart',
          "test('answers 42', () {});\n"
              "test('builds a deck', () {\n  expect(Deck(), isNotNull);\n});\n",
        )
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'stubs': '|\n  class Deck {}',
              'tests':
                  '\n  - file: packages/demo/test/answer_01_01_test.dart'
                  '\n    cases: ["answers 42", "builds a deck"]',
            },
          ),
        );
      await f.git(<String>['add', 'docs']);
      await f.git(<String>['commit', '-qm', 'plan']);
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['answers 42', 'builds a deck'],
          failing: true,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
            'builds a deck': 'UnimplementedError: tdd-stub',
          },
        ),
        files: const IoFileStore(),
      );
      final GateResult r = await red(
        await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('answers 42'));
      expect(r.summary, isNot(contains('builds a deck')));
    });
  });

  group('assertion reasons', () {
    const String planned = 'packages/demo/test/answer_01_01_test.dart';
    const String docsPointer = 'docs/guides/testing.md#Assertion reasons';

    String caseFile(String assertion) =>
        "void main() {\n  test('answers 42', () {\n    $assertion\n  });\n}\n";

    Future<GateResult> redFor(String body) async {
      f
        ..write(planned, body)
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'tests':
                  '\n  - file: $planned'
                  '\n    cases: ["answers 42"]',
            },
          ),
        );
      await f.git(<String>['add', 'docs']);
      await f.git(<String>['commit', '-qm', 'plan', '--allow-empty']);
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['answers 42'],
          failing: true,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
          },
        ),
        files: const IoFileStore(),
      );
      return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
    }

    test('every assertion citing a brief id passes red', () async {
      final GateResult r = await redFor(
        caseFile("expect(answer(), 42, reason: 'D1');"),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.summary, isNot(contains('assertion_reason')));
    });

    test('reason setup is accepted for a precondition check', () async {
      final GateResult r = await redFor(
        caseFile("expect(answer(), isNotNull, reason: 'setup');"),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.summary, isNot(contains('assertion_reason')));
    });

    test(
      'an assertion without a reason fails red and names its line',
      () async {
        final GateResult r = await redFor(caseFile('expect(answer(), 42);'));
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        expect(r.summary, contains('assertion_reason'));
        expect(r.summary, contains('answer_01_01_test.dart'));
        expect(r.summary, contains('line 3'));
        expect(r.summary, contains(docsPointer));
      },
    );

    test('a reason citing an id not in the brief fails red', () async {
      final GateResult r = await redFor(
        caseFile("expect(answer(), 42, reason: 'D9');"),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('assertion_reason'));
      expect(r.summary, contains('D9'));
      expect(r.summary, contains('line 3'));
    });

    test('a test file outside the step tests is not scanned', () async {
      f.write(
        'packages/demo/test/other_test.dart',
        'void main() {\n  expect(1, 1);\n}\n',
      );
      final GateResult r = await redFor(
        caseFile("expect(answer(), 42, reason: 'D1');"),
      );
      expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
      expect(r.summary, contains('other_test.dart changed outside tests:'));
      expect(r.summary, isNot(contains('assertion_reason')));
    });

    test(
      'red does not count a test file that only a human commit changed',
      () async {
        f.write('packages/demo/test/other_test.dart', 'void main() {}\n');
        await f.git(<String>['add', 'packages/demo/test/other_test.dart']);
        await f.git(<String>[
          'commit',
          '-qm',
          'hand fix\n\nAgent-Topic: topic\nAgent-Chain: 01\nAgent-Step: 01-01\nAgent-Phase: human',
        ]);
        final GateResult r = await redFor(
          caseFile("expect(answer(), 42, reason: 'D1');"),
        );
        expect(r.summary, isNot(contains('changed outside tests:')));
      },
    );

    test('a test file sent outside tests is returned as a wrong reason of '
        'kind outside_tests', () async {
      f.write(
        'packages/demo/test/other_test.dart',
        'void main() {\n  expect(1, 1);\n}\n',
      );
      final GateResult r = await redFor(
        caseFile("expect(answer(), 42, reason: 'D1');"),
      );
      expect(
        r.data['wrong_reason'],
        contains(
          allOf(
            containsPair('kind', 'outside_tests'),
            containsPair('case', 'packages/demo/test/other_test.dart'),
          ),
        ),
      );
    });
  });

  group('a test file the step deletes or moves is not outside tests', () {
    const String planned = 'packages/demo/test/answer_01_01_test.dart';
    const String old = 'packages/demo/test/old_test.dart';
    const String moved = 'packages/demo/test/moved_test.dart';
    const String legacy = "void main() {\n  test('legacy', () {});\n}\n";

    Future<GateResult> redWith({
      required String extra,
      required void Function() arrange,
    }) async {
      f
        ..write(old, legacy)
        ..write(
          'docs/specs/topic/chains/01-first/01-01-a.md',
          stepFile2(
            fields: <String, String>{
              'stubs': '',
              'tests':
                  '\n  - file: $planned'
                  '\n    cases: ["answers 42"]',
            },
          ).replaceFirst('\n---\n', '\n$extra---\n'),
        );
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-qm', 'plan']);
      arrange();
      final Workspace ws = Workspace(
        f.dir.path,
        FlutterShell(
          <String>['answers 42'],
          failing: true,
          errors: <String, String>{
            'answers 42': 'UnimplementedError: tdd-stub',
          },
        ),
        files: const IoFileStore(),
      );
      return red(await StepContext.load(ws, 'topic', '01-01', git: gitFor(ws)));
    }

    test('a test file deleted through deletes: is not reported', () async {
      final GateResult r = await redWith(
        extra: 'deletes: [$old]\n',
        arrange: () => f.delete(old),
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.summary, isNot(contains('changed outside tests:')));
      expect(r.data['wrong_reason'], isEmpty);
    });

    test('a test file moved through moves: is not reported', () async {
      final GateResult r = await redWith(
        extra: 'moves:\n  $old: $moved\n',
        arrange: () {
          f
            ..delete(old)
            ..write(moved, legacy);
        },
      );
      expect(r.ok, isTrue, reason: '${r.summary} ${r.data}');
      expect(r.summary, isNot(contains('changed outside tests:')));
      expect(r.data['wrong_reason'], isEmpty);
    });

    test(
      'a test file deleted without deletes: or moves: is still reported',
      () async {
        final GateResult r = await redWith(
          extra: '',
          arrange: () => f.delete(old),
        );
        expect(r.ok, isFalse, reason: '${r.summary} ${r.data}');
        expect(r.summary, contains('$old changed outside tests:'));
      },
    );
  });
}

String _harnessNaming(String name) =>
    "import 'package:demo/demo.dart';\n\nObject harness() => $name();\n";
