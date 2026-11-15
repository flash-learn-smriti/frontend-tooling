import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/gates/presentation/green_gate.dart';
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
}
