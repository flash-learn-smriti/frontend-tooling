import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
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

const List<String?> Function(String brief) _kIds = briefIds;
const Finding Function(String id, {bool challenged, String source}) _kFinding =
    skepticFinding;

class _Setup extends SkepticUnit {
  _Setup() {
    stubLaunches((String key, Role role, String brief) async {
      launches.add(_Launch(key, role.name, brief));
      return AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{
          'verdicts': <Map<String, Object?>>[
            for (final String? id in _kIds(brief))
              <String, Object?>{'id': id, 'refuted': true, 'reasoning': 'r'},
          ],
        },
      );
    });
  }

  final List<_Launch> launches = <_Launch>[];
  final List<ReviewState> saved = <ReviewState>[];

  Future<void> challenge(String stage, List<Finding> findings) =>
      skeptic.challengeFindings(
        stage,
        ReviewBook(ReviewState(findings: findings)),
        saved.add,
      );
}

void main() {
  setUpAll(() => registerFallbackValue(role('skeptic')));

  test(
    'three unchallenged findings of step 01-01 get one skeptic launch (A15)',
    () async {
      final _Setup s = _Setup();

      await s.challenge('spec', <Finding>[
        for (final String id in <String>['S1', 'S2', 'S3'])
          _kFinding(id, source: '01-01'),
      ]);

      expect(s.launches.map((_Launch l) => l.key), <String>[
        'review/spec/01-01-skeptic',
      ]);
      expect(s.launches.single.role, 'skeptic');
      final String brief = s.launches.single.brief;
      expect(_kIds(brief), <String>['S1', 'S2', 'S3']);
      expect(brief, contains("The step's diff"));
      expect(brief, contains('diff of 01-01'));
      verify(() => s.diffs.unitDiff('spec', '01-01', 'base')).called(1);
    },
  );

  test('findings of steps 01-01 and 01-02 get one launch per step, each with its own ids (A15)', () async {
    final _Setup s = _Setup();

    await s.challenge('spec', <Finding>[
      _kFinding('S1', source: '01-01'),
      _kFinding('S2', source: '01-02'),
      _kFinding('S3', source: '01-01'),
    ]);

    expect(s.launches.map((_Launch l) => l.key), <String>[
      'review/spec/01-01-skeptic',
      'review/spec/01-02-skeptic',
    ]);
    final String first = s.launches[0].brief;
    expect(_kIds(first), <String>['S1', 'S3']);
    expect(first, contains('diff of 01-01'));
    expect(first, isNot(contains('diff of 01-02')));
    final String second = s.launches[1].brief;
    expect(_kIds(second), <String>['S2']);
    expect(second, contains('diff of 01-02'));
    expect(second, isNot(contains('diff of 01-01')));
  });

  test('quality findings of batches B1 and B2 launch one skeptic each under The diff (A15)', () async {
    final _Setup s = _Setup();

    await s.challenge('quality', <Finding>[
      _kFinding('Q1', source: 'B1'),
      _kFinding('Q2', source: 'B2'),
    ]);

    expect(s.launches.map((_Launch l) => l.key), <String>[
      'review/quality/B1-skeptic',
      'review/quality/B2-skeptic',
    ]);
    expect(s.launches[0].brief, contains('The diff'));
    expect(s.launches[0].brief, isNot(contains("The step's diff")));
    expect(s.launches[0].brief, contains('diff of B1'));
    expect(s.launches[1].brief, contains('diff of B2'));
  });

  test('with skeptic_batch 8, ten findings of one step launch in batches of 8 and 2 (A15)', () async {
    final _Setup s = _Setup();

    await s.challenge('spec', <Finding>[
      for (int i = 1; i <= 10; i++) _kFinding('S$i', source: '01-01'),
    ]);

    expect(s.launches.map((_Launch l) => l.key), <String>[
      'review/spec/01-01-skeptic',
      'review/spec/01-01-skeptic-2',
    ]);
    expect(_kIds(s.launches[0].brief), <String>[
      for (int i = 1; i <= 8; i++) 'S$i',
    ]);
    expect(_kIds(s.launches[1].brief), <String>['S9', 'S10']);
  });

  test('challenged findings are skipped, and with every finding challenged '
      'there is no launch (A15)', () async {
    final _Setup s = _Setup();

    await s.challenge('spec', <Finding>[
      _kFinding('S1', source: '01-01', challenged: true),
      _kFinding('S2', source: '01-01'),
    ]);

    expect(s.launches, hasLength(1));
    expect(_kIds(s.launches.single.brief), <String>['S2']);

    final _Setup none = _Setup();
    await none.challenge('spec', <Finding>[
      _kFinding('S1', source: '01-01', challenged: true),
      _kFinding('S2', source: '01-02', challenged: true),
    ]);

    expect(none.launches, isEmpty);
  });

  test('findings without a source are challenged one per launch with an '
      'empty diff (A15)', () async {
    final _Setup s = _Setup();

    await s.challenge('spec', <Finding>[_kFinding('S1'), _kFinding('S2')]);

    expect(s.launches.map((_Launch l) => l.key), <String>[
      'review/spec/S1-skeptic',
      'review/spec/S2-skeptic',
    ]);
    expect(_kIds(s.launches[0].brief), <String>['S1']);
    expect(_kIds(s.launches[1].brief), <String>['S2']);
    expect(s.launches[1].brief, isNot(contains('diff of')));
    verifyNever(() => s.diffs.unitDiff(any(), any(), any()));
  });

  test(
    'no pending findings means no chain base lookup and no launch',
    () async {
      final SkepticUnit s = SkepticUnit();

      await s.skeptic.challengeFindings(
        'spec',
        ReviewBook(const ReviewState(findings: <Finding>[])),
        (_) {},
      );

      verifyNever(s.committer.chainBase);
      verifyNever(
        () => s.agents.runFixed(
          key: any(named: 'key'),
          role: any(named: 'role'),
          brief: any(named: 'brief'),
          inlined: any(named: 'inlined'),
        ),
      );
    },
  );

  test('a verdict whose refuted is not a bool is not applied, so the finding '
      'is confirmed after its retry (A15)', () async {
    final SkepticUnit s = SkepticUnit();
    final List<String> keys = <String>[];
    final List<AgentOutcome> replies = <AgentOutcome>[
      const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{
          'verdicts': <Map<String, Object?>>[
            <String, Object?>{'id': 'S1', 'refuted': 'yes', 'reasoning': 'r'},
          ],
        },
      ),
      const AgentOutcome(
        sessionId: 's',
        structured: <String, Object?>{'verdicts': <Map<String, Object?>>[]},
      ),
    ];
    s.stubLaunches((String key, Role role, String brief) async {
      keys.add(key);
      return replies.removeAt(0);
    });
    final ReviewBook book = ReviewBook(
      ReviewState(findings: <Finding>[_kFinding('S1', source: '01-01')]),
    );

    await s.skeptic.challengeFindings('spec', book, (_) {});

    expect(keys, <String>[
      'review/spec/01-01-skeptic',
      'review/spec/01-01-skeptic-retry',
    ]);
    final Finding f = book.state.findings.single;
    expect(f.refuted, isFalse);
    expect(f.skeptic, 'no verdict returned');
    expect(f.challenged, isTrue);
  });

  test('an outcome without structured verdicts counts as no verdict and is '
      'retried (A15)', () async {
    final SkepticUnit s = SkepticUnit();
    final List<String> keys = <String>[];
    s.stubLaunches((String key, Role role, String brief) async {
      keys.add(key);
      return const AgentOutcome(sessionId: 's');
    });
    final ReviewBook book = ReviewBook(
      ReviewState(findings: <Finding>[_kFinding('S1', source: '01-01')]),
    );

    await s.skeptic.challengeFindings('spec', book, (_) {});

    expect(keys, hasLength(2));
    expect(keys.last, 'review/spec/01-01-skeptic-retry');
    final Finding f = book.state.findings.single;
    expect(f.refuted, isFalse);
    expect(f.skeptic, 'no verdict returned');
  });

  test(
    'a verdict without reasoning records an empty skeptic note (A15)',
    () async {
      final SkepticUnit s = SkepticUnit()
        ..stubLaunches((String key, Role role, String brief) async {
          return const AgentOutcome(
            sessionId: 's',
            structured: <String, Object?>{
              'verdicts': <Map<String, Object?>>[
                <String, Object?>{'id': 'S1', 'refuted': true},
              ],
            },
          );
        });
      final ReviewBook book = ReviewBook(
        ReviewState(findings: <Finding>[_kFinding('S1', source: '01-01')]),
      );

      await s.skeptic.challengeFindings('spec', book, (_) {});

      final Finding f = book.state.findings.single;
      expect(f.refuted, isTrue);
      expect(f.skeptic, '');
      expect(f.challenged, isTrue);
    },
  );
}
