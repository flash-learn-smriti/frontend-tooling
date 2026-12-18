import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/mocks.dart';
import '../../support/recording_shell.dart';

const String _kVerify = 'echo verify-marker';
const String _kGenerated = 'packages/demo/lib/src/a.${'g'}.dart';

bool _isFix(String exe, List<String> args) =>
    exe == 'dart' && args.firstOrNull == 'fix';

bool _isFormat(String exe, List<String> args) =>
    exe == 'dart' && args.firstOrNull == 'format';

void main() {
  late MockGitRepositoryInterface git;
  late RecordingShell shell;
  late Workspace ws;

  void seed({String packages = '[packages/demo]'}) {
    shell = RecordingShell();
    ws = Workspace('/w', shell, files: MemoryFileStore())
      ..write('docs/specs/topic/requirements.md', '# requirements\n')
      ..write('docs/specs/topic/plan.md', kPlan2)
      ..write(
        'docs/specs/topic/chains/01-first/01-01-a.md',
        stepFile2(
          fields: <String, String>{
            'tests': '',
            'stubs': '',
            'verify': '["$_kVerify"]',
            'packages': packages,
          },
        ),
      )
      ..write('packages/demo/pubspec.yaml', 'name: demo\n')
      ..write('packages/other/pubspec.yaml', 'name: other\n')
      ..write('packages/demo/lib/src/a.dart', "import 'dart:math';\n")
      ..write('packages/other/lib/src/b.dart', "import 'dart:math';\n")
      ..write(_kGenerated, '')
      ..write('packages/demo/test/a_test.dart', 'void main() {}\n');
  }

  Future<void> runGreen() async => green(
    await StepContext.load(ws, 'topic', '01-01', git: git),
    configFiles: IoConfigFiles(ws.files),
  );

  List<String> allArgs(bool Function(String, List<String>) match) => <String>[
    for (final (String, List<dynamic>) c in shell.calls)
      if (match(c.$1, c.$2.cast<String>())) ...c.$2.cast<String>(),
  ];

  int firstIndex(bool Function(String, List<String>) match) =>
      shell.calls.indexWhere(
        ((String, List<dynamic>) c) => match(c.$1, c.$2.cast<String>()),
      );

  setUp(() {
    git = MockGitRepositoryInterface();
    when(() => git.findTrailerCommit(any()))
        .thenAnswer((_) async => right('redsha'));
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
    when(() => git.changesSince(any())).thenAnswer(
      (_) async => right(<Change>[
        const Change('M', 'packages/demo/lib/src/a.dart'),
        const Change('A', 'packages/other/lib/src/b.dart'),
        const Change('D', 'packages/demo/lib/src/gone.dart'),
        const Change('M', _kGenerated),
        const Change('M', 'packages/demo/test/a_test.dart'),
        const Change('M', 'packages/demo/pubspec.yaml'),
      ]),
    );
  });

  group('the green gate fixes and formats the step files before it '
      'evaluates', () {
    test(
      'dart fix --apply receives a changed lib file of a step package',
      () async {
        seed();
        await runGreen();
        expect(
          allArgs(_isFix).any((String a) => a.endsWith('lib/src/a.dart')),
          isTrue,
          reason: 'calls: ${shell.calls}',
        );
        expect(allArgs(_isFix), contains('--apply'));
      },
    );

    test('dart format receives the changed lib file', () async {
      seed();
      await runGreen();
      expect(
        allArgs(_isFormat).any((String a) => a.endsWith('lib/src/a.dart')),
        isTrue,
        reason: 'no dart format call for the changed lib file: ${shell.calls}',
      );
    });

    test('fix and format run before the verify command', () async {
      seed();
      await runGreen();
      final int verify = firstIndex(
        (String _, List<String> args) => args.join(' ').contains(_kVerify),
      );
      expect(verify, isNonNegative);
      expect(firstIndex(_isFix), isNonNegative);
      expect(firstIndex(_isFormat), isNonNegative);
      expect(firstIndex(_isFix), lessThan(verify));
      expect(firstIndex(_isFormat), lessThan(verify));
    });

    test(
      'a test file is never rewritten, since tests are frozen at red',
      () async {
        seed();
        await runGreen();
        final List<String> touched = <String>[
          ...allArgs(_isFix),
          ...allArgs(_isFormat),
        ];
        expect(touched.any((String a) => a.endsWith('a_test.dart')), isFalse);
      },
    );

    test('deleted, generated and non-Dart files are skipped', () async {
      seed();
      await runGreen();
      final List<String> touched = <String>[
        ...allArgs(_isFix),
        ...allArgs(_isFormat),
      ];
      expect(touched.any((String a) => a.endsWith('gone.dart')), isFalse);
      expect(touched.any((String a) => a.endsWith('.${'g'}.dart')), isFalse);
      expect(touched.any((String a) => a.endsWith('pubspec.yaml')), isFalse);
    });

    test('a changed file outside the step packages is left alone', () async {
      seed();
      await runGreen();
      expect(
        allArgs(_isFix).any((String a) => a.endsWith('lib/src/b.dart')),
        isFalse,
      );
    });

    test('each step package gets its own files fixed', () async {
      seed(packages: '[packages/demo, packages/other]');
      await runGreen();
      final List<String> fixed = allArgs(_isFix);
      expect(fixed.any((String a) => a.endsWith('lib/src/a.dart')), isTrue);
      expect(fixed.any((String a) => a.endsWith('lib/src/b.dart')), isTrue);
    });

    test(
      'a step that changed no Dart file runs no dart fix or format',
      () async {
        seed();
        when(() => git.changesSince(any())).thenAnswer(
          (_) async =>
              right(<Change>[const Change('M', 'packages/demo/pubspec.yaml')]),
        );
        await runGreen();
        expect(firstIndex(_isFix), -1);
        expect(firstIndex(_isFormat), -1);
      },
    );
  });
}
