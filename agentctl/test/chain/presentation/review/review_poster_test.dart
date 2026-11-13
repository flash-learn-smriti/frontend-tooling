import 'dart:io';

import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/review_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/review/review_poster.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:test/test.dart';

import '../../../support/fake_github.dart';
import '../../../support/mocks.dart';
import '../../../support/run_unit.dart';

const _file = 'packages/demo/lib/demo.dart';

Finding _finding() => const Finding(
  id: 'S1',
  data: {
    'title': 'off by one',
    'file': _file,
    'line': 1,
    'category': 'correctness',
    'body': 'b',
    'spec_ref': 'A1',
  },
  challenged: true,
);

void main() {
  late RunUnit u;
  late FakeGitHub github;
  late ReviewPoster poster;

  setUp(() {
    u = RunUnit();
    github = FakeGitHub();
    for (final name in ['review-summary', 'review-finding']) {
      u.files.write(
        '/w/tool/agentctl/templates/$name.md',
        File('templates/$name.md').readAsStringSync(),
      );
    }
    u.store.update(
      (s) => s.copyWith(pr: const PullRequest(7, 'https://pr/7', 'OPEN')),
    );
    final repo = Repo(
      u.ws,
      environment: const {},
      git: MockGitRepositoryInterface(),
    );
    poster = ReviewPoster(
      ctx: u.ctx,
      store: u.store,
      repo: repo,
      github: github,
      support: RunSupport(
        ctx: u.ctx,
        store: u.store,
        ws: u.ws,
        paths: u.paths,
        repo: repo,
        infra: InfraRetry(clock: u.clock),
        status: u.status,
        clock: u.clock,
      ),
    );
  });

  ReviewBook book(List<Finding> findings) =>
      ReviewBook(ReviewState(findings: findings));

  List<String> reviews() => [
    for (final e in github.events)
      if (e.startsWith('review ')) e,
  ];

  test('a confirmed finding that shows inline is posted once: one review with '
      'the summary body and one comment at its file and line (A15)', () async {
    await poster.postReview('spec', book([_finding()]));

    expect(reviews(), ['review 1']);
    expect(github.posted.first, contains('Spec-compliance'));
    expect(github.posted.first, contains('1 finding(s) survived the skeptic'));
    expect(github.inlineComments, hasLength(1));
    expect(github.inlineComments.single, startsWith('**S1 · correctness**'));
    expect(github.inlineComments.single, contains('off by one'));
  });

  test('a comment GitHub lost is posted again in a second review, and the '
      "finding's comment shows once (A15)", () async {
    github.dropInlineComments = 1;

    await poster.postReview('spec', book([_finding()]));

    expect(reviews(), ['review 1', 'review 1']);
    expect(
      github.inlineComments.where((c) => c.startsWith('**S1 · ')),
      hasLength(1),
    );
    expect(
      u.log.any((l) => l.contains('1 of 1 finding comments did not show')),
      isTrue,
    );
  });

  test("a comment lost twice goes into a third review's body with its file, "
      'line and comment (A15)', () async {
    github.dropInlineComments = 2;

    await poster.postReview('spec', book([_finding()]));

    expect(reviews(), ['review 1', 'review 1', 'review 0']);
    final body = github.posted.last;
    expect(body, contains('$_file:1'));
    expect(body, contains('**S1 · correctness**'));
    expect(body, contains('off by one'));
  });

  test('a review that cannot be read back is not posted again; the failure is '
      'logged and needs-sync is written (A15)', () async {
    github.failures['reviewComments'] = 1000;

    await poster.postReview('spec', book([_finding()]));

    expect(reviews(), ['review 1']);
    expect(
      u.log.any((l) => l.contains('could not update the review comments')),
      isTrue,
    );
    expect(u.files.exists(u.paths.needsSync), isTrue);
  });

  test('a review with no confirmed finding is never read back (A15)', () async {
    github.failures['reviewComments'] = 1000;

    await poster.postReview('spec', book(const []));

    expect(reviews(), ['review 0']);
    expect(github.calls, isNot(contains('reviewComments')));
    expect(u.files.exists(u.paths.needsSync), isFalse);
  });

  test('posting the review runs outside the display budget (A15)', () async {
    github.dropInlineComments = 2;

    await poster.postReview('spec', book([_finding()]));

    expect(github.displayed, ['reviewComments', 'reviewComments']);
    expect(github.displayed, isNot(contains('review')));
    expect(github.calls.where((c) => c == 'review'), hasLength(3));
  });
}
