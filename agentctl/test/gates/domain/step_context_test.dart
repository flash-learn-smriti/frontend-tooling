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

  Future<List<String>> agentChanges({
    required Map<String, List<Change>> commits,
    List<String> human = const <String>[],
    List<String> deps = const <String>[],
    List<Change> net = const <Change>[],
    List<Change> tracked = const <Change>[],
    List<Change> untracked = const <Change>[],
  }) async {
    final Workspace ws =
        Workspace('/w', RecordingShell(), files: MemoryFileStore())
          ..write('docs/specs/topic/requirements.md', '# requirements\n')
          ..write('docs/specs/topic/plan.md', kPlan2)
          ..write(
            'docs/specs/topic/chains/01-first/01-01-a.md',
            stepFile2(
              fields: <String, String>{
                'tests': '',
                'stubs': '',
                'verify': '["true"]',
              },
            ),
          )
          ..write('packages/demo/pubspec.yaml', 'name: demo\n');
    when(() => git.trailerCommits(any())).thenAnswer((Invocation i) async {
      final Map<String, String> key =
          i.positionalArguments.first as Map<String, String>;
      return right(switch (key['Phase']) {
        'human' => human,
        'deps' => deps,
        _ => commits.keys.toList(),
      });
    });
    when(() => git.out(any())).thenAnswer((_) async => right('basesha'));
    when(() => git.changesIn(any())).thenAnswer(
      (Invocation i) async =>
          right(commits[i.positionalArguments.first as String]!),
    );
    when(() => git.changesSince(any())).thenAnswer((_) async => right(net));
    when(() => git.trackedChanges()).thenAnswer((_) async => right(tracked));
    when(() => git.untracked()).thenAnswer((_) async => right(untracked));
    final StepContext ctx = await StepContext.load(
      ws,
      'topic',
      '01-01',
      git: git,
    );
    return <String>[
      for (final Change c in await ctx.agentChanges()) c.toString(),
    ];
  }

  setUp(() => git = MockGitRepositoryInterface());

  const String a = 'packages/demo/lib/a.dart';

  test('a file an agent commit changed and a later agent commit restored is '
      'no agent change (A20)', () async {
    final List<String> result = await agentChanges(
      commits: <String, List<Change>>{
        'c2': <Change>[const Change('M', a)],
        'c1': <Change>[const Change('M', a)],
      },
    );
    expect(result, isEmpty);
  });

  test(
    'a file an agent added and later deleted is no agent change (A20)',
    () async {
      final List<String> result = await agentChanges(
        commits: <String, List<Change>>{
          'c2': <Change>[const Change('D', a)],
          'c1': <Change>[const Change('A', a)],
        },
      );
      expect(result, isEmpty);
    },
  );

  test("a path's status is its status against the step base (A20)", () async {
    final List<String> result = await agentChanges(
      commits: <String, List<Change>>{
        'c2': <Change>[const Change('M', a)],
        'c1': <Change>[const Change('A', a)],
      },
      net: <Change>[const Change('A', a)],
    );
    expect(result, <String>['A $a']);
  });

  test('a file only a human or a deps commit changed is no agent change '
      '(A20)', () async {
    final List<String> result = await agentChanges(
      commits: <String, List<Change>>{
        'c2': <Change>[const Change('M', 'packages/demo/lib/b.dart')],
        'c1': <Change>[const Change('M', a)],
      },
      human: <String>['c2'],
      deps: <String>['c1'],
      net: <Change>[
        const Change('M', a),
        const Change('M', 'packages/demo/lib/b.dart'),
      ],
    );
    expect(result, isEmpty);
  });

  test('uncommitted and untracked package files are agent changes, sandbox '
      'placeholders are not (A20)', () async {
    final List<String> result = await agentChanges(
      commits: <String, List<Change>>{},
      tracked: <Change>[const Change('M', a)],
      untracked: <Change>[
        const Change('A', 'packages/demo/lib/new.dart'),
        const Change('A', '.bashrc'),
      ],
    );
    expect(result, <String>['M $a', 'A packages/demo/lib/new.dart']);
  });
}
