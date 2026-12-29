import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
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

const String _kBase = 'base1234';

Finding _finding(
  String id, {
  bool refuted = false,
  bool deferred = false,
  bool replied = false,
}) => Finding(
  id: id,
  data: <String, Object?>{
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
    registerFallbackValue(ReviewBook(const ReviewState(findings: <Finding>[])));
    registerFallbackValue((ReviewState _) {});
    registerFallbackValue(_finding('S0'));
    registerFallbackValue(role('quality-reviewer'));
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
    when(() => committer.chainBase()).thenAnswer((_) async => _kBase);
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
    final List<dynamic> c = verify(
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

  test('a confirmed finding last committed by a human is resolved by hand: '
      'no fixer, rung from gate (A15)', () async {
    seedReview(<Finding>[_finding('S1')]);
    u.commit('aaaaaaaa1', 'review/spec/S1', 'human');
    stubGate(2);

    await build().runReview('spec');

    verifyNever(() => fixer.fixFinding(any(), any(), any(), any()));
    verify(
      () => chainGate.greenOrFix(
        'review/spec/gate',
        const GateCall.chainGate('topic', '01', base: _kBase).toArgs(),
        'chain 01 after the spec review fixes',
      ),
    ).called(1);
    expect(committed().trailers['Rung'], '2');
  });

  test('findings with review-fix or review-defer are not fixed again; '
      'unreplied deferrals answered (A15)', () async {
    final Finding deferred = _finding('S2', deferred: true);
    seedReview(<Finding>[_finding('S1'), deferred]);
    u
      ..commit(
        'aaaaaaaa1',
        '01-01',
        'review-fix',
        review: 'spec',
        finding: 'S1',
      )
      ..commit(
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
  });

  test('with only deferrals no chain gate runs and the review commit has no '
      'rung trailer (A15)', () async {
    seedReview(<Finding>[_finding('S1', deferred: true, replied: true)]);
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

  test('fixer gets unsettled confirmed findings in order, not refuted; '
      'body counts and GitHub sync (A15)', () async {
    seedReview(<Finding>[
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

    final List<Finding> fixed = verify(
      () => fixer.fixFinding('spec', captureAny(), any(), any()),
    ).captured.cast<Finding>();
    expect(<String>[for (final Finding f in fixed) f.id], <String>['S1', 'S3']);
    expect(committed().body, '3 confirmed, 1 refuted, 1 deferred.');
    verify(() => reporter.syncGitHub('running')).called(1);
  });

  test('an unposted review is posted once and saved as posted; a posted one '
      'is not posted again (A15)', () async {
    seedReview(<Finding>[_finding('S1', refuted: true)], posted: false);

    await build().runReview('spec');
    await build().runReview('spec');

    verify(() => poster.postReview('spec', any())).called(1);
    final Map<String, Object?> saved = jsonDecode(
      u.files.read(u.paths.review('01', 'spec')).getRight().toNullable()!,
    ) as Map<String, Object?>;
    expect(saved['posted'], isTrue);
  });

  const String qa = 'packages/demo/lib/a.dart';
  const String qb = 'packages/demo/lib/b.dart';

  Map<String, Object?> rawFinding(String title) => <String, Object?>{
    'title': title,
    'file': qa,
    'line': 3,
    'category': 'correctness',
    'comment': 'c',
  };

  void stubQualityBatches(List<List<String>> batches) {
    when(() => lessons.forRole(any())).thenReturn('');
    when(() => diffs.qualityBatches(_kBase)).thenAnswer((_) async => batches);
    when(() => diffs.diffOf(any(), any())).thenAnswer((_) async => 'DIFF');
  }

  void stubReviewer(AgentOutcome Function(String key) answer) {
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    ).thenAnswer(
      (Invocation i) async => answer(i.namedArguments[#key] as String),
    );
  }

  List<String> reviewerKeys() => <String>[
    for (final dynamic k in verify(
      () => agents.runFixed(
        key: captureAny(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    ).captured)
      k as String,
  ];

  ReviewBook skepticBook() =>
      verify(() => skeptic.challengeFindings('quality', captureAny(), any()))
              .captured
              .single
          as ReviewBook;

  test('a multi-file quality batch the reviewer finishes is kept whole: one '
      'B1 launch, findings sourced to B1, no split (A28)', () async {
    stubQualityBatches(<List<String>>[
      <String>[qa, qb],
    ]);
    stubReviewer(
      (String key) => AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{
          'findings': <Object?>[rawFinding('x')],
        },
      ),
    );

    await build().runReview('quality');

    expect(reviewerKeys(), <String>['review/quality/B1']);
    final ReviewBook book = skepticBook();
    expect(book.state.reviewed, <String>['B1']);
    expect(book.state.complete, isTrue);
    expect(
      <(String, String)>[
        for (final Finding f in book.state.findings) (f.id, f.source),
      ],
      <(String, String)>[('Q1', 'B1')],
    );
  });

  test('a single-file quality batch whose reviewer returns no structured '
      'output is accepted without a split (A28)', () async {
    stubQualityBatches(<List<String>>[
      <String>[qa],
    ]);
    stubReviewer((String key) => const AgentOutcome(sessionId: 's'));

    await build().runReview('quality');

    expect(reviewerKeys(), <String>['review/quality/B1']);
    final ReviewBook book = skepticBook();
    expect(book.state.reviewed, <String>['B1']);
    expect(book.state.findings, isEmpty);
    expect(book.state.complete, isTrue);
  });

  test('a quality stage with no batches launches no reviewer and completes '
      'with nothing reviewed (A15)', () async {
    stubQualityBatches(const <List<String>>[]);
    stubReviewer((String key) => const AgentOutcome(sessionId: 's'));

    await build().runReview('quality');

    verifyNever(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    );
    final ReviewBook book = skepticBook();
    expect(book.state.reviewed, isEmpty);
    expect(book.state.complete, isTrue);
  });

  test('a batch outside every package names its directory in the reviewer '
      'brief (A15)', () async {
    stubQualityBatches(<List<String>>[
      <String>['docs/guide.md'],
    ]);
    stubReviewer((String key) => const AgentOutcome(sessionId: 's'));

    await build().runReview('quality');

    final String brief =
        verify(
              () => agents.runFixed(
                key: any(named: 'key'),
                role: any(named: 'role'),
                brief: captureAny(named: 'brief'),
                inlined: any(named: 'inlined'),
                overrunOk: any(named: 'overrunOk'),
              ),
            ).captured.single
            as String;
    expect(brief, contains('This batch of the chain diff, below: docs. '));
  });
}
