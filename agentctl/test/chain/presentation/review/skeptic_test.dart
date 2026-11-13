import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/skeptic_unit.dart';

class _Launch {
  _Launch(this.key, this.role, this.brief);

  final String key;
  final String role;
  final String brief;
}

final _ids = briefIds;
final _finding = skepticFinding;

class _Setup extends SkepticUnit {
  _Setup({super.budgets}) {
    stubLaunches((key, role, brief) async {
      launches.add(_Launch(key, role.name, brief));
      return AgentOutcome(
        sessionId: 's',
        structured: {
          'verdicts': [
            for (final id in _ids(brief))
              {'id': id, 'refuted': true, 'reasoning': 'r'},
          ],
        },
      );
    });
  }

  final launches = <_Launch>[];
  final saved = <ReviewState>[];

  Future<void> challenge(String stage, List<Finding> findings) =>
      skeptic.challengeFindings(
        stage,
        ReviewBook(ReviewState(findings: findings)),
        saved.add,
      );
}

void main() {
  setUpAll(() => registerFallbackValue(role('skeptic')));

  test('three unchallenged findings of step 01-01 get one skeptic launch '
      'keyed review/spec/01-01-skeptic whose brief lists all three ids and '
      "carries that step's diff (A15)", () async {
    final s = _Setup();

    await s.challenge('spec', [
      for (final id in ['S1', 'S2', 'S3']) _finding(id, source: '01-01'),
    ]);

    expect(s.launches.map((l) => l.key), ['review/spec/01-01-skeptic']);
    expect(s.launches.single.role, 'skeptic');
    final brief = s.launches.single.brief;
    expect(_ids(brief), ['S1', 'S2', 'S3']);
    expect(brief, contains("The step's diff"));
    expect(brief, contains('diff of 01-01'));
    verify(() => s.diffs.unitDiff('spec', '01-01', 'base')).called(1);
  });

  test('findings of steps 01-01 and 01-02 get two launches in step order, '
      'each brief with only its own ids and its own diff (A15)', () async {
    final s = _Setup();

    await s.challenge('spec', [
      _finding('S1', source: '01-01'),
      _finding('S2', source: '01-02'),
      _finding('S3', source: '01-01'),
    ]);

    expect(s.launches.map((l) => l.key), [
      'review/spec/01-01-skeptic',
      'review/spec/01-02-skeptic',
    ]);
    final first = s.launches[0].brief;
    expect(_ids(first), ['S1', 'S3']);
    expect(first, contains('diff of 01-01'));
    expect(first, isNot(contains('diff of 01-02')));
    final second = s.launches[1].brief;
    expect(_ids(second), ['S2']);
    expect(second, contains('diff of 01-02'));
    expect(second, isNot(contains('diff of 01-01')));
  });

  test('quality findings of batches B1 and B2 launch '
      "review/quality/B1-skeptic then review/quality/B2-skeptic under 'The "
      "diff' (A15)", () async {
    final s = _Setup();

    await s.challenge('quality', [
      _finding('Q1', source: 'B1'),
      _finding('Q2', source: 'B2'),
    ]);

    expect(s.launches.map((l) => l.key), [
      'review/quality/B1-skeptic',
      'review/quality/B2-skeptic',
    ]);
    expect(s.launches[0].brief, contains('The diff'));
    expect(s.launches[0].brief, isNot(contains("The step's diff")));
    expect(s.launches[0].brief, contains('diff of B1'));
    expect(s.launches[1].brief, contains('diff of B2'));
  });

  test('with skeptic_batch 8, ten findings of one step launch S1 to S8, '
      'then S9 and S10 as review/spec/01-01-skeptic-2 (A15)', () async {
    final s = _Setup(budgets: const Budgets(skepticBatch: 8));

    await s.challenge('spec', [
      for (var i = 1; i <= 10; i++) _finding('S$i', source: '01-01'),
    ]);

    expect(s.launches.map((l) => l.key), [
      'review/spec/01-01-skeptic',
      'review/spec/01-01-skeptic-2',
    ]);
    expect(_ids(s.launches[0].brief), [for (var i = 1; i <= 8; i++) 'S$i']);
    expect(_ids(s.launches[1].brief), ['S9', 'S10']);
  });

  test('challenged findings are skipped, and with every finding challenged '
      'there is no launch (A15)', () async {
    final s = _Setup();

    await s.challenge('spec', [
      _finding('S1', source: '01-01', challenged: true),
      _finding('S2', source: '01-01'),
    ]);

    expect(s.launches, hasLength(1));
    expect(_ids(s.launches.single.brief), ['S2']);

    final none = _Setup();
    await none.challenge('spec', [
      _finding('S1', source: '01-01', challenged: true),
      _finding('S2', source: '01-02', challenged: true),
    ]);

    expect(none.launches, isEmpty);
  });

  test('findings without a source are challenged one per launch with an '
      'empty diff (A15)', () async {
    final s = _Setup();

    await s.challenge('spec', [_finding('S1'), _finding('S2')]);

    expect(s.launches.map((l) => l.key), [
      'review/spec/S1-skeptic',
      'review/spec/S2-skeptic',
    ]);
    expect(_ids(s.launches[0].brief), ['S1']);
    expect(_ids(s.launches[1].brief), ['S2']);
    expect(s.launches[1].brief, isNot(contains('diff of')));
    verifyNever(() => s.diffs.unitDiff(any(), any(), any()));
  });
}
