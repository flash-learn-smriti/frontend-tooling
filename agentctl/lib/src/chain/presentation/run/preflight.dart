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

part 'preflight_branch.dart';
part 'preflight_halt.dart';

// quality-ignore: dependency-fan-out — preflight runs its start checks in order and each check uses one of its collaborators, so the constructor lists the sequence inputs
// quality-ignore: weighted-methods — preflight is one ordered sequence of start checks, and its complexity is the number of those checks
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
    await _loadChainPlan();
    final String current = await git.branch().orThrow();
    final InProgress? record = InProgress.load(
      paths.inProgress,
      files: ws.files,
      clock: support.clock,
    );
    final bool resuming = record != null && record.chain == tag;
    final List<Change> dirty = await repo.pending();
    _guardStartState(current, dirty, resuming);

    log('▶ preflight  $topic chain $tag (${chain.name})');
    final String agentctl =
        (selfHosting ? root?.ref : null) ?? await _agentctlCode();
    await repo.fetch();
    featureIssue = featureIssueNumber(ws.read(plan.requirements));

    final bool started =
        resuming || dirty.isNotEmpty || await _hasStepCommits();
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

    _setStackBase(stackPrs);
    _setStackLine(stackPrs);
    await _switchToBranch(current);
    await _catchUpBase(started);
    await _ensureStartCommit();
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
    await _openPr(stackPrs);
    await _linkBoard();
    return _finishPreflight(record);
  }

  Future<void> _loadChainPlan() async {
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
  }

  void _guardStartState(String current, List<Change> dirty, bool resuming) {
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
        !resuming &&
        retryUnit == null &&
        pendingOverride == null) {
      throw GateError(
        'uncommitted changes and no interrupted phase to resume:\n'
        '${dirty.take(15).map((Change c) => '  $c').join('\n')}\n'
        'Commit them with an "Agent-Phase: human" trailer (see the halt '
        'report template) or discard them.',
      );
    }
  }

  Future<bool> _finishPreflight(InProgress? record) async {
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
