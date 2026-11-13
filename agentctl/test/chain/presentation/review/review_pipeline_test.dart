import 'dart:convert';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/review/review_pipeline.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/gates/domain/entities/gate_call.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _base = 'base1234';

Finding _finding(
  String id, {
  bool refuted = false,
  bool deferred = false,
  bool replied = false,
}) => Finding(
  id: id,
  data: {
    'title': 'title $id',
    'file': 'packages/demo/lib/demo.dart',
    'line': 3,
    'category': 'correctness',
    'comment': 'c',
  },
  challenged: true,
  refuted: refuted,
  deferred: deferred,
  replied: replied,
);

void main() {
  late RunUnit u;
  late MockAgentLauncher agents;
  late MockReviewDiffs diffs;
  late MockSkeptic skeptic;
  late MockReviewPoster poster;
  late MockFindingFixer fixer;
  late MockChainGate chainGate;
  late MockCommitter committer;
  late MockGitHubReporter reporter;
  late MockLessons lessons;

  setUpAll(() {
    registerFallbackValue(ReviewBook(const ReviewState(findings: [])));
    registerFallbackValue((ReviewState _) {});
    registerFallbackValue(_finding('S0'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  setUp(() {
    u = RunUnit();
    agents = MockAgentLauncher();
    diffs = MockReviewDiffs();
    skeptic = MockSkeptic();
    poster = MockReviewPoster();
    fixer = MockFindingFixer();
    chainGate = MockChainGate();
    committer = MockCommitter();
    reporter = MockGitHubReporter();
    lessons = MockLessons();
    when(() => skeptic.challengeFindings(any(), any(), any()))
        .thenAnswer((_) async {});
    when(() => poster.postReview(any(), any())).thenAnswer((_) async {});
    when(() => fixer.fixFinding(any(), any(), any(), any()))
        .thenAnswer((_) async {});
    when(() => fixer.replyDeferred(any(), any(), any()))
        .thenAnswer((_) async {});
    when(() => committer.chainBase()).thenAnswer((_) async => _base);
    when(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: any(named: 'trailers'),
        scope: any(named: 'scope'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => 'sha');
    when(() => reporter.syncGitHub(any())).thenAnswer((_) async {});
  });

  void seedReview(List<Finding> findings, {bool posted = true}) {
    u.files.write(
      u.paths.review('01', 'spec'),
      jsonEncode(
        ReviewState(
          findings: findings,
          posted: posted,
          complete: true,
        ).toJson(),
      ),
    );
  }

  ReviewPipeline build() => ReviewPipeline(
    ctx: u.ctx,
    store: u.store,
    ws: u.ws,
    paths: u.paths,
    agents: agents,
    diffs: diffs,
    skeptic: skeptic,
    poster: poster,
    fixer: fixer,
    chainGate: chainGate,
    committer: committer,
    records: RunRecords(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      clock: u.clock,
    ),
    reporter: reporter,
    lessons: lessons,
  );

  void stubGate(int rung) =>
      when(() => chainGate.greenOrFix(any(), any(), any()))
          .thenAnswer((_) async => rung);

  ({Map<String, String> trailers, String body}) committed() {
    final c = verify(
      () => committer.commitPhase(
        subject: any(named: 'subject'),
        trailers: captureAny(named: 'trailers'),
        scope: any(named: 'scope'),
        body: captureAny(named: 'body'),
      ),
    ).captured;
    return (trailers: c[0] as Map<String, String>, body: c[1] as String);
  }

  test('a stage that already has a review commit does nothing (A15)', () async {
    u.commit('aaaaaaaa1', 'chain', 'review', review: 'spec');

    await build().runReview('spec');

    verifyZeroInteractions(skeptic);
    verifyZeroInteractions(poster);
    verifyZeroInteractions(fixer);
    verifyZeroInteractions(chainGate);
    verifyZeroInteractions(committer);
    verifyZeroInteractions(reporter);
  });

  test('a confirmed finding whose last commit is a human one is resolved by '
      'hand: no fixer, the chain gate runs and its rung is the review '
      "commit's rung trailer (A15)", () async {
    seedReview([_finding('S1')]);
    u.commit('aaaaaaaa1', 'review/spec/S1', 'human');
    stubGate(2);

    await build().runReview('spec');

    verifyNever(() => fixer.fixFinding(any(), any(), any(), any()));
    verify(
      () => chainGate.greenOrFix(
        'review/spec/gate',
        GateCall.chainGate('topic', '01', base: _base).toArgs(),
        'chain 01 after the spec review fixes',
      ),
    ).called(1);
    expect(committed().trailers['Rung'], '2');
  });

  test(
    'a finding with a review-fix or review-defer commit of the stage is '
    'not fixed again, and a deferred unreplied one is answered (A15)',
    () async {
      final deferred = _finding('S2', deferred: true);
      seedReview([_finding('S1'), deferred]);
      u.commit(
        'aaaaaaaa1',
        '01-01',
        'review-fix',
        review: 'spec',
        finding: 'S1',
      );
      u.commit(
        'aaaaaaaa2',
        '01-01',
        'review-defer',
        review: 'spec',
        finding: 'S2',
      );
      stubGate(0);

      await build().runReview('spec');

      verifyNever(() => fixer.fixFinding(any(), any(), any(), any()));
      verify(() => fixer.replyDeferred(deferred, any(), any())).called(1);
    },
  );

  test('with only deferrals no chain gate runs and the review commit has no '
      'rung trailer (A15)', () async {
    seedReview([_finding('S1', deferred: true, replied: true)]);
    u.commit(
      'aaaaaaaa1',
      '01-01',
      'review-defer',
      review: 'spec',
      finding: 'S1',
    );

    await build().runReview('spec');

    verifyNever(() => chainGate.greenOrFix(any(), any(), any()));
    expect(committed().trailers, isNot(contains('Rung')));
  });

  test('every unsettled confirmed finding goes to the fixer in order and '
      'refuted ones never; the review commit body counts confirmed, refuted '
      'and deferred, then GitHub is synced as running (A15)', () async {
    seedReview([
      _finding('S1'),
      _finding('S2', refuted: true),
      _finding('S3'),
      _finding('S4', deferred: true, replied: true),
    ]);
    u.commit(
      'aaaaaaaa1',
      '01-01',
      'review-defer',
      review: 'spec',
      finding: 'S4',
    );

    await build().runReview('spec');

    final fixed = verify(
      () => fixer.fixFinding('spec', captureAny(), any(), any()),
    ).captured.cast<Finding>();
    expect([for (final f in fixed) f.id], ['S1', 'S3']);
    expect(committed().body, '3 confirmed, 1 refuted, 1 deferred.');
    verify(() => reporter.syncGitHub('running')).called(1);
  });

  test('an unposted review is posted once and saved as posted; a posted one '
      'is not posted again (A15)', () async {
    seedReview([_finding('S1', refuted: true)], posted: false);

    await build().runReview('spec');
    await build().runReview('spec');

    verify(() => poster.postReview('spec', any())).called(1);
    final saved = jsonDecode(
      u.files.read(u.paths.review('01', 'spec')).getRight().toNullable()!,
    ) as Map<String, Object?>;
    expect(saved['posted'], isTrue);
  });
}
