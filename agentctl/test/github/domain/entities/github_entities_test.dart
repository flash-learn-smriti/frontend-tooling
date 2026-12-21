import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:test/test.dart';

void main() {
  test('a merged pull request is merged and not ready', () {
    const PullRequest pr = PullRequest(1, 'u', 'MERGED');
    expect(pr.merged, isTrue);
    expect(pr.ready, isFalse);
  });

  test('an open non-draft pull request is ready and a draft one is not', () {
    const PullRequest open = PullRequest(1, 'u', 'OPEN');
    const PullRequest draft = PullRequest(1, 'u', 'OPEN', isDraft: true);
    expect(open.ready, isTrue);
    expect(open.merged, isFalse);
    expect(draft.ready, isFalse);
  });

  test('an issue is open only in state OPEN', () {
    expect(const Issue(1, 'u', 'OPEN').open, isTrue);
    expect(const Issue(1, 'u', 'CLOSED').open, isFalse);
  });

  test('pull requests with equal fields are equal and differ when one field '
      'differs (A3)', () {
    // ponytail: Kept non-const because Dart canonicalises `const` instances,
    // which would make equality pass without exercising `==`.
    PullRequest build({String base = 'main', List<int>? linked}) => PullRequest(
      1,
      'u',
      'OPEN',
      base: base,
      head: 'feat',
      headOid: 'abc',
      body: 'b',
      linkedIssues: linked ?? List<int>.of(<int>[2]),
    );
    // lint-allow: smriti/vacuous-asserts — checks == over two separately built values
    expect(build(), build());
    // lint-allow: smriti/vacuous-asserts — checks hashCode over two separately built values
    expect(build().hashCode, build().hashCode);
    expect(build(), isNot(build(base: 'x')));
    expect(build(), isNot(build(linked: <int>[3])));
  });

  test('issues and milestones with equal fields are equal (A3)', () {
    Issue issue(String title) =>
        Issue(1, 'u', 'OPEN', title: title, milestone: 'm');
    // lint-allow: smriti/vacuous-asserts — checks == over two separately built values
    expect(issue('t'), issue('t'));
    expect(issue('t'), isNot(issue('x')));

    Milestone milestone({bool open = true}) =>
        Milestone(1, 't', dueOn: DateTime.utc(2026, 1, 2), open: open);
    // lint-allow: smriti/vacuous-asserts — checks == over two separately built values
    expect(milestone(), milestone());
    expect(milestone(), isNot(milestone(open: false)));
  });
}
