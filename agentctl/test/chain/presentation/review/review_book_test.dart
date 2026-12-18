import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:test/test.dart';

AgentOutcome _outcome(List<Map<String, Object?>>? findings) => AgentOutcome(
  sessionId: 's',
  structured: findings == null ? null : <String, Object?>{'findings': findings},
);

Finding _finding(String id) =>
    Finding(id: id, data: <String, Object?>{'title': 'title $id'});

void main() {
  test('addFindings numbers new findings after existing ones with the prefix '
      'and sets source (A15)', () {
    final ReviewBook book =
        ReviewBook(
          ReviewState(
            findings: <Finding>[_finding('S1'), _finding('S2'), _finding('S3')],
          ),
        )..addFindings(
          'S',
          _outcome(<Map<String, Object?>>[
            <String, Object?>{'title': 'a'},
            <String, Object?>{'title': 'b'},
            <String, Object?>{'title': 'c'},
          ]),
          '01-02',
        );

    final List<Finding> added = book.state.findings.skip(3).toList();
    expect(book.state.findings.map((Finding f) => f.id), <String>[
      'S1',
      'S2',
      'S3',
      'S4',
      'S5',
      'S6',
    ]);
    expect(added.map((Finding f) => f.data['title']), <String>['a', 'b', 'c']);
    expect(added.map((Finding f) => f.source), <String>[
      '01-02',
      '01-02',
      '01-02',
    ]);
  });

  test('addFindings of an outcome with no findings adds none (A15)', () {
    final ReviewBook book =
        ReviewBook(ReviewState(findings: <Finding>[_finding('S1')]))
          ..addFindings('S', _outcome(null), '01-01')
          ..addFindings('S', _outcome(<Map<String, Object?>>[]), '01-01');

    expect(book.state.findings, <Finding>[_finding('S1')]);
  });

  test('put replaces the finding with the same id, keeps the others in order '
      'and returns the new one (A15)', () {
    final ReviewBook book = ReviewBook(
      ReviewState(
        findings: <Finding>[_finding('S1'), _finding('S2'), _finding('S3')],
      ),
    );
    final Finding refuted = _finding('S2')
        .copyWith(refuted: true, skeptic: 'no');

    final Finding returned = book.put(refuted);

    expect(returned, refuted);
    expect(book.state.findings, <Finding>[
      _finding('S1'),
      refuted,
      _finding('S3'),
    ]);
  });

  test('markReviewed appends the unit; markComplete and markPosted set '
      'complete and posted (A15)', () {
    final ReviewBook book = ReviewBook(
      const ReviewState(findings: <Finding>[]),
    );
    expect(book.state.complete, isFalse);
    expect(book.state.posted, isFalse);

    book
      ..markReviewed('01-01')
      ..markReviewed('01-02');
    expect(book.state.reviewed, <String>['01-01', '01-02']);
    expect(book.state.complete, isFalse);
    expect(book.state.posted, isFalse);

    book.markComplete();
    expect(book.state.complete, isTrue);
    expect(book.state.posted, isFalse);

    book.markPosted();
    expect(book.state.posted, isTrue);
    expect(book.state.reviewed, <String>['01-01', '01-02']);
  });
}
