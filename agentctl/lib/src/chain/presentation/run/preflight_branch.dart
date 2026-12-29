part of 'preflight.dart';

extension _PreflightBranch on Preflight {
  void _setStackBase(Map<String, PullRequest> stackPrs) {
    if (chainNumber <= 1) {
      return;
    }
    final String prevTag = (chainNumber - 1).toString().padLeft(2, '0');
    final PullRequest? prev = stackPrs[chainBranch(topic, prevTag)];
    final ({String baseRef, String prBase}) stack = stackBase(topic, tag, prev);
    baseRef = stack.baseRef;
    prBase = stack.prBase;
    if (prev != null && !prev.merged) {
      stackLine = 'Stacked on chain $prevTag #${prev.number}';
    }
  }

  void _setStackLine(Map<String, PullRequest> stackPrs) {
    final PullRequest? featurePr = switch (stackPrs[featBranch]) {
      final PullRequest pr? when pr.base == HostProfile.current.baseBranch =>
        pr,
      _ => null,
    };
    stackLine = <String>[
      if (stackLine.isEmpty) 'Targets `$prBase`' else stackLine,
      if (featurePr != null) 'feature PR #${featurePr.number}',
    ].join(' · ');
  }

  Future<void> _switchToBranch(String current) async {
    if (current == branch) {
      return;
    }
    if (await git.branchExists(branch).orThrow()) {
      await git.out(<String>['switch', branch]).orThrow();
    } else if (await repo.remoteBranchExists(branch)) {
      await git.out(<String>['switch', '--track', 'origin/$branch']).orThrow();
    } else {
      await git.out(<String>['switch', '-c', branch, baseRef]).orThrow();
    }
  }

  Future<void> _catchUpBase(bool started) async {
    if (await repo.isAncestor(baseRef, 'HEAD')) {
      return;
    }
    if (started) {
      log('  $branch is behind $baseRef; the next restack merges it');
      return;
    }
    log('  merging $baseRef into $branch');
    final MergeOutcome outcome = await repo.merge(
      baseRef,
      message: 'Merge $baseRef into $branch',
    );
    if (outcome == MergeOutcome.conflict) {
      throw GateError(
        'merging $baseRef into $branch conflicts. Agents never resolve '
        'conflicts: merge by hand with an Agent-Phase: human commit, '
        'push, and re-run.',
      );
    }
  }

  Future<void> _ensureStartCommit() async {
    await committer.refreshCommits();
    if (commits.isEmpty) {
      // ponytail: GitHub won't open a PR without a commit between the branches.
      await repo.commit(
        subject: 'chore($topic): start chain $tag',
        body: '${titleOfChain(chain)}: ${chain.steps.length} steps.',
        trailers: trailersFor('start'),
        scope: CommitScope(allowed: (_) => false),
      );
      await committer.refreshCommits();
    }
  }

  Future<void> _openPr(Map<String, PullRequest> stackPrs) async {
    chainIssue = await github
        .findIssue(chainIssueTitle(topic, tag, ''))
        .orThrow();
    pr =
        stackPrs[branch] ??
        await github
            .createPr(
              head: branch,
              base: prBase,
              title: '$topic · chain $tag: ${titleOfChain(chain)}',
              body: await reporter.renderBody('running'),
            )
            .orThrow();
    if (pr!.base != prBase &&
        pr!.base == await github.defaultBranch().orThrow()) {
      await support.display(
        'the PR base',
        () => github.editPr(pr!.number, base: prBase).orThrow(),
      );
    }
    await support.display(
      'the PR labels',
      () => github
          .editPr(
            pr!.number,
            addLabels: <String>['agent:running'],
            removeLabels: <String>['agent:halted', 'agent:ready'],
          )
          .orThrow(),
    );
  }

  Future<void> _linkBoard() async {
    final int? feature = featureIssue;
    if (feature != null) {
      await support.display('the feature card', () async {
        await board?.setStatus(feature, BoardStatus.inProgress).orThrow();
      });
    }
    final Issue? issue = chainIssue;
    if (issue != null) {
      await support.display('the chain issue', () async {
        await linkPr(github, pr!, issue.number, base: prBase);
        await setCard(board, issue.number, BoardStatus.inProgress);
      });
    }
  }
}
