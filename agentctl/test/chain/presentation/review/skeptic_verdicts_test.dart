import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/skeptic_unit.dart';

const List<String?> Function(String brief) _kIds = briefIds;

Finding _finding(String id, {String source = '01-01'}) =>
    skepticFinding(id, source: source);

Map<String, Object?> _verdict(String id, bool refuted, [String why = 'r']) =>
    <String, Object?>{'id': id, 'refuted': refuted, 'reasoning': why};

AgentOutcome _outcome(List<Map<String, Object?>> verdicts) => AgentOutcome(
  sessionId: 's',
  structured: <String, Object?>{'verdicts': verdicts},
);

class _Setup extends SkepticUnit {
  _Setup(List<Finding> findings)
    : book = ReviewBook(ReviewState(findings: findings));

  final ReviewBook book;
  final List<String> keys = <String>[];
  final List<String> briefs = <String>[];
  final List<ReviewState> saved = <ReviewState>[];

  void answer(List<Object> outcomes) {
    final List<Object> queue = <Object>[...outcomes];
    stubLaunches((String key, Role role, String brief) async {
      keys.add(key);
      briefs.add(brief);
      final Object next = queue.removeAt(0);
      if (next is AgentOutcome) {
        return next;
      }
      // ignore: only_throw_errors
      throw next;
    });
  }

  Future<void> challenge() =>
      skeptic.challengeFindings('spec', book, saved.add);

  Finding found(String id) =>
      book.state.findings.firstWhere((Finding f) => f.id == id);

  List<VerdictRow> get rows =>
      unit.ledger.rows().whereType<VerdictRow>().toList();
}

