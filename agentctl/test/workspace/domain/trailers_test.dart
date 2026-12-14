import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:test/test.dart';

void main() {
  test('a commit with one Finding trailer lists that single id', () {
    final List<TrailerCommit> commits = parseLog(
      'abcdef12\x1fsubject\x1fAgent-Finding: C-1\x1e',
    );

    expect(commits.single.findings, <String>['C-1']);
  });

  test('a commit with a batched Finding trailer lists every id', () {
    final List<TrailerCommit> commits = parseLog(
      'abcdef12\x1fsubject\x1fAgent-Finding: C-1, C-2,C-3\x1e',
    );

    expect(commits.single.findings, <String>['C-1', 'C-2', 'C-3']);
  });

  test('a commit with no Finding trailer lists no ids', () {
    expect(
      const TrailerCommit('abcdef12', 's', <String, String>{}).findings,
      isEmpty,
    );
  });

  test('a batched Finding trailer round-trips through render and parse', () {
    final String text = renderTrailers(<String, String>{
      'Phase': 'review-fix',
      'Finding': 'C-1, C-2',
    });

    expect(parseTrailers(text)['Finding'], 'C-1, C-2');
  });
}
