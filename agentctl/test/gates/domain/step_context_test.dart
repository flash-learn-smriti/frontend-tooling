import 'package:agentctl/src/gates/domain/step_context.dart';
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

  setUpAll(() => registerFallbackValue(<String, String>{}));

  /// Commits are newest first; [human] and [deps] name the ones made by those
  /// phases, [net] is the step's change against its base.
  Future<List<String>> agentChanges({
    required Map<String, List<Change>> commits,
    List<String> human = const [],
    List<String> deps = const [],
    List<Change> net = const [],
    List<Change> tracked = const [],
    List<Change> untracked = const [],
  }) async {
    final ws = Workspace('/w', RecordingShell(), files: MemoryFileStore());
    ws.write('docs/specs/topic/requirements.md', '# requirements\n');
    ws.write('docs/specs/topic/plan.md', plan2);
    ws.write(
      'docs/specs/topic/chains/01-first/01-01-a.md',
      stepFile2(fields: {'tests': '', 'stubs': '', 'verify': '["true"]'}),
    );
    ws.write('packages/demo/pubspec.yaml', 'name: demo\n');
    when(() => git.trailerCommits(any())).thenAnswer((i) async {
      final key = i.positionalArguments.first as Map<String, String>;
      return right(switch (key['Phase']) {
        'human' => human,
        'deps' => deps,
        _ => commits.keys.toList(),
      });
    });
    when(() => git.out(any())).thenAnswer((_) async => right('basesha'));
    when(() => git.changesIn(any())).thenAnswer(
      (i) async => right(commits[i.positionalArguments.first as String]!),
    );
    when(() => git.changesSince(any())).thenAnswer((_) async => right(net));
    when(() => git.trackedChanges()).thenAnswer((_) async => right(tracked));
    when(() => git.untracked()).thenAnswer((_) async => right(untracked));
    final ctx = await StepContext.load(ws, 'topic', '01-01', git: git);
    return [for (final c in await ctx.agentChanges()) c.toString()];
  }

  setUp(() => git = MockGitRepositoryInterface());

  const a = 'packages/demo/lib/a.dart';

  test('a file an agent commit changed and a later agent commit restored is '
      'no agent change (A20)', () async {
    final result = await agentChanges(
      commits: {
        'c2': [const Change('M', a)],
        'c1': [const Change('M', a)],
      },
    );
    expect(result, isEmpty);
  });

  test(
    'a file an agent added and later deleted is no agent change (A20)',
    () async {
      final result = await agentChanges(
        commits: {
          'c2': [const Change('D', a)],
          'c1': [const Change('A', a)],
        },
      );
      expect(result, isEmpty);
    },
  );

  test("a path's status is its status against the step base (A20)", () async {
    final result = await agentChanges(
      commits: {
        'c2': [const Change('M', a)],
        'c1': [const Change('A', a)],
      },
      net: [const Change('A', a)],
    );
    expect(result, ['A $a']);
  });

  test('a file only a human or a deps commit changed is no agent change '
      '(A20)', () async {
    final result = await agentChanges(
      commits: {
        'c2': [const Change('M', 'packages/demo/lib/b.dart')],
        'c1': [const Change('M', a)],
      },
      human: ['c2'],
      deps: ['c1'],
      net: [
        const Change('M', a),
        const Change('M', 'packages/demo/lib/b.dart'),
      ],
    );
    expect(result, isEmpty);
  });

  test('uncommitted and untracked package files are agent changes, sandbox '
      'placeholders are not (A20)', () async {
    final result = await agentChanges(
      commits: {},
      tracked: [const Change('M', a)],
      untracked: [
        const Change('A', 'packages/demo/lib/new.dart'),
        const Change('A', '.bashrc'),
      ],
    );
    expect(result, ['M $a', 'A packages/demo/lib/new.dart']);
  });
}
