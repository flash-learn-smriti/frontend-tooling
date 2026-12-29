import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/autofix.dart';
import 'package:agentctl/src/workspace/data/memory_file_store.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/mocks.dart';
import '../../support/recording_shell.dart';

void main() {
  late MockGitRepositoryInterface git;
  late RecordingShell shell;
  late Workspace ws;

  void seed() {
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
            'verify': '["echo verify-marker"]',
            'packages': '[packages/demo]',
          },
        ),
      )
      ..write('packages/demo/pubspec.yaml', 'name: demo\n')
      ..write('packages/other/pubspec.yaml', 'name: other\n')
      ..write('packages/demo/lib/src/a.dart', "import 'dart:math';\n")
      ..write('packages/demo/lib/src/new.dart', 'void n() {}\n')
      ..write('packages/other/lib/src/b.dart', "import 'dart:math';\n")
      ..write('packages/demo/test/a_test.dart', 'void main() {}\n');
  }

  Future<StepContext> load() =>
      StepContext.load(ws, 'topic', '01-01', git: git);

  void changes(List<Change> list) {
    when(() => git.changesSince(any())).thenAnswer((_) async => right(list));
  }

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
    changes(const <Change>[
      Change('M', 'packages/demo/lib/src/a.dart'),
      Change('M', 'packages/other/lib/src/b.dart'),
      Change('M', 'packages/demo/test/a_test.dart'),
    ]);
  });

  group('touchedDartFiles', () {
    test('a non-test run leaves out the test files of the step', () async {
      seed();
      expect(await touchedDartFiles(await load(), tests: false), <String>[
        'packages/demo/lib/src/a.dart',
      ]);
    });

    test(
      'a test run includes the test files of the step, in change order',
      () async {
        seed();
        expect(await touchedDartFiles(await load()), <String>[
          'packages/demo/lib/src/a.dart',
          'packages/demo/test/a_test.dart',
        ]);
      },
    );

    test('a changed file that is no longer on disk is left out', () async {
      seed();
      changes(const <Change>[
        Change('M', 'packages/demo/lib/src/a.dart'),
        Change('M', 'packages/demo/lib/src/ghost.dart'),
      ]);
      expect(await touchedDartFiles(await load(), tests: false), <String>[
        'packages/demo/lib/src/a.dart',
      ]);
    });

    test('an added Dart file of a step package is included', () async {
      seed();
      changes(const <Change>[Change('A', 'packages/demo/lib/src/new.dart')]);
      expect(await touchedDartFiles(await load(), tests: false), <String>[
        'packages/demo/lib/src/new.dart',
      ]);
    });

    test('a file of another package is left out', () async {
      seed();
      changes(const <Change>[Change('M', 'packages/other/lib/src/b.dart')]);
      expect(await touchedDartFiles(await load()), isEmpty);
    });
  });

  group('fixAndFormat', () {
    test('dart fix --apply and dart format get the same touched files, in '
        'that order', () async {
      seed();
      await fixAndFormat(await load(), tests: false);

      expect(shell.calls, hasLength(2));
      expect(shell.calls.first.$1, 'dart');
      expect(shell.calls.first.$2.take(2), <String>['fix', '--apply']);
      expect(shell.calls.last.$2.first, 'format');
      expect(shell.calls.first.$2.last, shell.calls.last.$2.last);
      expect(
        shell.calls.last.$2.last,
        endsWith('packages/demo/lib/src/a.dart'),
      );
    });
  });
}
