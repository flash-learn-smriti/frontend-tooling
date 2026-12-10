import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/rule_ids.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/review/review_pipeline.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kBase = 'base1234';
const String _kDir = 'docs/specs/topic/chains/01-first';

Map<String, Object?> _finding(String title) => <String, Object?>{
  'title': title,
  'file': 'packages/demo/lib/demo.dart',
  'line': 3,
  'category': 'correctness',
  'comment': 'c',
};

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
  late List<ReviewState> saved;
  late Map<String, List<Map<String, Object?>>> findingsByKey;
  late List<String> roleNames;
  late Set<String> overrunKeys;

  setUpAll(() {
    registerFallbackValue(ReviewBook(const ReviewState(findings: <Finding>[])));
    registerFallbackValue((ReviewState _) {});
    registerFallbackValue(role('spec-reviewer'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  Step stepOf(String id, {String tdd = 'strict'}) => Step.parse(
    '$_kDir/$id-first.md',
    stepFile(id: id, tdd: tdd, stubs: tdd == 'strict' ? 'int answer();' : ''),
  );

  setUp(() {
    final List<Step> steps = <Step>[
      stepOf('01-01'),
      stepOf('01-02'),
      stepOf('01-03', tdd: 'characterize'),
    ];
    u = RunUnit(
      plan: Plan(
        'topic',
        'docs/specs/topic',
        <Chain>[Chain(1, _kDir, steps)],
        <String>{},
        <String>[],
        format: 2,
      ),
    );
    steps.forEach(u.seed);
    agents = MockAgentLauncher();
    diffs = MockReviewDiffs();
    skeptic = MockSkeptic();
    poster = MockReviewPoster();
    fixer = MockFindingFixer();
    chainGate = MockChainGate();
    committer = MockCommitter();
    reporter = MockGitHubReporter();
    lessons = MockLessons();
    saved = <ReviewState>[];
    findingsByKey = <String, List<Map<String, Object?>>>{};
    roleNames = <String>[];
    overrunKeys = <String>{};
    when(() => committer.chainBase()).thenAnswer((_) async => _kBase);
    when(() => lessons.forRole(any())).thenReturn('LESSONS');
    when(() => diffs.inlineDiff(any(), any())).thenAnswer(
      (Invocation i) async => 'INLINE ${i.positionalArguments.join('..')}',
    );
    when(() => diffs.diffOf(any(), any())).thenAnswer(
      (Invocation i) async =>
          'DIFF ${(i.positionalArguments[1] as List<dynamic>).join(',')}',
    );
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    ).thenAnswer((Invocation i) async {
      final String key = i.namedArguments[#key] as String;
      roleNames.add((i.namedArguments[#role] as Role).name);
      if (overrunKeys.contains(key)) {
        if (i.namedArguments[#overrunOk] != true) {
          throw Halt('review', 'run limit at $key');
        }
        return const AgentOutcome(sessionId: 's', subtype: 'budget_exceeded');
      }
      return AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{
          'findings': findingsByKey[key] ?? const <dynamic>[],
        },
      );
    });
    when(() => skeptic.challengeFindings(any(), any(), any()))
        .thenAnswer((_) async {});
    when(() => poster.postReview(any(), any())).thenAnswer((_) async {});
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

  Future<ReviewBook> conduct(String stage, [ReviewState? from]) async {
    final ReviewBook book = ReviewBook(
      from ?? const ReviewState(findings: <Finding>[]),
    );
    await build().conductReview(stage, book, saved.add);
    return book;
  }

  List<(String, String)> launched() {
    final List<dynamic> c = verify(
      () => agents.runFixed(
        key: captureAny(named: 'key'),
        role: any(named: 'role'),
        brief: captureAny(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    ).captured;
    return <(String, String)>[
      for (int i = 0; i < c.length; i += 2)
        (c[i] as String, c[i + 1] as String),
    ];
  }

  void commitBoth() {
    u
      ..commit('aaaaaaa1', '01-01', 'impl')
      ..commit('aaaaaaa2', '01-01', 'polish')
      ..commit('bbbbbbb1', '01-02', 'impl');
  }

  test('spec review launches only chain-committed steps, skips characterize, '
      'marks all reviewed (A15)', () async {
    u
      ..commit('aaaaaaa1', '01-01', 'impl')
      ..commit('ccccccc1', '01-03', 'impl')
      ..commit('ddddddd1', '01-02', 'impl', chain: '02');

    final ReviewBook book = await conduct('spec');

    expect(
      <String>[for (final (String, String) c in launched()) c.$1],
      <String>['review/spec/01-01'],
    );
    expect(roleNames, <String>['spec-reviewer']);
    expect(book.state.reviewed, <String>['01-01', '01-02']);
    expect(book.state.complete, isTrue);
    expect(saved.last.complete, isTrue);
  });

  test('a spec-reviewer brief carries the step text, inline diff and later '
      "steps' ids and paths (A15)", () async {
    commitBoth();

    await conduct('spec');

    final String brief = launched().first.$2;
    expect(brief, contains(stepFile(id: '01-01')));
    expect(brief, contains('INLINE aaaaaaa1^..aaaaaaa2'));
    expect(brief, contains('01-02 Step 01-02 (`$_kDir/01-02-first.md`)'));
    expect(brief, contains('01-03 Step 01-03 (`$_kDir/01-03-first.md`)'));
    expect(brief, isNot(contains('01-01 Step 01-01 (`')));
  });

  test('a spec-reviewer brief lists the shipped rule ids (A15)', () async {
    commitBoth();

    await conduct('spec');

    final String brief = launched().first.$2;
    expect(brief, contains('Shipped rule ids'));
    expect(brief, contains(shippedRuleList()));
  });

  test('a spec-reviewer brief lists the shipped rule ids before the ground '
      'rules (A15)', () async {
    commitBoth();

    await conduct('spec');

    final String brief = launched().first.$2;
    expect(brief.indexOf('Shipped rule ids'), isNonNegative);
    expect(
      brief.indexOf('Shipped rule ids'),
      lessThan(brief.indexOf('Ground rules')),
    );
  });

  test('a saved state with 01-01 reviewed launches only 01-02 and saves each '
      'step (A15)', () async {
    commitBoth();

    await conduct(
      'spec',
      const ReviewState(findings: <Finding>[], reviewed: <String>['01-01']),
    );

    expect(
      <String>[for (final (String, String) c in launched()) c.$1],
      <String>['review/spec/01-02'],
    );
    expect(saved.map((ReviewState s) => s.reviewed), <List<String>>[
      <String>['01-01', '01-02'],
      <String>['01-01', '01-02'],
    ]);
    expect(saved.map((ReviewState s) => s.complete), <bool>[false, true]);
  });

  test('quality review launches a reviewer per unreviewed batch with its diff '
      '(A15)', () async {
    when(() => diffs.qualityBatches(_kBase)).thenAnswer(
      (_) async => <List<String>>[
        <String>['packages/demo/lib/a.dart'],
        <String>['packages/demo/lib/b.dart'],
        <String>['packages/demo/lib/c.dart'],
      ],
    );

    await conduct(
      'quality',
      const ReviewState(findings: <Finding>[], reviewed: <String>['B2']),
    );

    final List<(String, String)> calls = launched();
    expect(
      <String>[for (final (String, String) c in calls) c.$1],
      <String>['review/quality/B1', 'review/quality/B3'],
    );
    expect(roleNames, <String>['quality-reviewer', 'quality-reviewer']);
    expect(calls[0].$2, contains('DIFF packages/demo/lib/a.dart'));
    expect(calls[0].$2, isNot(contains('lib/c.dart')));
    expect(calls[1].$2, contains('DIFF packages/demo/lib/c.dart'));
    expect(calls[1].$2, isNot(contains('lib/a.dart')));
  });

  test('findings are added as S<n> with the step as source, or Q<n> with the '
      'batch as source (A15)', () async {
    commitBoth();
    findingsByKey['review/spec/01-01'] = <Map<String, Object?>>[
      _finding('a'),
      _finding('b'),
    ];

    final ReviewBook spec = await conduct('spec');

    expect(
      <(String, String)>[
        for (final Finding f in spec.state.findings) (f.id, f.source),
      ],
      <(String, String)>[('S1', '01-01'), ('S2', '01-01')],
    );

    when(() => diffs.qualityBatches(_kBase)).thenAnswer(
      (_) async => <List<String>>[
        <String>['packages/demo/lib/a.dart'],
        <String>['packages/demo/lib/b.dart'],
      ],
    );
    findingsByKey['review/quality/B1'] = <Map<String, Object?>>[_finding('c')];
    findingsByKey['review/quality/B2'] = <Map<String, Object?>>[_finding('d')];

    final ReviewBook quality = await conduct('quality');

    expect(
      <(String, String)>[
        for (final Finding f in quality.state.findings) (f.id, f.source),
      ],
      <(String, String)>[('Q1', 'B1'), ('Q2', 'B2')],
    );
  });

  const String a = 'packages/demo/lib/a.dart';
  const String b = 'packages/demo/lib/b.dart';
  const String c = 'packages/demo/lib/c.dart';

  void threeFileBatch2() {
    when(() => diffs.qualityBatches(_kBase)).thenAnswer(
      (_) async => <List<String>>[
        <String>['packages/demo/lib/x.dart'],
        <String>[a, b, c],
      ],
    );
  }

  List<String> keys() => <String>[
    for (final (String, String) l in launched()) l.$1,
  ];

  test('a quality batch whose reviewer overruns is re-reviewed as B<n>a and '
      'B<n>b (A28)', () async {
    threeFileBatch2();
    overrunKeys = <String>{'review/quality/B2'};

    await conduct('quality');

    final List<(String, String)> calls = launched();
    expect(
      <String>[for (final (String, String) l in calls) l.$1],
      <String>[
        'review/quality/B1',
        'review/quality/B2',
        'review/quality/B2a',
        'review/quality/B2b',
      ],
    );
    final String first = calls[2].$2;
    expect(first, contains('half a of batch 2 of 2'));
    expect(first, contains('DIFF $a,$b'));
    expect(first, isNot(contains('lib/c.dart')));
    final String second = calls[3].$2;
    expect(second, contains('half b of batch 2 of 2'));
    expect(second, contains('DIFF $c'));
    expect(second, isNot(contains('lib/a.dart')));
  });

  test("the halves' findings carry their half as source, and B<n> is marked "
      'reviewed after both (A28)', () async {
    threeFileBatch2();
    overrunKeys = <String>{'review/quality/B2'};
    findingsByKey['review/quality/B2a'] = <Map<String, Object?>>[_finding('p')];
    findingsByKey['review/quality/B2b'] = <Map<String, Object?>>[_finding('q')];

    final ReviewBook book = await conduct('quality');

    expect(
      <(String, String)>[
        for (final Finding f in book.state.findings) (f.id, f.source),
      ],
      <(String, String)>[('Q1', 'B2a'), ('Q2', 'B2b')],
    );
    expect(
      book.state.reviewed,
      orderedEquals(<String>['B1', 'B2-split', 'B2a', 'B2b', 'B2']),
    );
    expect(
      book.state.reviewed.indexOf('B2'),
      greaterThan(book.state.reviewed.indexOf('B2b')),
    );
  });

  test('a half whose reviewer overruns halts as today (A28)', () async {
    threeFileBatch2();
    overrunKeys = <String>{'review/quality/B2', 'review/quality/B2a'};

    await expectLater(conduct('quality'), throwsA(isA<Halt>()));

    expect(keys(), <String>[
      'review/quality/B1',
      'review/quality/B2',
      'review/quality/B2a',
    ]);
  });

  test(
    'a one-file batch whose reviewer overruns halts as today (A28)',
    () async {
      threeFileBatch2();
      overrunKeys = <String>{'review/quality/B1'};

      await expectLater(conduct('quality'), throwsA(isA<Halt>()));

      expect(keys(), <String>['review/quality/B1']);
    },
  );

  test('a saved state with B2a reviewed, or B2-split, launches only the halves '
      'still due (A28)', () async {
    threeFileBatch2();

    await conduct(
      'quality',
      const ReviewState(findings: <Finding>[], reviewed: <String>['B1', 'B2a']),
    );

    expect(keys(), <String>['review/quality/B2b']);

    clearInteractions(agents);
    await conduct(
      'quality',
      const ReviewState(
        findings: <Finding>[],
        reviewed: <String>['B1', 'B2-split'],
      ),
    );

    expect(keys(), <String>['review/quality/B2a', 'review/quality/B2b']);
  });

  test('runReview with a saved complete state launches no reviewer and goes on '
      'to the skeptic (A15)', () async {
    u.files.write(
      u.paths.review('01', 'spec'),
      jsonEncode(
        const ReviewState(
          findings: <Finding>[],
          reviewed: <String>['01-01', '01-02'],
          complete: true,
        ).toJson(),
      ),
    );

    await build().runReview('spec');

    verifyNever(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
      ),
    );
    verify(() => skeptic.challengeFindings('spec', any(), any())).called(1);
  });
}
