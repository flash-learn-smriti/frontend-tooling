import 'package:agentctl/src/chain/domain/entities/finding.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/review/review_book.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:injectable/injectable.dart';

/// Posts a stage's review on the PR and checks the comments showed up.
@LazySingleton(scope: 'run')
class ReviewPoster with RunAccess {
  ReviewPoster({
    required this.ctx,
    required this.store,
    required this.repo,
    required this.github,
    required this.support,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Repo repo;
  final GitHubRepositoryInterface github;
  final RunSupport support;

  Future<void> postReview(String stage, ReviewBook book) async {
    if (pr == null) return;
    final rows = [
      for (final f in book.state.findings)
        '| ${f.id} ${f.title} | ${f.category} | `${f.file}:${f.line}` | '
            '${f.refuted ? 'refuted' : 'to fix'} |',
    ].join('\n');
    final body = repo.templates.render('review-summary', {
      'stage': stage == 'spec' ? 'Spec-compliance' : 'Code-quality',
      'chain': tag,
      'summary': book.state.findings.isEmpty
          ? 'No findings.'
          : '${book.state.confirmed.length} finding(s) survived the skeptic and '
                'will be fixed in this run.',
      'rows': rows.isEmpty ? '| — | | | |' : rows,
      'refuted': [
        for (final f in book.state.findings.where((f) => f.refuted))
          '${f.id} (${f.skeptic.split('\n').first})',
      ].join('; '),
    });
    final confirmed = book.state.confirmed.toList();
    await github.review(pr!.number, body, [
      for (final f in confirmed) _findingComment(f),
    ]).orThrow();
    var missing = await _missingInline(confirmed);
    if (missing.isEmpty) return;
    log(
      '  ${missing.length} of ${confirmed.length} finding comments did not '
      'show on the PR; posting them again',
    );
    await github.review(
      pr!.number,
      'Finding comments that did not show up in the review above.',
      [for (final f in missing) _findingComment(f)],
    ).orThrow();
    missing = await _missingInline(missing);
    if (missing.isEmpty) return;
    await github
        .review(
          pr!.number,
          [
            'GitHub did not show these findings inline; they are listed here.',
            for (final f in missing)
              '---\n**`${f.file}:${f.line}`**\n\n${_findingComment(f).body}',
          ].join('\n\n'),
          const [],
        )
        .orThrow();
  }

  ReviewComment _findingComment(Finding f) => ReviewComment(
    f.file,
    f.line,
    repo.templates.render('review-finding', {
      'id': f.id,
      'category': f.category,
      'title': f.title,
      'body': '${f.data['body']}',
      'spec_ref': '${f.data['spec_ref'] ?? ''}',
      'skeptic': f.skeptic,
    }),
  );

  /// The [findings] whose comment is not among the PR's inline comments (each
  /// starts with `**<id> ·`). Empty when they can't be read: nothing is
  /// posted twice on a guess.
  Future<List<Finding>> _missingInline(List<Finding> findings) async {
    if (findings.isEmpty) return const [];
    List<String>? shown;
    await support.display('the review comments', () async {
      shown = await github.reviewComments(pr!.number).orThrow();
    });
    final seen = shown;
    if (seen == null) return const [];
    return [
      for (final f in findings)
        if (!seen.any((c) => c.startsWith('**${f.id} ·'))) f,
    ];
  }
}
