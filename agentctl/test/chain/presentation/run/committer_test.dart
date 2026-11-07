import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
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

  const png = Change('M', 'packages/demo/test/goldens/linux/tile.png');
  const lib = Change('M', 'packages/demo/lib/a.dart');
  final scope = CommitScope(allowed: (_) => true);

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
    when(() => git.out(['merge-base', 'HEAD', 'origin/feat-topic']))
        .thenAnswer((_) async => const Right('base123'));
    when(() => repo.commitsSince(any())).thenAnswer((_) async => []);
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

  void saveInProgress() => InProgress(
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
    final found = [
      const TrailerCommit('deadbeef1', 'x', {'Step': '01-01'}),
    ];
    when(() => repo.commitsSince('base123')).thenAnswer((_) async => found);
    await committer.refreshCommits();
    expect(u.store.value.commits, found);
  });

  test('a red phase commit with a pending golden image throws a Halt at the step naming the image and never commits (A17)', () async {
    when(() => repo.pending()).thenAnswer((_) async => [png]);
    await expectLater(
      committer.commitPhase(
        subject: 's',
        trailers: {'Step': '01-01', 'Phase': 'red'},
        scope: scope,
      ),
      throwsA(
        isA<Halt>()
            .having((h) => h.where, 'where', '01-01')
            .having((h) => h.step, 'step', '01-01')
            .having((h) => h.reason, 'reason', contains(png.toString())),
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
    when(() => repo.pending()).thenAnswer((_) async => [png]);
    final sha = await committer.commitPhase(
      subject: 's',
      trailers: {'Step': '01-01', 'Phase': 'snap'},
      scope: scope,
    );
    expect(sha, 'abc12345');
    verify(
      () => repo.commit(
        subject: 's',
        body: '',
        trailers: {'Step': '01-01', 'Phase': 'snap'},
        scope: scope,
      ),
    ).called(1);
  });

  test('commitPhase sends the override reason as the Override trailer, then clears it and current.json, refreshes the commits, pushes the branch and returns the sha (A17)', () async {
    when(() => repo.pending()).thenAnswer((_) async => [lib]);
    u.store.update((s) => s.copyWith(overrideReason: 'flaky'));
    saveInProgress();
    final found = [
      const TrailerCommit('deadbeef1', 'x', {'Step': '01-01'}),
    ];
    when(() => repo.commitsSince('base123')).thenAnswer((_) async => found);

    final sha = await committer.commitPhase(
      subject: 's',
      trailers: {'Step': '01-01', 'Phase': 'green'},
      scope: scope,
    );

    expect(sha, 'abc12345');
    verify(
      () => repo.commit(
        subject: 's',
        body: '',
        trailers: {'Step': '01-01', 'Phase': 'green', 'Override': 'flaky'},
        scope: scope,
      ),
    ).called(1);
    expect(u.store.value.overrideReason, isNull);
    expect(u.files.exists(u.paths.inProgress), isFalse);
    expect(u.store.value.commits, found);
    verify(() => repo.push('feat-topic--01')).called(1);
  });

  test('a Halt from the commit propagates with current.json kept and nothing pushed (A17)', () async {
    when(() => repo.pending()).thenAnswer((_) async => [lib]);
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
        trailers: {'Step': '01-01', 'Phase': 'green'},
        scope: scope,
      ),
      throwsA(isA<Halt>().having((h) => h.where, 'where', 'secret scan')),
    );

    expect(u.files.exists(u.paths.inProgress), isTrue);
    verifyNever(() => repo.push(any()));
  });
}
