import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/review_batches.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:injectable/injectable.dart';

/// The diffs a review brief carries: a step's, a quality batch's, the chain's.
@LazySingleton(scope: 'run')
class ReviewDiffs with RunAccess {
  ReviewDiffs({
    required this.ctx,
    required this.store,
    required this.git,
    required this.committer,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final GitRepositoryInterface git;
  final Committer committer;

  /// Largest diff put in a review brief; above it the reviewer gets the
  /// stat and the command.
  static const _inlineLimit = 60000;

  /// Generated code and lockfiles, left out of an inlined diff.
  static const _notReviewed = [
    '**/*.g.dart',
    '**/*.freezed.dart',
    '**/*.config.dart',
    '**/*.module.dart',
    '**/*.mocks.dart',
    '**/*.gr.dart',
    '**/*.pb*.dart',
    '**/lib/l10n/**',
    '**/pubspec.lock',
    'pubspec.lock',
  ];

  /// Largest diff one quality reviewer gets inlined.
  static const _batchLimit = 40000;

  /// The chain's reviewed files since [base], in [reviewBatches].
  Future<List<List<String>>> qualityBatches(String base) async {
    final excludes = [for (final g in _notReviewed) ':(exclude,glob)$g'];
    final names = await git.out([
      'diff',
      '--name-only',
      base,
      'HEAD',
      '--',
      '.',
      ...excludes,
    ]).orThrow();
    final sizes = <String, int>{};
    for (final f in names.split('\n')) {
      if (f.trim().isEmpty) continue;
      sizes[f] = (await git.out([
        'diff',
        base,
        'HEAD',
        '--',
        f,
      ]).orThrow()).length;
    }
    return reviewBatches(sizes, limit: _batchLimit);
  }

  /// `git diff [base] HEAD` of [files], fenced; cut at twice the batch limit
  /// (a single file larger than a batch).
  Future<String> diffOf(String base, List<String> files) async {
    var diff = await git.out(['diff', base, 'HEAD', '--', ...files]).orThrow();
    if (diff.length > 2 * _batchLimit) {
      diff =
          '${diff.substring(0, 2 * _batchLimit)}\n… (cut; `git diff $base HEAD '
          '-- <file>` has the rest)';
    }
    return fenced(diff, 'diff');
  }

  /// `git diff [from] [to]` without [_notReviewed], fenced.
  Future<String> inlineDiff(String from, String to) async {
    final args = [
      from,
      to,
      '--',
      '.',
      for (final g in _notReviewed) ':(exclude,glob)$g',
    ];
    final diff = await git.out(['diff', ...args]).orThrow();
    if (diff.length <= _inlineLimit) return fenced(diff, 'diff');
    final stat = await git.out(['diff', '--stat', ...args]).orThrow();
    return 'Too large to inline (${diff.length} characters); read it with '
        '`git diff $from $to`, file by file.\n\n${fenced(stat)}';
  }

  /// The diff the reviewer of [source] got: a step's (spec) or a batch's
  /// (quality). Empty when it can't be told, the brief names the chain diff.
  Future<String> unitDiff(String stage, String source, String base) async {
    if (stage == 'spec') {
      final own = commits.where((c) => c.chain == tag && c.step == source);
      if (own.isEmpty) return '';
      return inlineDiff('${own.first.sha}^', own.last.sha);
    }
    final match = _batchId.firstMatch(source);
    if (match == null) return '';
    final i = int.parse(match.group(1)!);
    final half = match.group(2);
    final batches = await qualityBatches(base);
    if (i < 1 || i > batches.length) return '';
    if (half == null) return diffOf(base, batches[i - 1]);
    final (first, second) = halves(batches[i - 1]);
    return diffOf(base, half == 'a' ? first : second);
  }

  /// A quality source: batch `B<n>`, or its half `B<n>a` / `B<n>b`.
  static final _batchId = RegExp(r'^B(\d+)([ab])?$');
}
