part of 'stack.dart';

Future<void> _checkChainOrder(
  Repo repo,
  String feat,
  List<Chain> chains,
  List<PullRequest?> chainPrs,
) async {
  for (int i = 0; i + 1 < chains.length; i++) {
    final (PullRequest? lower, PullRequest? upper) = (
      chainPrs[i],
      chainPrs[i + 1],
    );
    final (String lowerTag, String upperTag) = (
      chains[i].tag,
      chains[i + 1].tag,
    );
    if (lower == null) {
      continue;
    }
    if (lower.state == 'CLOSED') {
      throw GateError(
        'chain $lowerTag was closed without merging: ${lower.url}',
      );
    }
    if (lower.merged && !await repo.isAncestor(lower.headOid, 'origin/$feat')) {
      throw GateError(
        'chain $lowerTag was squash-merged — merge chain PRs with a merge '
        'commit; see ${lower.url}',
      );
    }
    if (upper != null && upper.merged && !lower.merged) {
      throw GateError('chain $upperTag was merged before chain $lowerTag');
    }
  }
}

final class _Restack {
  _Restack({
    required this.repo,
    required this.gh,
    required this.topic,
    required this.chains,
    required this.chainPrs,
    required this.running,
    required this.clean,
  });

  final Repo repo;
  final GitHubRepositoryInterface gh;
  final String topic;
  final List<Chain> chains;
  final List<PullRequest?> chainPrs;
  final String? running;
  final bool clean;

  String get feat => featureBranch(topic);

  Future<String?> restackPair(int i) async {
    final (PullRequest? lower, PullRequest? upper) = (
      chainPrs[i],
      chainPrs[i + 1],
    );
    if (lower == null || upper == null || upper.merged) {
      return null;
    }
    final String lowerTag = chains[i].tag;
    final String upperTag = chains[i + 1].tag;
    final String lowerBranch = chainBranch(topic, lowerTag);
    final String upperBranch = chainBranch(topic, upperTag);
    if (!await repo.remoteBranchExists(upperBranch)) {
      return null;
    }

    final String source = _sourceOf(lower, lowerBranch);
    final bool retarget = _needsRetarget(lower, upper, lowerBranch);
    final bool merge = await _needsMerge(source, upperBranch);
    if (!merge && !retarget) {
      return null;
    }

    if (merge) {
      await _mergeUpper(i, lower, source, upperBranch);
    }
    if (retarget) {
      await gh.editPr(upper.number, base: feat).orThrow();
    }
    return _restackLine(upperTag, source, retarget: retarget, merge: merge);
  }

  String _sourceOf(PullRequest lower, String lowerBranch) =>
      lower.merged ? feat : lowerBranch;

  bool _needsRetarget(
    PullRequest lower,
    PullRequest upper,
    String lowerBranch,
  ) => lower.merged && upper.base == lowerBranch;

  Future<bool> _needsMerge(String source, String upperBranch) async =>
      clean &&
      upperBranch != running &&
      !await repo.isAncestor('origin/$source', 'origin/$upperBranch');

  String _restackLine(
    String upperTag,
    String source, {
    required bool retarget,
    required bool merge,
  }) {
    final List<String> actions = <String>[
      if (retarget) 'retargeted to $feat',
      if (merge) 'merged origin/$source',
    ];
    return 'chain $upperTag: ${actions.join(', ')}';
  }

  Future<void> _mergeUpper(
    int i,
    PullRequest lower,
    String source,
    String upperBranch,
  ) async {
    final String lowerTag = chains[i].tag;
    final String upperTag = chains[i + 1].tag;
    await _switchToUpper(upperBranch);
    final MergeOutcome outcome = await repo.merge(
      'origin/$source',
      message: lower.merged
          ? 'Merge $feat into $upperBranch'
          : 'chore($topic): restack chain $upperTag on chain $lowerTag',
    );
    if (outcome == MergeOutcome.conflict) {
      final String what = lower.merged
          ? 'origin/$feat into $upperBranch'
          : 'chain $lowerTag into chain $upperTag';
      throw GateError(
        'restack: merging $what conflicts — resolve by hand with an '
        'Agent-Phase: human commit, then re-run',
      );
    }
    await repo.push(upperBranch);
  }

  Future<void> _switchToUpper(String upperBranch) async {
    if (await repo.gitRepository.branchExists(upperBranch).orThrow()) {
      await repo.gitRepository.out(<String>['switch', upperBranch]).orThrow();
      await repo.gitRepository.out(<String>[
        'merge',
        '--ff-only',
        'origin/$upperBranch',
      ]).orThrow();
    } else {
      await repo.gitRepository.out(<String>[
        'switch',
        '--track',
        'origin/$upperBranch',
      ]).orThrow();
    }
  }
}

Future<void> _closeMergedChains(
  GitHubRepositoryInterface gh,
  BoardRepositoryInterface? board,
  String topic,
  List<Chain> chains,
  List<PullRequest?> chainPrs,
) async {
  for (int i = 0; i < chains.length; i++) {
    final PullRequest? pr = chainPrs[i];
    if (pr == null || !pr.merged) {
      continue;
    }
    final Issue? issue = await gh
        .findIssue(chainIssueTitle(topic, chains[i].tag, ''))
        .orThrow();
    if (issue != null && issue.open) {
      await gh
          .closeIssue(issue.number, comment: 'Accepted: ${pr.url} was merged.')
          .orThrow();
    }
    if (issue != null) {
      await setCard(board, issue.number, BoardStatus.done);
    }
  }
}
