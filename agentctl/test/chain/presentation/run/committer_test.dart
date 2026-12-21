import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:fpdart/fpdart.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

void main() {
  late RunUnit u;
  late MockGitRepositoryInterface git;
  late MockRepo repo;
  late Committer committer;

  const Change png = Change('M', 'packages/demo/test/goldens/linux/tile.png');
  const Change lib = Change('M', 'packages/demo/lib/a.dart');
  final CommitScope scope = CommitScope(allowed: (_) => true);

  setUpAll(() {
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  setUp(() {
    u = RunUnit();
    git = MockGitRepositoryInterface();
    repo = MockRepo();
    committer = Committer(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      git: git,
      repo: repo,
      launcher: MockSandboxLauncher(),
    );
    when(() => git.out(<String>['merge-base', 'HEAD', 'origin/feat-topic']))
        .thenAnswer((_) async => const Right<Failure, String>('base123'));
    when(() => repo.commitsSince(any()))
        .thenAnswer((_) async => <TrailerCommit>[]);
    when(() => repo.push(any())).thenAnswer((_) async {});
    when(
      () => repo.commit(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenAnswer((_) async => 'abc12345');
  });

  void saveInProgress() => const InProgress(
    chain: '01',
    key: '01-01/red',
    role: 'test-writer',
    rung: 0,
    attempt: 1,
    session: 's',
    model: 'm',
    effort: 'low',
  ).save(u.paths.inProgress, files: u.files);

  test('refreshCommits stores the trailer commits since the merge-base of HEAD and the base ref (A17)', () async {
    final List<TrailerCommit> found = <TrailerCommit>[
      const TrailerCommit('deadbeef1', 'x', <String, String>{'Step': '01-01'}),
    ];
    when(() => repo.commitsSince('base123')).thenAnswer((_) async => found);
    await committer.refreshCommits();
    expect(u.store.value.commits, found);
  });

  test('a red commit with a pending golden image throws a Halt naming the step, never commits (A17)', () async {
    when(() => repo.pending()).thenAnswer((_) async => <Change>[png]);
    await expectLater(
      committer.commitPhase(
        subject: 's',
        trailers: <String, String>{'Step': '01-01', 'Phase': 'red'},
        scope: scope,
      ),
      throwsA(
        isA<Halt>()
            .having((Halt h) => h.where, 'where', '01-01')
            .having((Halt h) => h.step, 'step', '01-01')
            .having((Halt h) => h.reason, 'reason', contains(png.toString())),
      ),
    );
    verifyNever(
      () => repo.commit(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    );
  });

  test('a snap phase commit takes a pending golden image (A17)', () async {
    when(() => repo.pending()).thenAnswer((_) async => <Change>[png]);
    final String sha = await committer.commitPhase(
      subject: 's',
      trailers: <String, String>{'Step': '01-01', 'Phase': 'snap'},
      scope: scope,
    );
    expect(sha, 'abc12345');
    verify(
      () => repo.commit(
        subject: 's',
        trailers: <String, String>{'Step': '01-01', 'Phase': 'snap'},
        scope: scope,
      ),
    ).called(1);
  });

  test('commitPhase sends the override trailer, clears the reason, refreshes, pushes, returns sha (A17)', () async {
    when(() => repo.pending()).thenAnswer((_) async => <Change>[lib]);
    u.store.update((RunState s) => s.copyWith(overrideReason: 'flaky'));
    saveInProgress();
    final List<TrailerCommit> found = <TrailerCommit>[
      const TrailerCommit('deadbeef1', 'x', <String, String>{'Step': '01-01'}),
    ];
    when(() => repo.commitsSince('base123')).thenAnswer((_) async => found);

    final String sha = await committer.commitPhase(
      subject: 's',
      trailers: <String, String>{'Step': '01-01', 'Phase': 'green'},
      scope: scope,
    );

    expect(sha, 'abc12345');
    verify(
      () => repo.commit(
        subject: 's',
        trailers: <String, String>{
          'Step': '01-01',
          'Phase': 'green',
          'Override': 'flaky',
        },
        scope: scope,
      ),
    ).called(1);
    expect(u.store.value.overrideReason, isNull);
    expect(u.files.exists(u.paths.inProgress), isFalse);
    expect(u.store.value.commits, found);
    verify(() => repo.push('feat-topic--01')).called(1);
  });

  test('a Halt from the commit propagates with current.json kept and nothing pushed (A17)', () async {
    when(() => repo.pending()).thenAnswer((_) async => <Change>[lib]);
    saveInProgress();
    when(
      () => repo.commit(
        subject: any(named: 'subject'),
        body: any(named: 'body'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
      ),
    ).thenThrow(Halt('secret scan', 'a secret'));

    await expectLater(
      committer.commitPhase(
        subject: 's',
        trailers: <String, String>{'Step': '01-01', 'Phase': 'green'},
        scope: scope,
      ),
      throwsA(isA<Halt>().having((Halt h) => h.where, 'where', 'secret scan')),
    );

    expect(u.files.exists(u.paths.inProgress), isTrue);
    verifyNever(() => repo.push(any()));
  });
}
