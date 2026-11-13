import 'package:agentctl/src/agents/domain/entities/agent_entities.dart';
import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:test/test.dart';

AgentOutcome _outcome(List<Map<String, Object?>>? findings) => AgentOutcome(
  sessionId: 's',
  structured: findings == null ? null : {'findings': findings},
);

Finding _finding(String id) => Finding(id: id, data: {'title': 'title $id'});

void main() {
  test('addFindings numbers new findings after the existing ones with the '
      "prefix and sets each one's source (A15)", () {
    final book = ReviewBook(
      ReviewState(findings: [_finding('S1'), _finding('S2'), _finding('S3')]),
    );

    book.addFindings(
      'S',
      _outcome([
        {'title': 'a'},
        {'title': 'b'},
        {'title': 'c'},
      ]),
      '01-02',
    );

    final added = book.state.findings.skip(3).toList();
    expect(book.state.findings.map((f) => f.id), [
      'S1',
      'S2',
      'S3',
      'S4',
      'S5',
      'S6',
    ]);
    expect(added.map((f) => f.data['title']), ['a', 'b', 'c']);
    expect(added.map((f) => f.source), ['01-02', '01-02', '01-02']);
  });

  test('addFindings of an outcome with no findings adds none (A15)', () {
    final book = ReviewBook(ReviewState(findings: [_finding('S1')]));

    book
      ..addFindings('S', _outcome(null), '01-01')
      ..addFindings('S', _outcome([]), '01-01');

    expect(book.state.findings, [_finding('S1')]);
  });

  test('put replaces the finding with the same id, keeps the others in order '
      'and returns the new one (A15)', () {
    final book = ReviewBook(
      ReviewState(findings: [_finding('S1'), _finding('S2'), _finding('S3')]),
    );
    final refuted = _finding('S2').copyWith(refuted: true, skeptic: 'no');

    final returned = book.put(refuted);

    expect(returned, refuted);
    expect(book.state.findings, [_finding('S1'), refuted, _finding('S3')]);
  });

  test('markReviewed appends the unit; markComplete and markPosted set '
      'complete and posted (A15)', () {
    final book = ReviewBook(const ReviewState(findings: []));
    expect(book.state.complete, isFalse);
    expect(book.state.posted, isFalse);

    book
      ..markReviewed('01-01')
      ..markReviewed('01-02');
    expect(book.state.reviewed, ['01-01', '01-02']);
    expect(book.state.complete, isFalse);
    expect(book.state.posted, isFalse);

    book.markComplete();
    expect(book.state.complete, isTrue);
    expect(book.state.posted, isFalse);

    book.markPosted();
    expect(book.state.posted, isTrue);
    expect(book.state.reviewed, ['01-01', '01-02']);
  });
}
