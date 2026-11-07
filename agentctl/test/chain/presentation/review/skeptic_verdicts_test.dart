import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/agents/domain/roles.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/ledger_row.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../../support/skeptic_unit.dart';

final _ids = briefIds;

Finding _finding(String id, {String source = '01-01'}) =>
    skepticFinding(id, source: source);

Map<String, Object?> _verdict(String id, bool refuted, [String why = 'r']) => {
  'id': id,
  'refuted': refuted,
  'reasoning': why,
};

AgentOutcome _outcome(List<Map<String, Object?>> verdicts) =>
    AgentOutcome(sessionId: 's', structured: {'verdicts': verdicts});

class _Setup extends SkepticUnit {
  _Setup(List<Finding> findings)
    : book = ReviewBook(ReviewState(findings: findings));

  final ReviewBook book;
  final keys = <String>[];
  final briefs = <String>[];
  final saved = <ReviewState>[];

  /// Answers each launch with the next of [outcomes]; anything that is not an
  /// outcome is thrown.
  void answer(List<Object> outcomes) {
    final queue = [...outcomes];
    stubLaunches((key, role, brief) async {
      keys.add(key);
      briefs.add(brief);
      final next = queue.removeAt(0);
      if (next is AgentOutcome) return next;
      throw next;
    });
  }

  Future<void> challenge() =>
      skeptic.challengeFindings('spec', book, saved.add);

  Finding found(String id) => book.state.findings.firstWhere((f) => f.id == id);

  List<VerdictRow> get rows =>
      unit.ledger.rows().whereType<VerdictRow>().toList();
}

void main() {
  setUpAll(() => registerFallbackValue(role('skeptic')));

  test("each verdict sets refuted, the skeptic's reasoning and challenged on "
      'its finding and records a verdict row in finding order (A15)', () async {
    final s = _Setup([_finding('S1'), _finding('S2')])
      ..answer([
        _outcome([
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
    expect(s.rows.map((r) => (r.stage, r.id, r.refuted, r.source)), [
      ('spec', 'S2', false, '01-01'),
      ('spec', 'S1', true, '01-01'),
    ]);
  });

  test('a finding left without a verdict gets one retry launch carrying only '
      'its id, and that verdict is applied (A15)', () async {
    final s = _Setup([_finding('S1'), _finding('S2')])
      ..answer([
        _outcome([_verdict('S1', false)]),
        _outcome([_verdict('S2', true, 'late')]),
      ]);

    await s.challenge();

    expect(s.keys, [
      'review/spec/01-01-skeptic',
      'review/spec/01-01-skeptic-retry',
    ]);
    expect(_ids(s.briefs[0]), ['S1', 'S2']);
    expect(_ids(s.briefs[1]), ['S2']);
    expect(s.found('S2').refuted, isTrue);
    expect(s.found('S2').skeptic, 'late');
    expect(s.found('S2').challenged, isTrue);
  });

  test('a finding still without a verdict after the retry is confirmed with '
      "reasoning 'no verdict returned' (A15)", () async {
    final s = _Setup([_finding('S1'), _finding('S2')])
      ..answer([
        _outcome([_verdict('S1', true)]),
        _outcome([]),
      ]);

    await s.challenge();

    expect(s.keys, hasLength(2));
    expect(s.found('S2').refuted, isFalse);
    expect(s.found('S2').skeptic, 'no verdict returned');
    expect(s.found('S2').challenged, isTrue);
    expect(s.rows.map((r) => (r.id, r.refuted)), [('S1', true), ('S2', false)]);
  });

  test('a verdict for an id outside the launched group is logged as ignored '
      'and records no row (A15)', () async {
    final s = _Setup([_finding('S1')])
      ..answer([
        _outcome([_verdict('S1', false), _verdict('S9', true)]),
      ]);

    await s.challenge();

    expect(
      s.unit.log,
      contains(
        '  review/spec/01-01-skeptic: verdict for unknown finding S9 ignored',
      ),
    );
    expect(s.rows.map((r) => r.id), ['S1']);
    expect(s.book.state.findings.map((f) => f.id), ['S1']);
  });

  test("save gets the book after each launch, so the first group's verdicts "
      'are saved when the second launch throws (A15)', () async {
    final s = _Setup([_finding('S1'), _finding('S2', source: '01-02')])
      ..answer([
        _outcome([_verdict('S1', true, 'first')]),
        StateError('x'),
      ]);

    await expectLater(s.challenge(), throwsA(isA<StateError>()));

    expect(s.keys, ['review/spec/01-01-skeptic', 'review/spec/01-02-skeptic']);
    final last = s.saved.last.findings;
    expect(last.firstWhere((f) => f.id == 'S1').challenged, isTrue);
    expect(last.firstWhere((f) => f.id == 'S1').skeptic, 'first');
    expect(last.firstWhere((f) => f.id == 'S2').challenged, isFalse);
  });
}
