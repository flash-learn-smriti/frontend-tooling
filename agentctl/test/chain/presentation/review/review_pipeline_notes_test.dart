import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/agents/domain/rule_ids.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/review/review_pipeline.dart';
import 'package:agentctl/src/chain/presentation/run/mutation_notes.dart';
import 'package:agentctl/src/chain/presentation/run/run_records.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const String _kBase = 'base1234';

void main() {
  late RunUnit u;
  late MockAgentLauncher agents;
  late MockReviewDiffs diffs;
  late MockLessons lessons;
  late List<String> briefs;

  setUpAll(() {
    registerFallbackValue(role('quality-reviewer'));
  });

  setUp(() {
    u = RunUnit();
    agents = MockAgentLauncher();
    diffs = MockReviewDiffs();
    lessons = MockLessons();
    briefs = <String>[];
    when(() => lessons.forRole(any())).thenReturn('LESSONS');
    when(() => diffs.qualityBatches(_kBase)).thenAnswer(
      (_) async => <List<String>>[
        <String>['packages/demo/lib/a.dart'],
      ],
    );
    when(() => diffs.diffOf(any(), any())).thenAnswer((_) async => 'DIFF');
    when(
      () => agents.runFixed(
        key: any(named: 'key'),
        role: any(named: 'role'),
        brief: any(named: 'brief'),
        inlined: any(named: 'inlined'),
        overrunOk: any(named: 'overrunOk'),
      ),
    ).thenAnswer((Invocation i) async {
      briefs.add(i.namedArguments[#brief] as String);
      return const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{'findings': <dynamic>[]},
      );
    });
  });

  Future<String> qualityBrief() async {
    final MockCommitter committer = MockCommitter();
    when(committer.chainBase).thenAnswer((_) async => _kBase);
    final ReviewPipeline pipeline = ReviewPipeline(
      ctx: u.ctx,
      store: u.store,
      ws: u.ws,
      paths: u.paths,
      agents: agents,
      diffs: diffs,
      skeptic: MockSkeptic(),
      poster: MockReviewPoster(),
      fixer: MockFindingFixer(),
      chainGate: MockChainGate(),
      committer: committer,
      records: RunRecords(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        clock: u.clock,
      ),
      reporter: MockGitHubReporter(),
      lessons: lessons,
    );
    await pipeline.conductReview(
      'quality',
      ReviewBook(const ReviewState(findings: <Finding>[])),
      (ReviewState _) {},
    );
    expect(briefs, hasLength(1));
    return briefs.single;
  }

  test('the quality brief lists the shipped rule ids', () async {
    final String brief = await qualityBrief();

    expect(brief, contains('Shipped rule ids'));
    expect(brief, contains(shippedRuleList()));
  });

  test(
    'the quality brief lists the shipped rule ids before the ground rules',
    () async {
      final String brief = await qualityBrief();

      expect(brief.indexOf('Shipped rule ids'), isNonNegative);
      expect(
        brief.indexOf('Shipped rule ids'),
        lessThan(brief.indexOf('Ground rules')),
      );
    },
  );

  test(
    'a note added by the mutation phase is in the quality brief verbatim',
    () async {
      const String note =
          'Untested hunk in packages/demo/lib/a.dart @@ -1 +1 @@: not testable '
          'through the public API';
      MutationNotes(u.store).add('01-01', note);

      final String brief = await qualityBrief();

      expect(brief, contains('Untested hunks'));
      expect(brief, contains(note));
      final String after = brief.substring(brief.indexOf('Untested hunks'));
      expect(after, isNot(contains('None')));
    },
  );

  test('every disputed hunk is listed in the quality brief', () async {
    MutationNotes(u.store)
      ..add('01-01', 'note about alpha')
      ..add('01-02', 'note about beta');

    final String brief = await qualityBrief();

    expect(brief, contains('note about alpha'));
    expect(brief, contains('note about beta'));
  });

  test('with nothing disputed the section says None', () async {
    final String brief = await qualityBrief();

    expect(brief, contains('Untested hunks'));
    final String after = brief.substring(brief.indexOf('Untested hunks'));
    expect(after, contains('None'));
  });

  test('a fresh run state still shows the notes held on the ledger mutation '
      'row', () async {
    u.ledger.record(
      const LedgerRow.mutation(
        key: '01-01/mutation',
        hunksTried: 4,
        survivors: 1,
        seconds: 9,
        notes: <String>[
          '[01-01] Untested hunk in packages/demo/lib/a.dart @@ -1 +1 @@: gone',
          '[01-01] 3 hunks were skipped and never tested',
        ],
      ),
    );
    expect(u.store.value.mutationNotes, isEmpty);

    final String brief = await qualityBrief();

    final String after = brief.substring(brief.indexOf('Untested hunks'));
    expect(after, contains('Untested hunk in packages/demo/lib/a.dart'));
    expect(after, contains('3 hunks were skipped and never tested'));
    expect(after, isNot(contains('None')));
  });

  test(
    'a ledger mutation row without notes leaves the section at None',
    () async {
      u.ledger.record(
        const LedgerRow.mutation(
          key: '01-01/mutation',
          hunksTried: 4,
          survivors: 0,
          seconds: 9,
        ),
      );

      final String brief = await qualityBrief();

      final String after = brief.substring(brief.indexOf('Untested hunks'));
      expect(after, contains('None'));
    },
  );
}
