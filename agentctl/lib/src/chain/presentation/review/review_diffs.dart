import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/review_batches.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/plan/domain/spec_text.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:injectable/injectable.dart';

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

  static const int _inlineLimit = 60000;

  static const List<String> _notReviewed = <String>[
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

  static const int _batchLimit = 40000;

  Future<List<List<String>>> qualityBatches(String base) async {
    final List<String> excludes = <String>[
      for (final String g in _notReviewed) ':(exclude,glob)$g',
    ];
    final String names = await git.out(<String>[
      'diff',
      '--name-only',
      base,
      'HEAD',
      '--',
      '.',
      ...excludes,
    ]).orThrow();
    final Map<String, int> sizes = <String, int>{};
    for (final String f in names.split('\n')) {
      if (f.trim().isEmpty) {
        continue;
      }
      sizes[f] = (await git.out(<String>[
        'diff',
        base,
        'HEAD',
        '--',
        f,
      ]).orThrow()).length;
    }
    return reviewBatches(sizes, limit: _batchLimit);
  }

  Future<String> diffOf(String base, List<String> files) async {
    String diff = await git.out(<String>[
      'diff',
      base,
      'HEAD',
      '--',
      ...files,
    ]).orThrow();
    if (diff.length > 2 * _batchLimit) {
      diff =
          '${diff.substring(0, 2 * _batchLimit)}\n… (cut; `git diff $base HEAD '
          '-- <file>` has the rest)';
    }
    return fenced(diff, 'diff');
  }

  Future<String> inlineDiff(String from, String to) async {
    final List<String> args = <String>[
      from,
      to,
      '--',
      '.',
      for (final String g in _notReviewed) ':(exclude,glob)$g',
    ];
    final String diff = await git.out(<String>['diff', ...args]).orThrow();
    if (diff.length <= _inlineLimit) {
      return fenced(diff, 'diff');
    }
    final String stat = await git.out(<String>[
      'diff',
      '--stat',
      ...args,
    ]).orThrow();
    return 'Too large to inline (${diff.length} characters); read it with '
        '`git diff $from $to`, file by file.\n\n${fenced(stat)}';
  }

  Future<String> unitDiff(String stage, String source, String base) async {
    if (stage == 'spec') {
      final Iterable<TrailerCommit> own = commits.where(
        (TrailerCommit c) => c.chain == tag && c.step == source,
      );
      if (own.isEmpty) {
        return '';
      }
      return inlineDiff('${own.first.sha}^', own.last.sha);
    }
    final RegExpMatch? match = _batchId.firstMatch(source);
    if (match == null) {
      return '';
    }
    final int i = int.parse(match.group(1)!);
    final String? half = match.group(2);
    final List<List<String>> batches = await qualityBatches(base);
    if (i < 1 || i > batches.length) {
      return '';
    }
    if (half == null) {
      return diffOf(base, batches[i - 1]);
    }
    final (List<String> first, List<String> second) = halves(batches[i - 1]);
    return diffOf(base, half == 'a' ? first : second);
  }

  static final RegExp _batchId = RegExp(r'^B(\d+)([ab])?$');
}
