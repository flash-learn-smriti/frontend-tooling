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

// quality-ignore: dependency-fan-out — the poster needs the templates, the GitHub client and run support to show the review and read back its comments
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
    if (pr == null) {
      return;
    }
    final String body = _summaryBody(stage, book);
    final List<Finding> confirmed = book.state.confirmed.toList();
    await github.review(pr!.number, body, <ReviewComment>[
      for (final Finding f in confirmed) _findingComment(f),
    ]).orThrow();
    final List<Finding> missing = await _missingInline(confirmed);
    if (missing.isEmpty) {
      return;
    }
    log(
      '  ${missing.length} of ${confirmed.length} finding comments did not '
      'show on the PR; posting them again',
    );
    await _repostMissing(missing);
  }

  String _summaryBody(String stage, ReviewBook book) {
    final String rows = <String>[
      for (final Finding f in book.state.findings)
        '| ${f.id} ${f.title} | ${f.category} | `${f.file}:${f.line}` | ${f.refuted ? 'refuted' : 'to fix'} |',
    ].join('\n');
    return repo.templates.render('review-summary', <String, String>{
      'stage': stage == 'spec' ? 'Spec-compliance' : 'Code-quality',
      'chain': tag,
      'summary': book.state.findings.isEmpty
          ? 'No findings.'
          : '${book.state.confirmed.length} finding(s) survived the skeptic and '
                'will be fixed in this run.',
      'rows': rows.isEmpty ? '| — | | | |' : rows,
      'refuted': <String>[
        for (final Finding f in book.state.findings.where(
          (Finding f) => f.refuted,
        ))
          '${f.id} (${f.skeptic.split('\n').first})',
      ].join('; '),
    });
  }

  Future<void> _repostMissing(List<Finding> missing) async {
    await github.review(
      pr!.number,
      'Finding comments that did not show up in the review above.',
      <ReviewComment>[for (final Finding f in missing) _findingComment(f)],
    ).orThrow();
    final List<Finding> stillMissing = await _missingInline(missing);
    if (stillMissing.isEmpty) {
      return;
    }
    await github
        .review(
          pr!.number,
          <String>[
            'GitHub did not show these findings inline; they are listed here.',
            for (final Finding f in stillMissing)
              '---\n**`${f.file}:${f.line}`**\n\n${_findingComment(f).body}',
          ].join('\n\n'),
          const <ReviewComment>[],
        )
        .orThrow();
  }

  ReviewComment _findingComment(Finding f) => ReviewComment(
    f.file,
    f.line,
    repo.templates.render('review-finding', <String, String>{
      'id': f.id,
      'category': f.category,
      'title': f.title,
      'body': '${f.data['body']}',
      'spec_ref': '${f.data['spec_ref'] ?? ''}',
      'skeptic': f.skeptic,
    }),
  );

  Future<List<Finding>> _missingInline(List<Finding> findings) async {
    if (findings.isEmpty) {
      return const <Finding>[];
    }
    List<String>? shown;
    await support.display('the review comments', () async {
      shown = await github.reviewComments(pr!.number).orThrow();
    });
    final List<String>? seen = shown;
    if (seen == null) {
      return const <Finding>[];
    }
    return <Finding>[
      for (final Finding f in findings)
        if (!seen.any((String c) => c.startsWith('**${f.id} ·'))) f,
    ];
  }
}
