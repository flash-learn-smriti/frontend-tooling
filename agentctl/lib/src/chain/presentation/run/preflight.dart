import 'dart:async';

import 'package:agentctl/src/chain/domain/chain_titles.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/halt_memory.dart';
import 'package:agentctl/src/chain/domain/ledger.dart' show InProgress;
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart';
import 'package:agentctl/src/chain/presentation/run/committer.dart';
import 'package:agentctl/src/chain/presentation/run/dependencies.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/chain/presentation/run/run_support.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/stack.dart';
import 'package:agentctl/src/feature/domain/tracking.dart';
import 'package:agentctl/src/github/domain/entities/board_config.dart'
    show BoardStatus;
import 'package:agentctl/src/github/domain/entities/github_entities.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/plan_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/device_tools.dart';
import 'package:agentctl/src/workspace/domain/entities/git_entities.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/native_assets.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/test_paths.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';
import 'package:path/path.dart' as p;

part 'preflight_halt.dart';

@LazySingleton(scope: 'run')
class Preflight with RunAccess {
  Preflight({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.paths,
    required this.git,
    required this.repo,
    required this.github,
    required this.support,
    required this.committer,
    required this.dependencies,
    required this.reporter,
    required this.configFiles,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final StatePaths paths;
  final GitRepositoryInterface git;
  final Repo repo;
  final GitHubRepositoryInterface github;
  final RunSupport support;
  final Committer committer;
  final Dependencies dependencies;
  final GitHubReporter reporter;

  final ConfigFiles configFiles;

  Future<List<TrailerCommit>> _branchCommits() async {
    final List<TrailerCommit> out = <TrailerCommit>[];
    for (final String ref in <String>[branch, 'origin/$branch']) {
      final ProcResult exists = await git.run(<String>[
        'rev-parse',
        '--verify',
        '--quiet',
        ref,
      ]).orThrow();
      if (!exists.ok) {
        continue;
      }
      out.addAll(
        parseLog(
          await git.out(<String>[
            'log',
            '--format=%H%x1f%s%x1f%B%x1e',
            'origin/$featBranch..$ref',
          ]).orThrow(),
        ),
      );
    }
    return out;
  }

  Future<bool> _hasStepCommits() async => (await _branchCommits()).any(
    (TrailerCommit c) => c.chain == tag && (c.step ?? '').isNotEmpty,
  );

  Future<Set<String>> _doneSteps() async => <String>{
    for (final Chain c in plan.chains)
      if (c.number < chainNumber) ...c.steps.map((Step s) => s.id),
    for (final TrailerCommit c in await _branchCommits())
      if ((c.step ?? '').isNotEmpty) c.step!,
  };

  Future<bool> preflight() async {
    plan = Plan.load(ws, topic);
    final List<String> issues = await planIssuesAtBase(
      ws,
      plan,
      git: git,
      budgets: budgets,
      config: configFiles.at(
        ws.abs(HostProfile.current.agentctlPath('config.yaml')),
      ),
      done: await _doneSteps(),
    );
    if (issues.isNotEmpty) {
      throw GateError(
        'plan-check failed:\n${issues.take(20).map((String i) => '  $i').join('\n')}',
      );
    }
    chain = plan.chain(chainNumber);
    if (chain.isHuman) {
      throw GateError('chain $tag is run by hand — follow its step files');
    }
    if (chain.steps.any(
      (Step s) => s.tests.any((TestSpec t) => isIntegrationTest(t.file)),
    )) {
      await seedNativeAssets(ws, git);
      await requireDeviceTools(ws, sdk);
    }
    await _checkHaltMemory();
    await board?.ensureReady().orThrow();
    paths.ensure();

    final String current = await git.branch().orThrow();
    final InProgress? record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: support.clock,
    );
    final List<Change> dirty = await repo.pending();
    final bool onChainBranch = RegExp('^${RegExp.escape(featBranch)}--\\d+\$')
        .hasMatch(current);
    if (current != featBranch &&
        current != branch &&
        !(onChainBranch && dirty.isEmpty)) {
      throw GateError(
        'on "$current": run the chain from the feature worktree, on '
        '$featBranch or $branch',
      );
    }
    if (dirty.isNotEmpty &&
        (record == null || record.chain != tag) &&
        retryUnit == null &&
        pendingOverride == null) {
      throw GateError(
        'uncommitted changes and no interrupted phase to resume:\n'
        '${dirty.take(15).map((Change c) => '  $c').join('\n')}\n'
        'Commit them with an "Agent-Phase: human" trailer (see the halt '
        'report template) or discard them.',
      );
    }

    log('▶ preflight  $topic chain $tag (${chain.name})');
    final String agentctl =
        (selfHosting ? root?.ref : null) ?? await _agentctlCode();
    await repo.fetch();
    featureIssue = featureIssueNumber(ws.read(plan.requirements));

    final bool started =
        (record != null && record.chain == tag) ||
        dirty.isNotEmpty ||
        await _hasStepCommits();
    final Map<String, PullRequest> stackPrs = await github
        .findPrs(headPrefix: featBranch)
        .orThrow();
    for (final String line in await restack(
      ws,
      topic,
      plan,
      github,
      prs: stackPrs,
      running: started ? branch : null,
      board: board,
      repo: repo,
    )) {
      log('  $line');
    }

    if (chainNumber > 1) {
      final String prevTag = (chainNumber - 1).toString().padLeft(2, '0');
      final PullRequest? prev = stackPrs[chainBranch(topic, prevTag)];
      final ({String baseRef, String prBase}) stack = stackBase(
        topic,
        tag,
        prev,
      );
      baseRef = stack.baseRef;
      prBase = stack.prBase;
      if (prev != null && !prev.merged) {
        stackLine = 'Stacked on chain $prevTag #${prev.number}';
      }
    }
    final PullRequest? featurePr = switch (stackPrs[featBranch]) {
      final PullRequest pr? when pr.base == HostProfile.current.baseBranch =>
        pr,
      _ => null,
    };
    stackLine = <String>[
      if (stackLine.isEmpty) 'Targets `$prBase`' else stackLine,
      if (featurePr != null) 'feature PR #${featurePr.number}',
    ].join(' · ');

    if (current != branch) {
      if (await git.branchExists(branch).orThrow()) {
        await git.out(<String>['switch', branch]).orThrow();
      } else if (await repo.remoteBranchExists(branch)) {
        await git.out(<String>[
          'switch',
          '--track',
          'origin/$branch',
        ]).orThrow();
      } else {
        await git.out(<String>['switch', '-c', branch, baseRef]).orThrow();
      }
    }
    if (!await repo.isAncestor(baseRef, 'HEAD')) {
      if (started) {
        log('  $branch is behind $baseRef; the next restack merges it');
      } else {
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
    }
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
    await repo.push(branch);
    final String after = await _agentctlCode();
    if (after != agentctl) {
      log(
        selfHosting
            ? '  the merge-base with origin/${HostProfile.current.baseBranch} moved from $agentctl to $after; '
                  'restarting on a new trusted root'
            : '  agentctl changed on $baseRef; restarting it',
      );
      return false;
    }

    try {
      await dependencies.resolve('preflight');
    } on Halt catch (h) {
      throw GateError('${h.reason}:\n${h.details}');
    }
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
    if (haltStale || retryUnit != null || pendingOverride != null) {
      ws.files.delete(paths.halt(tag));
    }
    final String next = nextUnit();
    if (record != null && record.chain == tag && !record.key.startsWith(next)) {
      throw GateError(
        'the interrupted phase is ${record.key} but the next unit of work is '
        '$next. Inspect the worktree, then delete ${paths.inProgress} to '
        'start $next fresh.',
      );
    }
    log(
      '  next: $next${record == null ? '' : ' (resuming ${record.role}, session ${record.session})'}',
    );
    return true;
  }

  Future<void> _checkHaltMemory() async {
    final HaltRecord? halt = HaltRecord.load(
      paths.halt(tag),
      log: log,
      files: ws.files,
      clock: support.clock,
    );
    final GateOverride? wanted = gateOverride;
    if (wanted != null) {
      wanted.require(halt);
      pendingOverride = wanted;
      log('  overriding the ${wanted.key} gate once: ${wanted.reason}');
      return;
    }
    if (halt == null) {
      return;
    }
    final HaltState state = await HaltState.read(ws, repo, chain, halt.key);
    if (!halt.matches(state)) {
      haltStale = true;
      return;
    }
    if (!retry) {
      log(halt.report);
      log(
        'nothing changed since this halt; fix it, or re-run with RETRY=1 '
        '(the halt is in ${paths.halt(tag)})',
      );
      throw const HaltRepeated();
    }
    log('  retrying ${halt.where}: nothing changed since its halt');
    retryUnit = halt.where;
    retryExhausted = halt.exhausted;
  }

  Future<String> _agentctlCode() => selfHosting
      ? git.out(<String>[
          'merge-base',
          'HEAD',
          'origin/${HostProfile.current.baseBranch}',
        ]).orThrow()
      : p.isAbsolute(HostProfile.current.agentctlDir)
      ? Future<String>.value('')
      : git.out(<String>[
          'ls-tree',
          'HEAD',
          HostProfile.current.agentctlPath('lib'),
          HostProfile.current.agentctlPath('bin'),
          HostProfile.current.agentctlPath('pubspec.yaml'),
        ]).orThrow();
}