void main() {
  setUpAll(() => registerFallbackValue(role('skeptic')));

  test('each verdict sets refuted, reasoning and challenged and records a row in finding order (A15)', () async {
    final _Setup s = _Setup(<Finding>[_finding('S1'), _finding('S2')])
      ..answer(<Object>[
        _outcome(<Map<String, Object?>>[
          _verdict('S2', false, 'holds'),
          _verdict('S1', true, 'wrong'),
        ]),
      ]);

    await s.challenge();

    expect(s.found('S1').refuted, isTrue);
    expect(s.found('S1').skeptic, 'wrong');
    expect(s.found('S1').challenged, isTrue);
    expect(s.found('S2').refuted, isFalse);
    expect(s.found('S2').skeptic, 'holds');
    expect(s.found('S2').challenged, isTrue);
    expect(
      s.rows.map((VerdictRow r) => (r.stage, r.id, r.refuted, r.source)),
      <(String, String, bool, String)>[
        ('spec', 'S2', false, '01-01'),
        ('spec', 'S1', true, '01-01'),
      ],
    );
  });

  test('a missing verdict gets one retry carrying only its id, and that verdict is applied (A15)', () async {
    final _Setup s = _Setup(<Finding>[_finding('S1'), _finding('S2')])
      ..answer(<Object>[
        _outcome(<Map<String, Object?>>[_verdict('S1', false)]),
        _outcome(<Map<String, Object?>>[_verdict('S2', true, 'late')]),
      ]);

    await s.challenge();

    expect(s.keys, <String>[
      'review/spec/01-01-skeptic',
      'review/spec/01-01-skeptic-retry',
    ]);
    expect(_kIds(s.briefs[0]), <String>['S1', 'S2']);
    expect(_kIds(s.briefs[1]), <String>['S2']);
    expect(s.found('S2').refuted, isTrue);
    expect(s.found('S2').skeptic, 'late');
    expect(s.found('S2').challenged, isTrue);
  });

  test('a finding still without a verdict after retry is confirmed, not refuted (A15)', () async {
    final _Setup s = _Setup(<Finding>[_finding('S1'), _finding('S2')])
      ..answer(<Object>[
        _outcome(<Map<String, Object?>>[_verdict('S1', true)]),
        _outcome(<Map<String, Object?>>[]),
      ]);

    await s.challenge();

    expect(s.keys, hasLength(2));
    expect(s.found('S2').refuted, isFalse);
    expect(s.found('S2').skeptic, 'no verdict returned');
    expect(s.found('S2').challenged, isTrue);
    expect(s.rows.map((VerdictRow r) => (r.id, r.refuted)), <(String, bool)>[
      ('S1', true),
      ('S2', false),
    ]);
  });

  test('a verdict for an id outside the launched group is logged as ignored '
      'and records no row (A15)', () async {
    final _Setup s = _Setup(<Finding>[_finding('S1')])
      ..answer(<Object>[
        _outcome(<Map<String, Object?>>[
          _verdict('S1', false),
          _verdict('S9', true),
        ]),
      ]);

    await s.challenge();

    expect(
      s.unit.log,
      contains(
        '  review/spec/01-01-skeptic: verdict for unknown finding S9 ignored',
      ),
    );
    expect(s.rows.map((VerdictRow r) => r.id), <String>['S1']);
    expect(s.book.state.findings.map((Finding f) => f.id), <String>['S1']);
  });

  test('save gets the book after each launch, so the first group is saved if the second throws (A15)', () async {
    final _Setup s =
        _Setup(<Finding>[_finding('S1'), _finding('S2', source: '01-02')])
          ..answer(<Object>[
            _outcome(<Map<String, Object?>>[_verdict('S1', true, 'first')]),
            StateError('x'),
          ]);

    await expectLater(s.challenge(), throwsA(isA<StateError>()));

    expect(s.keys, <String>[
      'review/spec/01-01-skeptic',
      'review/spec/01-02-skeptic',
    ]);
    final List<Finding> last = s.saved.last.findings;
    expect(last.firstWhere((Finding f) => f.id == 'S1').challenged, isTrue);
    expect(last.firstWhere((Finding f) => f.id == 'S1').skeptic, 'first');
    expect(last.firstWhere((Finding f) => f.id == 'S2').challenged, isFalse);
  });

  test(
    'a verdict row carries the finding category, title, file and rule (#920)',
    () async {
      final _Setup s =
          _Setup(<Finding>[
            const Finding(
              id: 'S1',
              source: '01-01',
              data: <String, Object?>{
                'title': 'T',
                'file': 'packages/demo/lib/a.dart',
                'category': 'tests',
                'rule': 'smriti/clock',
              },
            ),
          ])..answer(<Object>[
            _outcome(<Map<String, Object?>>[_verdict('S1', false)]),
          ]);

      await s.challenge();

      expect(
        s.rows.map(
          (VerdictRow r) => (r.category, r.title, r.file, r.rule, r.refuted),
        ),
        <(String, String, String, String, bool)>[
          ('tests', 'T', 'packages/demo/lib/a.dart', 'smriti/clock', false),
        ],
      );
    },
  );

  test('a finding without category, title, file or rule records empty strings, never null (#920)', () async {
    final _Setup s =
        _Setup(<Finding>[
          const Finding(id: 'S1', source: '01-01', data: <String, Object?>{}),
        ])..answer(<Object>[
          _outcome(<Map<String, Object?>>[_verdict('S1', false)]),
        ]);

    await s.challenge();

    expect(
      s.rows.map((VerdictRow r) => (r.category, r.title, r.file, r.rule)),
      <(String, String, String, String)>[('', '', '', '')],
    );
  });

  test('the no-verdict fallback row still carries the finding category, title, file and rule (#920)', () async {
    final _Setup s =
        _Setup(<Finding>[
          const Finding(
            id: 'S1',
            source: '01-01',
            data: <String, Object?>{
              'title': 'Missing',
              'file': 'packages/demo/lib/b.dart',
              'category': 'correctness',
              'rule': 'smriti/no_null',
            },
          ),
        ])..answer(<Object>[
          _outcome(<Map<String, Object?>>[]),
          _outcome(<Map<String, Object?>>[]),
        ]);

    await s.challenge();

    expect(s.found('S1').skeptic, 'no verdict returned');
    expect(
      s.rows.map(
        (VerdictRow r) => (r.category, r.title, r.file, r.rule, r.refuted),
      ),
      <(String, String, String, String, bool)>[
        (
          'correctness',
          'Missing',
          'packages/demo/lib/b.dart',
          'smriti/no_null',
          false,
        ),
      ],
    );
  });
}
