import 'dart:convert';

import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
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

const _base = 'base1234';
const _dir = 'docs/specs/topic/chains/01-first';

Map<String, Object?> _finding(String title) => {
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
    registerFallbackValue(ReviewBook(const ReviewState(findings: [])));
    registerFallbackValue((ReviewState _) {});
    registerFallbackValue(role('spec-reviewer'));
    registerFallbackValue(CommitScope(allowed: (_) => true));
  });

  Step stepOf(String id, {String tdd = 'strict'}) => Step.parse(
    '$_dir/$id-first.md',
    stepFile(id: id, tdd: tdd, stubs: tdd == 'strict' ? 'int answer();' : ''),
  );

  setUp(() {
    final steps = [
      stepOf('01-01'),
      stepOf('01-02'),
      stepOf('01-03', tdd: 'characterize'),
    ];
    u = RunUnit(
      plan: Plan(
        'topic',
        'docs/specs/topic',
        [Chain(1, _dir, steps)],
        {},
        [],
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
    saved = [];
    findingsByKey = {};
    roleNames = [];
    overrunKeys = {};
    when(() => committer.chainBase()).thenAnswer((_) async => _base);
    when(() => lessons.forRole(any())).thenReturn('LESSONS');
    when(() => diffs.inlineDiff(any(), any()))
        .thenAnswer((i) async => 'INLINE ${i.positionalArguments.join('..')}');
    when(() => diffs.diffOf(any(), any())).thenAnswer(
      (i) async => 'DIFF ${(i.positionalArguments[1] as List).join(',')}',
    );
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    ).thenAnswer((i) async {
      final key = i.namedArguments[#key] as String;
      roleNames.add((i.namedArguments[#role] as Role).name);
      if (overrunKeys.contains(key)) {
        if (i.namedArguments[#overrunOk] != true) {
          throw Halt('review', 'run limit at $key');
        }
        return const AgentOutcome(sessionId: 's', subtype: 'budget_exceeded');
      }
      return AgentOutcome(
        sessionId: 's',
        structured: {'findings': findingsByKey[key] ?? const []},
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
    final book = ReviewBook(from ?? const ReviewState(findings: []));
    await build().conductReview(stage, book, saved.add);
    return book;
  }

  /// The `key:` and `brief:` of every `runFixed` call, in order.
  List<(String, String)> launched() {
    final c = verify(
      () => agents.runFixed(
        key: captureAny(named: 'key'),
        role: any(named: 'role'),
        brief: captureAny(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    ).captured;
    return [
      for (var i = 0; i < c.length; i += 2)
        (c[i] as String, c[i + 1] as String),
    ];
  }

  void commitBoth() {
    u
      ..commit('aaaaaaa1', '01-01', 'impl')
      ..commit('aaaaaaa2', '01-01', 'polish')
      ..commit('bbbbbbb1', '01-02', 'impl');
  }

  test('the spec review launches spec-reviewer review/spec/<id> only for steps '
      'with commits in this chain, skips characterize steps, marks every step '
      'reviewed and the book complete (A15)', () async {
    u
      ..commit('aaaaaaa1', '01-01', 'impl')
      ..commit('ccccccc1', '01-03', 'impl')
      ..commit('ddddddd1', '01-02', 'impl', chain: '02');

    final book = await conduct('spec');

    expect([for (final c in launched()) c.$1], ['review/spec/01-01']);
    expect(roleNames, ['spec-reviewer']);
    expect(book.state.reviewed, ['01-01', '01-02']);
    expect(book.state.complete, isTrue);
    expect(saved.last.complete, isTrue);
  });

  test("a spec-reviewer brief carries the step file's text, the step's inline "
      "diff and the later steps' ids and paths (A15)", () async {
    commitBoth();

    await conduct('spec');

    final brief = launched().first.$2;
    expect(brief, contains(stepFile(id: '01-01')));
    expect(brief, contains('INLINE aaaaaaa1^..aaaaaaa2'));
    expect(brief, contains('01-02 Step 01-02 (`$_dir/01-02-first.md`)'));
    expect(brief, contains('01-03 Step 01-03 (`$_dir/01-03-first.md`)'));
    expect(brief, isNot(contains('01-01 Step 01-01 (`')));
  });

  test('a saved state with 01-01 reviewed launches only review/spec/01-02, and '
      'save gets the state after each step (A15)', () async {
    commitBoth();

    await conduct('spec', const ReviewState(findings: [], reviewed: ['01-01']));

    expect([for (final c in launched()) c.$1], ['review/spec/01-02']);
    expect(saved.map((s) => s.reviewed), [
      ['01-01', '01-02'],
      ['01-01', '01-02'],
    ]);
    expect(saved.map((s) => s.complete), [false, true]);
  });

  test('the quality review launches quality-reviewer review/quality/B<n> per '
      "batch, each brief with that batch's diff, skipping reviewed batches "
      '(A15)', () async {
    when(() => diffs.qualityBatches(_base)).thenAnswer(
      (_) async => [
        ['packages/demo/lib/a.dart'],
        ['packages/demo/lib/b.dart'],
        ['packages/demo/lib/c.dart'],
      ],
    );

    await conduct('quality', const ReviewState(findings: [], reviewed: ['B2']));

    final calls = launched();
    expect(
      [for (final c in calls) c.$1],
      ['review/quality/B1', 'review/quality/B3'],
    );
    expect(roleNames, ['quality-reviewer', 'quality-reviewer']);
    expect(calls[0].$2, contains('DIFF packages/demo/lib/a.dart'));
    expect(calls[0].$2, isNot(contains('lib/c.dart')));
    expect(calls[1].$2, contains('DIFF packages/demo/lib/c.dart'));
    expect(calls[1].$2, isNot(contains('lib/a.dart')));
  });

  test('findings are added as S<n> with the step as source, or Q<n> with the '
      'batch as source (A15)', () async {
    commitBoth();
    findingsByKey['review/spec/01-01'] = [_finding('a'), _finding('b')];

    final spec = await conduct('spec');

    expect(
      [for (final f in spec.state.findings) (f.id, f.source)],
      [('S1', '01-01'), ('S2', '01-01')],
    );

    when(() => diffs.qualityBatches(_base)).thenAnswer(
      (_) async => [
        ['packages/demo/lib/a.dart'],
        ['packages/demo/lib/b.dart'],
      ],
    );
    findingsByKey['review/quality/B1'] = [_finding('c')];
    findingsByKey['review/quality/B2'] = [_finding('d')];

    final quality = await conduct('quality');

    expect(
      [for (final f in quality.state.findings) (f.id, f.source)],
      [('Q1', 'B1'), ('Q2', 'B2')],
    );
  });

  const a = 'packages/demo/lib/a.dart';
  const b = 'packages/demo/lib/b.dart';
  const c = 'packages/demo/lib/c.dart';

  void threeFileBatch2() {
    when(() => diffs.qualityBatches(_base)).thenAnswer(
      (_) async => [
        ['packages/demo/lib/x.dart'],
        [a, b, c],
      ],
    );
  }

  List<String> keys() => [for (final l in launched()) l.$1];

  test('a quality batch whose reviewer overruns is reviewed again as B<n>a '
      "and B<n>b, each with its half's diff (A28)", () async {
    threeFileBatch2();
    overrunKeys = {'review/quality/B2'};

    await conduct('quality');

    final calls = launched();
    expect(
      [for (final l in calls) l.$1],
      [
        'review/quality/B1',
        'review/quality/B2',
        'review/quality/B2a',
        'review/quality/B2b',
      ],
    );
    final first = calls[2].$2;
    expect(first, contains('half a of batch 2 of 2'));
    expect(first, contains('DIFF $a,$b'));
    expect(first, isNot(contains('lib/c.dart')));
    final second = calls[3].$2;
    expect(second, contains('half b of batch 2 of 2'));
    expect(second, contains('DIFF $c'));
    expect(second, isNot(contains('lib/a.dart')));
  });

  test("the halves' findings carry their half as source, and B<n> is marked "
      'reviewed after both (A28)', () async {
    threeFileBatch2();
    overrunKeys = {'review/quality/B2'};
    findingsByKey['review/quality/B2a'] = [_finding('p')];
    findingsByKey['review/quality/B2b'] = [_finding('q')];

    final book = await conduct('quality');

    expect(
      [for (final f in book.state.findings) (f.id, f.source)],
      [('Q1', 'B2a'), ('Q2', 'B2b')],
    );
    expect(book.state.reviewed, containsAll(['B2a', 'B2b', 'B2']));
    expect(
      book.state.reviewed.indexOf('B2'),
      greaterThan(book.state.reviewed.indexOf('B2b')),
    );
  });

  test('a half whose reviewer overruns halts as today (A28)', () async {
    threeFileBatch2();
    overrunKeys = {'review/quality/B2', 'review/quality/B2a'};

    await expectLater(conduct('quality'), throwsA(isA<Halt>()));

    expect(keys(), [
      'review/quality/B1',
      'review/quality/B2',
      'review/quality/B2a',
    ]);
  });

  test(
    'a one-file batch whose reviewer overruns halts as today (A28)',
    () async {
      threeFileBatch2();
      overrunKeys = {'review/quality/B1'};

      await expectLater(conduct('quality'), throwsA(isA<Halt>()));

      expect(keys(), ['review/quality/B1']);
    },
  );

  test('a saved state with B2a reviewed, or with B2-split, launches only the '
      'halves still due for batch 2 (A28)', () async {
    threeFileBatch2();

    await conduct(
      'quality',
      const ReviewState(findings: [], reviewed: ['B1', 'B2a']),
    );

    expect(keys(), ['review/quality/B2b']);

    clearInteractions(agents);
    await conduct(
      'quality',
      const ReviewState(findings: [], reviewed: ['B1', 'B2-split']),
    );

    expect(keys(), ['review/quality/B2a', 'review/quality/B2b']);
  });

  test('runReview with a saved complete state launches no reviewer and goes on '
      'to the skeptic (A15)', () async {
    u.files.write(
      u.paths.review('01', 'spec'),
      jsonEncode(
        const ReviewState(
          findings: [],
          reviewed: ['01-01', '01-02'],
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
